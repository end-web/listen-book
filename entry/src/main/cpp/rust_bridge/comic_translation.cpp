#include "comic_translation.h"
#include "hsda_core.h"
#include "onnxruntime/onnxruntime_c_api.h"
#include <algorithm>
#include <atomic>
#include <chrono>
#include <cstring>
#include <dlfcn.h>
#include <list>
#include <map>
#include <memory>
#include <mutex>
#include <stdexcept>
#include <string>
#include <thread>
#include <vector>

namespace {
void Check(bool success, const char *message = "comic_offline_failed") {
    if (!success) throw std::runtime_error(message);
}

const OrtApi &Api() {
    static const OrtApi *api = []() {
        void *library = dlopen("libonnxruntime.so", RTLD_NOW | RTLD_LOCAL);
        Check(library != nullptr, "comic_offline_unavailable");
        auto getBase = reinterpret_cast<decltype(&OrtGetApiBase)>(dlsym(library, "OrtGetApiBase"));
        const OrtApi *result = getBase ? getBase()->GetApi(ORT_API_VERSION) : nullptr;
        if (!result) dlclose(library);
        Check(result != nullptr, "comic_offline_unavailable");
        return result;
    }();
    return *api;
}

void OrtCheck(OrtStatus *status) {
    if (status) {
        const std::string message = std::string("comic_offline_failed:") + Api().GetErrorMessage(status);
        Api().ReleaseStatus(status);
        throw std::runtime_error(message);
    }
}

struct OrtRelease {
    void operator()(OrtEnv *p) const { Api().ReleaseEnv(p); }
    void operator()(OrtSession *p) const { Api().ReleaseSession(p); }
    void operator()(OrtSessionOptions *p) const { Api().ReleaseSessionOptions(p); }
    void operator()(OrtRunOptions *p) const { Api().ReleaseRunOptions(p); }
    void operator()(OrtValue *p) const { Api().ReleaseValue(p); }
    void operator()(OrtTensorTypeAndShapeInfo *p) const { Api().ReleaseTensorTypeAndShapeInfo(p); }
};
template<typename T> using OrtPtr = std::unique_ptr<T, OrtRelease>;

OrtAllocator *Allocator() {
    OrtAllocator *allocator = nullptr;
    OrtCheck(Api().GetAllocatorWithDefaultOptions(&allocator));
    return allocator;
}

OrtPtr<OrtValue> Tensor(const std::vector<int64_t> &shape, ONNXTensorElementDataType type) {
    OrtValue *value = nullptr;
    OrtCheck(Api().CreateTensorAsOrtValue(Allocator(), shape.data(), shape.size(), type, &value));
    return OrtPtr<OrtValue>(value);
}

template<typename T> T *Data(OrtValue *value) {
    void *data = nullptr;
    OrtCheck(Api().GetTensorMutableData(value, &data));
    return static_cast<T *>(data);
}

struct Session {
    OrtPtr<OrtSession> handle;
    std::vector<std::string> inputs;
    std::vector<std::string> outputs;

    Session(OrtEnv *env, const std::string &path, const OrtSessionOptions *options) {
        OrtSession *session = nullptr;
        OrtCheck(Api().CreateSession(env, path.c_str(), options, &session));
        handle.reset(session);
        for (bool input : {true, false}) {
            size_t count = 0;
            OrtCheck(input ? Api().SessionGetInputCount(session, &count) : Api().SessionGetOutputCount(session, &count));
            auto &names = input ? inputs : outputs;
            auto *allocator = Allocator();
            for (size_t i = 0; i < count; ++i) {
                char *name = nullptr;
                OrtCheck(input ? Api().SessionGetInputName(session, i, allocator, &name) :
                    Api().SessionGetOutputName(session, i, allocator, &name));
                names.emplace_back(name);
                allocator->Free(allocator, name);
            }
        }
    }
};

struct Pipeline {
    std::string directory;
    std::unique_ptr<void, decltype(&hsda_comic_model_free)> tokenizer;
    HsdaComicConfig config;
    Session encoder;
    Session decoder;

    Pipeline(OrtEnv *env, const std::string &path, const OrtSessionOptions *options)
        : directory(path), tokenizer(hsda_comic_model_create(reinterpret_cast<const uint8_t *>(path.data()),
            path.size()), hsda_comic_model_free), config{},
          encoder(env, path + "/onnx/encoder_model_quantized.onnx", options),
          decoder(env, path + "/onnx/decoder_model_merged_quantized.onnx", options) {
        Check(tokenizer != nullptr, "comic_offline_model_missing");
        config = hsda_comic_model_config(tokenizer.get());
    }
};

struct Runtime {
    OrtPtr<OrtEnv> env;
    OrtPtr<OrtSessionOptions> options;
    std::list<std::unique_ptr<Pipeline>> pipelines;

    Runtime() {
        OrtEnv *environment = nullptr;
        OrtCheck(Api().CreateEnv(ORT_LOGGING_LEVEL_WARNING, "comic_translation", &environment));
        env.reset(environment);
        OrtSessionOptions *settings = nullptr;
        OrtCheck(Api().CreateSessionOptions(&settings));
        options.reset(settings);
        OrtCheck(Api().SetIntraOpNumThreads(settings, static_cast<int>(
            std::max(1u, std::min(4u, std::thread::hardware_concurrency())))));
        OrtCheck(Api().SetSessionExecutionMode(settings, ORT_SEQUENTIAL));
        OrtCheck(Api().SetSessionGraphOptimizationLevel(settings, ORT_ENABLE_ALL));
        OrtCheck(Api().AddSessionConfigEntry(settings, "session.intra_op.allow_spinning", "0"));
    }

    Pipeline &Get(const std::string &directory) {
        auto found = std::find_if(pipelines.begin(), pipelines.end(), [&](const auto &p) {
            return p->directory == directory;
        });
        if (found != pipelines.end()) pipelines.splice(pipelines.end(), pipelines, found);
        else {
            while (pipelines.size() >= 2) pipelines.pop_front();
            pipelines.emplace_back(std::make_unique<Pipeline>(env.get(), directory, options.get()));
        }
        return *pipelines.back();
    }
};

struct Job {
    napi_async_work work = nullptr;
    napi_deferred deferred = nullptr;
    uint32_t id = 0;
    bool release = false;
    std::atomic<bool> cancelled{false};
    OrtPtr<OrtRunOptions> run;
    std::vector<std::string> directories, models, texts;
    std::string error;
    std::chrono::steady_clock::time_point deadline = std::chrono::steady_clock::now() + std::chrono::seconds(180);

    void Active() const {
        Check(!cancelled.load(), "comic_ai_cancelled");
        Check(std::chrono::steady_clock::now() < deadline, "comic_offline_timeout");
    }
};

std::mutex pipelineMutex;
std::mutex controlMutex;
std::unique_ptr<Runtime> runtime;
Job *current = nullptr;

std::vector<OrtPtr<OrtValue>> Run(Session &session, const std::map<std::string, OrtValue *> &feeds, Job &job) {
    job.Active();
    std::vector<const char *> inputNames, outputNames;
    std::vector<const OrtValue *> inputs;
    std::vector<OrtValue *> values(session.outputs.size(), nullptr);
    for (const auto &name : session.inputs) {
        inputNames.push_back(name.c_str());
        inputs.push_back(feeds.at(name));
    }
    for (const auto &name : session.outputs) outputNames.push_back(name.c_str());
    OrtStatus *status = Api().Run(session.handle.get(), job.run.get(), inputNames.data(), inputs.data(), inputs.size(),
        outputNames.data(), outputNames.size(), values.data());
    std::vector<OrtPtr<OrtValue>> result;
    for (auto *value : values) result.emplace_back(value);
    OrtCheck(status);
    job.Active();
    return result;
}

struct DecoderState {
    Pipeline &pipeline;
    Job &job;
    OrtPtr<OrtValue> hidden, mask, token, branch, logits;
    std::map<std::string, OrtPtr<OrtValue>> past;
    std::string error;

    void Step(const int64_t *input, size_t length, int64_t last, size_t index,
        const float **scores, size_t *count) {
        job.Active();
        if (index == 0) {
            past.clear();
            hidden.reset();
            logits.reset();
            auto ids = Tensor({1, static_cast<int64_t>(length)}, ONNX_TENSOR_ELEMENT_DATA_TYPE_INT64);
            std::memcpy(Data<int64_t>(ids.get()), input, length * sizeof(int64_t));
            mask = Tensor({1, static_cast<int64_t>(length)}, ONNX_TENSOR_ELEMENT_DATA_TYPE_INT64);
            auto *attention = Data<int64_t>(mask.get());
            for (size_t i = 0; i < length; ++i) attention[i] = input[i] == pipeline.config.pad ? 0 : 1;
            auto encoded = Run(pipeline.encoder, {{"input_ids", ids.get()}, {"attention_mask", mask.get()}}, job);
            for (size_t i = 0; i < pipeline.encoder.outputs.size(); ++i) {
                if (pipeline.encoder.outputs[i] == "last_hidden_state") hidden = std::move(encoded[i]);
            }
            token = Tensor({1, 1}, ONNX_TENSOR_ELEMENT_DATA_TYPE_INT64);
            branch = Tensor({1}, ONNX_TENSOR_ELEMENT_DATA_TYPE_BOOL);
            for (const auto &name : pipeline.decoder.inputs) {
                if (name.rfind("past_key_values.", 0) == 0) {
                    past[name] = Tensor({1, pipeline.config.heads, 0, pipeline.config.headSize},
                        ONNX_TENSOR_ELEMENT_DATA_TYPE_FLOAT);
                }
            }
        }
        *Data<int64_t>(token.get()) = last;
        *Data<bool>(branch.get()) = index > 0;
        std::map<std::string, OrtValue *> feeds = {{"input_ids", token.get()},
            {"encoder_hidden_states", hidden.get()}, {"encoder_attention_mask", mask.get()},
            {"use_cache_branch", branch.get()}};
        for (const auto &entry : past) feeds[entry.first] = entry.second.get();
        auto decoded = Run(pipeline.decoder, feeds, job);
        for (size_t i = 0; i < pipeline.decoder.outputs.size(); ++i) {
            const auto &name = pipeline.decoder.outputs[i];
            if (name == "logits") logits = std::move(decoded[i]);
            else if (name.rfind("present.", 0) == 0 && (index == 0 || name.find(".encoder.") == std::string::npos)) {
                past["past_key_values" + name.substr(7)] = std::move(decoded[i]);
            }
        }
        OrtTensorTypeAndShapeInfo *rawShape = nullptr;
        OrtCheck(Api().GetTensorTypeAndShape(logits.get(), &rawShape));
        OrtPtr<OrtTensorTypeAndShapeInfo> shape(rawShape);
        size_t rank = 0, elements = 0;
        OrtCheck(Api().GetDimensionsCount(shape.get(), &rank));
        std::vector<int64_t> dimensions(rank);
        OrtCheck(Api().GetDimensions(shape.get(), dimensions.data(), rank));
        OrtCheck(Api().GetTensorShapeElementCount(shape.get(), &elements));
        *count = static_cast<size_t>(dimensions.back());
        *scores = Data<float>(logits.get()) + elements - *count;
    }
};

bool DecodeStep(void *opaque, const int64_t *input, size_t length, int64_t last, size_t index,
    const float **scores, size_t *count) {
    auto &state = *static_cast<DecoderState *>(opaque);
    try { state.Step(input, length, last, index, scores, count); return true; }
    catch (const std::exception &error) { state.error = error.what(); return false; }
}

size_t Utf16Length(const std::string &text) {
    size_t length = 0;
    for (unsigned char c : text) {
        if (c < 0x80 || c >= 0xc0) length += c >= 0xf0 ? 2 : 1;
    }
    return length;
}

void Execute(napi_env, void *data) {
    auto &job = *static_cast<Job *>(data);
    try {
        std::lock_guard<std::mutex> lock(pipelineMutex);
        if (job.release) { runtime.reset(); return; }
        job.Active();
        if (!runtime) runtime = std::make_unique<Runtime>();
        OrtRunOptions *run = nullptr;
        OrtCheck(Api().CreateRunOptions(&run));
        {
            std::lock_guard<std::mutex> control(controlMutex);
            job.run.reset(run);
        }
        for (size_t leg = 0; leg < job.models.size(); ++leg) {
            job.Active();
            auto &pipeline = runtime->Get(job.directories.at(leg));
            uint32_t language = job.models[leg] == "zh-en" ? 0 : job.models[leg] == "ja-en" ? 2 :
                job.models[leg] == "ko-en" ? 3 : 1;
            size_t total = 0;
            for (auto &text : job.texts) {
                job.Active();
                DecoderState state{pipeline, job};
                auto result = hsda_comic_translate(pipeline.tokenizer.get(),
                    reinterpret_cast<const uint8_t *>(text.data()), text.size(), language, DecodeStep, &state);
                const uint32_t status = result.status;
                if (status == 0) text.assign(reinterpret_cast<const char *>(result.data), result.len);
                hsda_bytes_free(result);
                if (!state.error.empty()) throw std::runtime_error(state.error);
                Check(status == 0, "comic_ai_translate_invalid_response");
                total += Utf16Length(text);
                Check(total <= 32000, "comic_ai_translate_invalid_response");
            }
        }
        job.Active();
    } catch (const std::exception &error) {
        job.error = job.cancelled.load() ? "comic_ai_cancelled" : error.what();
    }
}

std::string Text(napi_env env, napi_value value) {
    size_t length = 0;
    Check(napi_get_value_string_utf8(env, value, nullptr, 0, &length) == napi_ok);
    std::string result(length + 1, '\0');
    Check(napi_get_value_string_utf8(env, value, result.data(), result.size(), &length) == napi_ok);
    result.resize(length);
    return result;
}

std::vector<std::string> Texts(napi_env env, napi_value value) {
    uint32_t count = 0;
    Check(napi_get_array_length(env, value, &count) == napi_ok);
    std::vector<std::string> result;
    result.reserve(count);
    for (uint32_t i = 0; i < count; ++i) {
        napi_value entry = nullptr;
        Check(napi_get_element(env, value, i, &entry) == napi_ok);
        result.push_back(Text(env, entry));
    }
    return result;
}

void Complete(napi_env env, napi_status status, void *data) {
    std::unique_ptr<Job> job(static_cast<Job *>(data));
    {
        std::lock_guard<std::mutex> lock(controlMutex);
        if (current == job.get()) current = nullptr;
    }
    if (status != napi_ok && job->error.empty()) job->error = "comic_offline_failed";
    napi_value result = nullptr;
    if (job->error.empty()) {
        napi_create_array_with_length(env, job->texts.size(), &result);
        for (size_t i = 0; i < job->texts.size(); ++i) {
            napi_value text = nullptr;
            napi_create_string_utf8(env, job->texts[i].c_str(), job->texts[i].size(), &text);
            napi_set_element(env, result, i, text);
        }
        napi_resolve_deferred(env, job->deferred, result);
    } else {
        napi_value message = nullptr;
        napi_create_string_utf8(env, job->error.c_str(), job->error.size(), &message);
        napi_create_error(env, nullptr, message, &result);
        napi_reject_deferred(env, job->deferred, result);
    }
    napi_delete_async_work(env, job->work);
}

napi_value Submit(napi_env env, std::unique_ptr<Job> job) {
    napi_value name = nullptr, promise = nullptr;
    napi_create_string_utf8(env, "comic_translation", NAPI_AUTO_LENGTH, &name);
    Check(napi_create_promise(env, &job->deferred, &promise) == napi_ok);
    Check(napi_create_async_work(env, nullptr, name, Execute, Complete, job.get(), &job->work) == napi_ok);
    {
        std::lock_guard<std::mutex> lock(controlMutex);
        if (!job->release) {
            if (current) { napi_delete_async_work(env, job->work); throw std::runtime_error("comic_offline_busy"); }
            current = job.get();
        }
        if (napi_queue_async_work(env, job->work) != napi_ok) {
            if (current == job.get()) current = nullptr;
            napi_delete_async_work(env, job->work);
            throw std::runtime_error("comic_offline_failed");
        }
    }
    job.release();
    return promise;
}

napi_value Translate(napi_env env, napi_callback_info info) {
    try {
        napi_value args[4];
        size_t count = 4;
        Check(napi_get_cb_info(env, info, &count, args, nullptr, nullptr) == napi_ok && count == 4);
        auto job = std::make_unique<Job>();
        Check(napi_get_value_uint32(env, args[0], &job->id) == napi_ok);
        job->directories = Texts(env, args[1]);
        job->models = Texts(env, args[2]);
        job->texts = Texts(env, args[3]);
        return Submit(env, std::move(job));
    } catch (const std::exception &error) { napi_throw_error(env, nullptr, error.what()); return nullptr; }
}

napi_value Cancel(napi_env env, napi_callback_info info) {
    napi_value arg = nullptr, result = nullptr;
    size_t count = 1;
    uint32_t id = 0;
    napi_get_cb_info(env, info, &count, &arg, nullptr, nullptr);
    napi_get_value_uint32(env, arg, &id);
    {
        std::lock_guard<std::mutex> lock(controlMutex);
        if (current && current->id == id) {
            current->cancelled.store(true);
            if (current->run) {
                if (auto *status = Api().RunOptionsSetTerminate(current->run.get())) Api().ReleaseStatus(status);
            }
        }
    }
    napi_get_undefined(env, &result);
    return result;
}

napi_value Release(napi_env env, napi_callback_info) {
    try {
        auto job = std::make_unique<Job>();
        job->release = true;
        return Submit(env, std::move(job));
    } catch (const std::exception &error) { napi_throw_error(env, nullptr, error.what()); return nullptr; }
}
}

void RegisterComicTranslation(napi_env env, napi_value exports) {
    const napi_property_descriptor properties[] = {
        {"translateComicOffline", nullptr, Translate, nullptr, nullptr, nullptr, napi_default, nullptr},
        {"cancelComicOffline", nullptr, Cancel, nullptr, nullptr, nullptr, napi_default, nullptr},
        {"releaseComicOffline", nullptr, Release, nullptr, nullptr, nullptr, napi_default, nullptr}
    };
    napi_define_properties(env, exports, sizeof(properties) / sizeof(properties[0]), properties);
}

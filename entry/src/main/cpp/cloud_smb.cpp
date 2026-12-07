#include <napi/native_api.h>
#include <ctime>
#include <smb2/smb2.h>
#include <smb2/libsmb2.h>
#include <algorithm>
#include <arpa/inet.h>
#include <cerrno>
#include <cctype>
#include <condition_variable>
#include <cstdint>
#include <fcntl.h>
#include <map>
#include <memory>
#include <mutex>
#include <set>
#include <sstream>
#include <stdexcept>
#include <string>
#include <sys/socket.h>
#include <thread>
#include <unistd.h>
#include <vector>

namespace {
struct Connection {
    std::string server, share, username, password, domain;
};
struct Entry {
    std::string name;
    bool directory;
    uint64_t size, modified;
};

class Session {
public:
    smb2_context* context = nullptr;
    explicit Session(const Connection& config) {
        context = smb2_init_context();
        if (!context) throw std::runtime_error("drive_request_failed");
        smb2_set_timeout(context, 15);
        smb2_set_authentication(context, SMB2_SEC_NTLMSSP);
        smb2_set_user(context, config.username.c_str());
        smb2_set_password(context, config.password.c_str());
        smb2_set_domain(context, config.domain.c_str());
        smb2_set_security_mode(context, SMB2_NEGOTIATE_SIGNING_ENABLED);
        const int status = smb2_connect_share(context, config.server.c_str(), config.share.c_str(), config.username.c_str());
        if (status < 0) {
            smb2_destroy_context(context);
            context = nullptr;
            throw std::runtime_error(status == -EACCES ? "drive_authorize_again" : "drive_request_failed");
        }
    }
    ~Session() { if (context) smb2_destroy_context(context); }
    Session(const Session&) = delete;
    Session& operator=(const Session&) = delete;
};

std::string ReadString(napi_env env, napi_value value) {
    size_t length = 0;
    napi_get_value_string_utf8(env, value, nullptr, 0, &length);
    std::vector<char> bytes(length + 1);
    napi_get_value_string_utf8(env, value, bytes.data(), bytes.size(), &length);
    return std::string(bytes.data(), length);
}

Connection ReadConnection(napi_env env, napi_value value) {
    const auto field = [&](const char* name) {
        napi_value item;
        napi_get_named_property(env, value, name, &item);
        return ReadString(env, item);
    };
    return {field("server"), field("share"), field("username"), field("password"), field("domain")};
}

napi_value JsString(napi_env env, const std::string& text) {
    napi_value value;
    napi_create_string_utf8(env, text.data(), text.size(), &value);
    return value;
}

struct ListWork {
    napi_async_work work;
    napi_deferred deferred;
    Connection connection;
    std::string path, error;
    std::vector<Entry> entries;
};

void ListExecute(napi_env, void* data) {
    auto& task = *static_cast<ListWork*>(data);
    try {
        Session session(task.connection);
        auto* directory = smb2_opendir(session.context, task.path.c_str());
        if (!directory) throw std::runtime_error("drive_permission");
        while (auto* item = smb2_readdir(session.context, directory)) {
            const std::string name(item->name);
            if (name == "." || name == "..") continue;
            task.entries.push_back({name, item->st.smb2_type == SMB2_TYPE_DIRECTORY,
                item->st.smb2_size, item->st.smb2_mtime});
        }
        smb2_closedir(session.context, directory);
    } catch (const std::exception& error) { task.error = error.what(); }
}

void ListComplete(napi_env env, napi_status status, void* data) {
    std::unique_ptr<ListWork> task(static_cast<ListWork*>(data));
    if (status != napi_ok || !task->error.empty()) {
        napi_value error;
        napi_create_error(env, nullptr, JsString(env, task->error.empty() ? "drive_request_failed" : task->error), &error);
        napi_reject_deferred(env, task->deferred, error);
    } else {
        napi_value array;
        napi_create_array_with_length(env, task->entries.size(), &array);
        for (size_t i = 0; i < task->entries.size(); ++i) {
            const auto& entry = task->entries[i];
            napi_value item, directory, size, modified;
            napi_create_object(env, &item);
            napi_get_boolean(env, entry.directory, &directory);
            napi_create_double(env, static_cast<double>(entry.size), &size);
            napi_create_double(env, static_cast<double>(entry.modified), &modified);
            napi_set_named_property(env, item, "name", JsString(env, entry.name));
            napi_set_named_property(env, item, "directory", directory);
            napi_set_named_property(env, item, "size", size);
            napi_set_named_property(env, item, "modified", modified);
            napi_set_element(env, array, static_cast<uint32_t>(i), item);
        }
        napi_resolve_deferred(env, task->deferred, array);
    }
    napi_delete_async_work(env, task->work);
}

napi_value List(napi_env env, napi_callback_info info) {
    size_t count = 2;
    napi_value args[2], promise;
    napi_get_cb_info(env, info, &count, args, nullptr, nullptr);
    auto task = std::make_unique<ListWork>();
    task->connection = ReadConnection(env, args[0]);
    task->path = ReadString(env, args[1]);
    napi_create_promise(env, &task->deferred, &promise);
    napi_create_async_work(env, nullptr, JsString(env, "CloudSmbList"), ListExecute, ListComplete, task.get(), &task->work);
    napi_queue_async_work(env, task->work);
    task.release();
    return promise;
}

bool Send(int fd, const char* bytes, size_t length) {
    while (length > 0) {
        const auto sent = send(fd, bytes, length, MSG_NOSIGNAL);
        if (sent <= 0) return false;
        bytes += sent;
        length -= static_cast<size_t>(sent);
    }
    return true;
}

void Status(int fd, int code, const char* title) {
    const std::string header = "HTTP/1.1 " + std::to_string(code) + " " + title +
        "\r\nContent-Length: 0\r\nConnection: close\r\n\r\n";
    Send(fd, header.data(), header.size());
}

std::string DecodePath(const std::string& path) {
    std::string result;
    for (size_t i = 0; i < path.size(); ++i) {
        if (path[i] == '%' && i + 2 < path.size()) {
            const std::string hex = path.substr(i + 1, 2);
            result += static_cast<char>(std::stoi(hex, nullptr, 16));
            i += 2;
        } else { result += path[i]; }
    }
    return result;
}

class ReadServer {
    int listener = -1;
    uint16_t port = 0;
    std::thread acceptThread;
    std::mutex mutex;
    std::condition_variable closed;
    std::map<std::string, Connection> mounts;
    std::set<int> clients;
    bool stopping = false;

    void Serve(int fd) {
        bool headerSent = false;
        try {
            std::string header;
            char incoming[2048];
            while (header.find("\r\n\r\n") == std::string::npos && header.size() < 16384) {
                const auto length = recv(fd, incoming, sizeof(incoming), 0);
                if (length <= 0) return;
                header.append(incoming, static_cast<size_t>(length));
            }
            std::istringstream lines(header);
            std::string method, target, protocol, line, range;
            lines >> method >> target >> protocol;
            if (method != "GET" && method != "HEAD") { Status(fd, 405, "Method Not Allowed"); return; }
            while (std::getline(lines, line)) {
                const auto split = line.find(':');
                if (split == std::string::npos) continue;
                std::string name = line.substr(0, split);
                std::transform(name.begin(), name.end(), name.begin(), [](unsigned char c) { return std::tolower(c); });
                if (name == "range") range = line.substr(split + 1);
            }
            const auto split = target.find('/', 1);
            Connection config;
            {
                std::lock_guard<std::mutex> lock(mutex);
                auto mount = mounts.find(target.substr(1, split - 1));
                if (mount == mounts.end()) { Status(fd, 404, "Not Found"); return; }
                config = mount->second;
            }
            Session session(config);
            const std::string path = DecodePath(target.substr(split + 1));
            auto* file = smb2_open(session.context, path.c_str(), O_RDONLY);
            if (!file) { Status(fd, 404, "Not Found"); return; }
            const auto closeFile = [&](smb2fh* handle) { smb2_close(session.context, handle); };
            std::unique_ptr<smb2fh, decltype(closeFile)> owner(file, closeFile);
            smb2_stat_64 stat{};
            if (smb2_fstat(session.context, file, &stat) < 0) { Status(fd, 502, "Read Failed"); return; }
            uint64_t begin = 0;
            uint64_t end = stat.smb2_size == 0 ? 0 : stat.smb2_size - 1;
            const bool partial = !range.empty();
            if (partial) {
                const auto unit = range.find("bytes=");
                const auto dash = range.find('-', unit == std::string::npos ? 0 : unit + 6);
                if (unit == std::string::npos || dash == std::string::npos || range.find(',') != std::string::npos) {
                    Status(fd, 416, "Range Not Satisfiable"); return;
                }
                const std::string first = range.substr(unit + 6, dash - unit - 6);
                const std::string last = range.substr(dash + 1);
                if (first.empty()) {
                    const uint64_t suffix = std::stoull(last);
                    begin = suffix < stat.smb2_size ? stat.smb2_size - suffix : 0;
                } else {
                    begin = std::stoull(first);
                    if (!last.empty() && last[0] != '\r') end = std::min<uint64_t>(end, std::stoull(last));
                }
                if (stat.smb2_size == 0 || begin > end) { Status(fd, 416, "Range Not Satisfiable"); return; }
            }
            const uint64_t length = stat.smb2_size == 0 ? 0 : end - begin + 1;
            std::string response = partial ? "HTTP/1.1 206 Partial Content\r\n" : "HTTP/1.1 200 OK\r\n";
            response += "Content-Type: application/octet-stream\r\nAccept-Ranges: bytes\r\nCache-Control: no-store\r\nConnection: close\r\nContent-Length: " + std::to_string(length) + "\r\n";
            if (partial) response += "Content-Range: bytes " + std::to_string(begin) + "-" + std::to_string(end) + "/" + std::to_string(stat.smb2_size) + "\r\n";
            response += "\r\n";
            if (!Send(fd, response.data(), response.size())) return;
            headerSent = true;
            if (method == "HEAD") return;
            std::vector<uint8_t> buffer(std::min<uint32_t>(262144, smb2_get_max_read_size(session.context)));
            uint64_t position = begin;
            while (position - begin < length) {
                const auto request = static_cast<uint32_t>(std::min<uint64_t>(buffer.size(), end - position + 1));
                const int received = smb2_pread(session.context, file, buffer.data(), request, position);
                if (received <= 0 || !Send(fd, reinterpret_cast<char*>(buffer.data()), static_cast<size_t>(received))) return;
                position += static_cast<uint64_t>(received);
            }
        } catch (const std::exception&) { if (!headerSent) Status(fd, 502, "Read Failed"); }
    }

    void Accept() {
        while (true) {
            const int fd = accept(listener, nullptr, nullptr);
            if (fd < 0) return;
            timeval timeout{30, 0};
            setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &timeout, sizeof(timeout));
            setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &timeout, sizeof(timeout));
            {
                std::lock_guard<std::mutex> lock(mutex);
                if (stopping) { close(fd); return; }
                clients.insert(fd);
            }
            std::thread([this, fd] {
                Serve(fd);
                std::lock_guard<std::mutex> lock(mutex);
                close(fd);
                clients.erase(fd);
                closed.notify_all();
            }).detach();
        }
    }
public:
    uint16_t Mount(const std::string& key, const Connection& config) {
        std::lock_guard<std::mutex> lock(mutex);
        if (listener < 0) {
            listener = socket(AF_INET, SOCK_STREAM, 0);
            sockaddr_in address{};
            address.sin_family = AF_INET;
            address.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
            if (listener < 0 || bind(listener, reinterpret_cast<sockaddr*>(&address), sizeof(address)) < 0 || listen(listener, 8) < 0) {
                if (listener >= 0) close(listener);
                listener = -1;
                throw std::runtime_error("drive_request_failed");
            }
            socklen_t length = sizeof(address);
            getsockname(listener, reinterpret_cast<sockaddr*>(&address), &length);
            port = ntohs(address.sin_port);
            acceptThread = std::thread([this] { Accept(); });
        }
        mounts[key] = config;
        return port;
    }
    void Unmount(const std::string& key) {
        std::lock_guard<std::mutex> lock(mutex);
        mounts.erase(key);
    }
    void Stop() {
        {
            std::lock_guard<std::mutex> lock(mutex);
            stopping = true;
            if (listener >= 0) shutdown(listener, SHUT_RDWR);
            for (const int fd : clients) shutdown(fd, SHUT_RDWR);
        }
        if (acceptThread.joinable()) acceptThread.join();
        std::unique_lock<std::mutex> lock(mutex);
        closed.wait(lock, [this] { return clients.empty(); });
        if (listener >= 0) close(listener);
        listener = -1;
        mounts.clear();
    }
};

ReadServer server;

napi_value Mount(napi_env env, napi_callback_info info) {
    size_t count = 2;
    napi_value args[2], result;
    napi_get_cb_info(env, info, &count, args, nullptr, nullptr);
    try {
        const auto port = server.Mount(ReadString(env, args[0]), ReadConnection(env, args[1]));
        napi_create_uint32(env, port, &result);
        return result;
    } catch (const std::exception& error) { napi_throw_error(env, nullptr, error.what()); return nullptr; }
}

napi_value Unmount(napi_env env, napi_callback_info info) {
    size_t count = 1;
    napi_value args[1], result;
    napi_get_cb_info(env, info, &count, args, nullptr, nullptr);
    server.Unmount(ReadString(env, args[0]));
    napi_get_undefined(env, &result);
    return result;
}

napi_value Init(napi_env env, napi_value exports) {
    napi_property_descriptor properties[] = {
        {"list", nullptr, List, nullptr, nullptr, nullptr, napi_default, nullptr},
        {"mount", nullptr, Mount, nullptr, nullptr, nullptr, napi_default, nullptr},
        {"unmount", nullptr, Unmount, nullptr, nullptr, nullptr, napi_default, nullptr}
    };
    napi_define_properties(env, exports, 3, properties);
    napi_add_env_cleanup_hook(env, [](void*) { server.Stop(); }, nullptr);
    return exports;
}
napi_module module = {1, 0, nullptr, Init, "cloud_smb", nullptr, {0}};
}

extern "C" __attribute__((constructor)) void RegisterCloudSmb() { napi_module_register(&module); }

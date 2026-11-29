import { worker, MessageEvents } from '@kit.ArkTS';
import { OfflineTts, OfflineTtsConfig, TtsInput } from 'sherpa_onnx';
import { MatchaWorkerRequest, MatchaWorkerResponse } from '../model/MatchaWorkerMessage';

const port = worker.workerPort;
let engine: OfflineTts | null = null;

port.onmessage = (event: MessageEvents): void => {
  const request: MatchaWorkerRequest = event.data;
  if (request.shutdown) {
    engine = null;
    port.close();
    return;
  }
  const response = new MatchaWorkerResponse();
  try {
    if (engine === null) {
      const config = new OfflineTtsConfig();
      const directory = request.directory;
      config.model.matcha.acousticModel = `${directory}/model.onnx`;
      config.model.matcha.vocoder = `${directory}/vocos-22khz-univ.onnx`;
      config.model.matcha.lexicon = `${directory}/lexicon.txt`;
      config.model.matcha.tokens = `${directory}/tokens.txt`;
      config.model.matcha.dictDir = `${directory}/dict`;
      config.model.numThreads = 2;
      config.model.provider = 'cpu';
      config.ruleFsts = `${directory}/date.fst,${directory}/number.fst,${directory}/phone.fst`;
      engine = new OfflineTts(config);
    }
    const input = new TtsInput();
    input.text = request.text; input.sid = 0; input.speed = 1; input.enableExternalBuffer = false;
    const audio = engine.generate(input);
    response.pcm = new ArrayBuffer(audio.samples.length * 2);
    const samples = new Int16Array(response.pcm);
    for (let index = 0; index < samples.length; index++) {
      const sample = Math.max(-1, Math.min(1, audio.samples[index]));
      samples[index] = Math.round(sample * (sample < 0 ? 32768 : 32767));
    }
    response.sampleRate = audio.sampleRate;
    if (samples.length === 0) throw new Error('matcha_audio_empty');
  } catch (error) { response.error = error instanceof Error ? error.message : 'matcha_synthesis_failed'; }
  port.postMessage(response, [response.pcm]);
};

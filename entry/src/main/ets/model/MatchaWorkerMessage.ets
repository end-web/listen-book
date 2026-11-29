export class MatchaWorkerRequest {
  directory: string = '';
  text: string = '';
  shutdown: boolean = false;
}

export class MatchaWorkerResponse {
  pcm: ArrayBuffer = new ArrayBuffer(0);
  sampleRate: number = 0;
  error: string = '';
}

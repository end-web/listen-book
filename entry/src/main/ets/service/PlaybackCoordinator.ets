/** 统一音频与朗读的播控归属，主动播放时交接。 */
export class PlaybackCoordinator {
  static speechActive: boolean = false;
  static stopSpeech: (() => Promise<void>) | null = null;
  static stopPreview: (() => void) | null = null;

  static async useAudio(): Promise<boolean> {
    PlaybackCoordinator.stopPreview?.();
    if (PlaybackCoordinator.speechActive) {
      await PlaybackCoordinator.stopSpeech?.();
    }
    return !PlaybackCoordinator.speechActive;
  }
}

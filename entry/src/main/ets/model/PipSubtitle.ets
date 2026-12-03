export class PipSubtitleAppearance {
  fontSize: number = 20;
  textColor: string = '#A8E6CF';
  backgroundColor: string = '#000000';
}

@ObservedV2
export class PipSubtitleState {
  private static singleton: PipSubtitleState | null = null;

  static get current(): PipSubtitleState {
    if (PipSubtitleState.singleton === null) {
      PipSubtitleState.singleton = new PipSubtitleState();
    }
    return PipSubtitleState.singleton;
  }

  @Trace visible: boolean = false;
  @Trace busy: boolean = false;
  @Trace title: string = '';
  @Trace text: string = '';
  @Trace fontSize: number = 20;
  @Trace textColor: string = '#A8E6CF';
  @Trace backgroundColor: string = '#000000';
}

export const MATCHA_PROVIDER: string = 'local-matcha';
export const MATCHA_MODEL_IDS: string[] = ['matcha-zh-vivian-emo', 'matcha-zh-unclefu-emo',
  'matcha-zh-m04-emo', 'matcha-zh-m03-emo', 'matcha-zh-m01-emo',
  'matcha-zh-f03-emo', 'matcha-zh-f02-emo', 'matcha-zh-f01-emo'];
export const MATCHA_MODEL_NAMES: Resource[] = [$r('app.string.matcha_voice_vivian'), $r('app.string.matcha_voice_unclefu'),
  $r('app.string.matcha_voice_m04'), $r('app.string.matcha_voice_m03'), $r('app.string.matcha_voice_m01'),
  $r('app.string.matcha_voice_f03'), $r('app.string.matcha_voice_f02'), $r('app.string.matcha_voice_f01')];

export class MatchaPackageVoice {
  id: number = 0;
  name: string = '';
  lang: string = 'zh';
  gender: string = '';
}

export class MatchaPackage {
  name: string = '';
  type: number = 1;
  engine: string = '';
  voices: MatchaPackageVoice[] = [];
}

@ObservedV2
export class MatchaInstalledModel {
  @Trace id: string = '';
  @Trace name: string = '';
  @Trace gender: string = '';
  @Trace bytes: number = 0;
  @Trace enabled: boolean = true;
}

@ObservedV2
export class MatchaModelState {
  @Trace ready: boolean = false;
  @Trace busy: boolean = false;
  @Trace models: MatchaInstalledModel[] = [];
  @Trace current: number = 0;
  @Trace total: number = 0;
  @Trace result: ResourceStr = '';
}

export class MatchaImportResult {
  imported: string[] = [];
  failed: number = 0;
}


import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { util } from '@kit.ArkTS';
import { fileIo, picker } from '@kit.CoreFileKit';
import { zlib } from '@kit.BasicServicesKit';
import { CustomTtsConfig } from '../../model/CustomTtsConfig';
import { MATCHA_MODEL_IDS, MATCHA_MODEL_NAMES, MATCHA_PROVIDER, MatchaPackage, MatchaInstalledModel,
  MatchaModelState, MatchaImportResult } from '../../model/MatchaTts';

export class MatchaModelService {
  static readonly instance: MatchaModelService = new MatchaModelService();
  readonly state: MatchaModelState = new MatchaModelState();
  private initialization: Promise<void> | null = null;
  private root: string = '';
  private group: string = '';
  private names: Map<string, string> = new Map<string, string>();
  private store: preferences.Preferences | null = null;

  initialize(context: common.Context): Promise<void> {
    if (this.initialization === null) this.initialization = this.load(context);
    return this.initialization;
  }

  private async load(context: common.Context): Promise<void> {
    this.root = `${context.filesDir}/matcha_models`;
    this.group = context.resourceManager.getStringSync($r('app.string.matcha_title').id);
    this.store = await preferences.getPreferences(context, { name: 'matcha_models' });
    for (let index = 0; index < MATCHA_MODEL_IDS.length; index++) {
      this.names.set(MATCHA_MODEL_IDS[index], context.resourceManager.getStringSync(MATCHA_MODEL_NAMES[index].id));
    }
    if (!await fileIo.access(this.root)) await fileIo.mkdir(this.root, true);
    const models: MatchaInstalledModel[] = [];
    for (const id of MATCHA_MODEL_IDS) {
      const directory = `${this.root}/${id}`;
      if (await fileIo.access(`${directory}/tts.json`)) models.push(await this.readModel(directory, id));
    }
    this.state.models = models;
    this.state.ready = true;
  }

  directory(id: string): string {
    if (!this.state.models.some((model: MatchaInstalledModel): boolean => model.id === id && model.enabled)) {
      throw new Error('matcha_model_missing');
    }
    return `${this.root}/${id}`;
  }

  voices(): CustomTtsConfig[] {
    return this.state.models.filter((model: MatchaInstalledModel): boolean => model.enabled).map((model: MatchaInstalledModel): CustomTtsConfig => {
      const voice = new CustomTtsConfig();
      voice.provider = MATCHA_PROVIDER; voice.modelId = model.id; voice.id = `matcha:${model.id}`;
      voice.name = model.name; voice.group = this.group; voice.voiceGender = model.gender;
      return voice;
    });
  }

  private async readModel(directory: string, id: string): Promise<MatchaInstalledModel> {
    const file = await fileIo.open(`${directory}/tts.json`, fileIo.OpenMode.READ_ONLY);
    let text = '';
    try {
      const buffer = new ArrayBuffer((await fileIo.stat(file.fd)).size);
      await fileIo.read(file.fd, buffer);
      const data = new Uint8Array(buffer);
      try { text = util.TextDecoder.create('utf-8', { fatal: true }).decodeToString(data); }
      catch (_encoding) { text = util.TextDecoder.create('gb18030').decodeToString(data); }
    } finally { await fileIo.close(file); }
    const pack: MatchaPackage = JSON.parse(text);
    if (pack.engine !== 'matcha' || pack.name !== id || pack.voices.length !== 1) throw new Error('matcha_package');
    const model = new MatchaInstalledModel();
    model.id = id; model.name = this.names.get(id) ?? pack.voices[0].name; model.gender = pack.voices[0].gender;
    model.enabled = this.store?.getSync(id, true) !== false;
    for (const path of await fileIo.listFile(directory, { recursion: true })) {
      const info = await fileIo.stat(`${directory}/${path}`);
      if (info.isFile()) model.bytes += info.size;
    }
    return model;
  }

  async pick(context: common.UIAbilityContext, beforeChange: () => Promise<void>, expectedId: string = ''): Promise<MatchaImportResult> {
    await this.initialize(context);
    const result = new MatchaImportResult();
    this.state.busy = true; this.state.current = 0; this.state.total = 0;
    try {
      const options = new picker.DocumentSelectOptions();
      options.maxSelectNumber = expectedId ? 1 : MATCHA_MODEL_IDS.length;
      options.fileSuffixFilters = [`${this.group}|.zip`];
      const uris = await new picker.DocumentViewPicker(context).select(options);
      if (uris.length === 0) return result;
      await beforeChange();
      this.state.total = uris.length;
      for (const uri of uris) {
        this.state.current++;
        try {
          for (const id of await this.importZip(context, uri, expectedId)) result.imported.push(id);
        }
        catch (_error) { result.failed++; }
      }
      this.state.result = $r('app.string.matcha_import_result', result.imported.length, result.failed);
      return result;
    } finally { this.state.busy = false; }
  }

  private async importZip(context: common.Context, uri: string, expectedId: string): Promise<string[]> {
    const temporary = `${context.cacheDir}/matcha_import`;
    await fileIo.mkdir(temporary, true);
    const zip = `${temporary}/model.zip`;
    const unpacked = `${temporary}/content`;
    try {
      await fileIo.mkdir(unpacked, true);
      const source = await fileIo.open(uri, fileIo.OpenMode.READ_ONLY);
      try { await fileIo.copyFile(source.fd, zip); }
      finally { await fileIo.close(source); }
      await zlib.decompressFile(zip, unpacked);
      const names = await fileIo.listFile(unpacked);
      const ids = MATCHA_MODEL_IDS.filter((id: string): boolean => names.includes(id) && (!expectedId || id === expectedId));
      if (ids.length === 0) throw new Error('matcha_package');
      for (const id of ids) {
        const directory = `${unpacked}/${id}`;
        const model = await this.readModel(directory, id);
        const target = `${this.root}/${id}`;
        if (await fileIo.access(target)) await fileIo.rmdir(target);
        await fileIo.rename(directory, target);
        this.state.models = this.state.models.filter((item: MatchaInstalledModel): boolean => item.id !== id).concat([model]);
      }
      return ids;
    } finally { await fileIo.rmdir(temporary); }
  }

  async remove(id: string = ''): Promise<void> {
    this.state.busy = true;
    this.state.current = 0; this.state.total = 0; this.state.result = '';
    try {
      const models = this.state.models.filter((model: MatchaInstalledModel): boolean => !id || model.id === id);
      for (const model of models) {
        await fileIo.rmdir(`${this.root}/${model.id}`);
        await this.store?.delete(model.id);
        this.state.models = this.state.models.filter((item: MatchaInstalledModel): boolean => item.id !== model.id);
      }
      await this.store?.flush();
    } finally { this.state.busy = false; }
  }

  async setEnabled(id: string, enabled: boolean): Promise<void> {
    this.state.busy = true;
    this.state.current = 0; this.state.total = 0; this.state.result = '';
    try {
      const models = this.state.models.filter((model: MatchaInstalledModel): boolean => !id || model.id === id);
      for (const model of models) {
        await this.store?.put(model.id, enabled);
        model.enabled = enabled;
      }
      await this.store?.flush();
    } finally { this.state.busy = false; }
  }
}

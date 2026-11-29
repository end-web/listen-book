import { common } from '@kit.AbilityKit';
import { fileIo } from '@kit.CoreFileKit';
import { emitter } from '@kit.BasicServicesKit';
import { CustomTtsConfig } from '../../model/CustomTtsConfig';
import { Book } from '../../model/Book';
import { JianjianAiError, JianjianAiErrorCode } from '../../model/JianjianAi';
import { RoleAnalysisWindow, RoleBookSettings, RoleChapterAnalysis, RoleDialogue, RoleSpeaker, RoleSpeechState,
  RoleSpeechSample, RoleSpeechBook, RoleVoiceOption, RoleVoiceRequest, RoleInferenceRequest, RoleModelAnswer } from '../../model/RoleSpeech';
import { DataService } from '../DataService';
import { JianjianAiService } from '../JianjianAiService';
import { RoleAiService } from './RoleAiService';
import { RoleSpeechPlanner } from './RoleSpeechPlanner';
import { RoleVoiceMetadata } from './RoleVoiceMetadata';

export const ROLE_SPEECH_UPDATED: string = 'app.role-speech.updated';

/** 保存每书音色与章节对白，整章识别并逐批交付已确认的配音。 */
export class RoleSpeechService {
  private static instance: RoleSpeechService | null = null;
  readonly state: RoleSpeechState = new RoleSpeechState();
  private book: RoleBookSettings = new RoleBookSettings();
  private bookPath: string = '';
  private content: string = '';
  private dialogues: RoleDialogue[] = [];
  private windows: RoleAnalysisWindow[] = [];
  private pending: Map<number, Promise<void>> = new Map<number, Promise<void>>();
  private epoch: number = 0;
  private failed: boolean = false;
  private voices: RoleVoiceOption[] = [];
  private saveChain: Promise<void> = Promise.resolve();
  private aheadClient: JianjianAiService = new JianjianAiService();

  static getInstance(): RoleSpeechService {
    if (RoleSpeechService.instance === null) RoleSpeechService.instance = new RoleSpeechService();
    return RoleSpeechService.instance;
  }

  get enabled(): boolean { return RoleAiService.instance.state.enabled; }

  static async listBooks(context: common.Context): Promise<RoleSpeechBook[]> {
    const directory = `${context.filesDir}/role_speech`;
    if (!await fileIo.access(directory)) return [];
    const library = await DataService.getBooks(context);
    const books: RoleSpeechBook[] = [];
    for (const name of await fileIo.listFile(directory)) {
      if (!name.startsWith('book-') || !name.endsWith('.json')) continue;
      try {
        const path = `${directory}/${name}`;
        const saved: RoleBookSettings = JSON.parse(await fileIo.readText(path));
        if (saved.speakers.length === 0) continue;
        const book = new RoleSpeechBook();
        book.bookId = saved.bookId;
        book.bookTitle = saved.bookTitle || library.find((item: Book): boolean => item.id === saved.bookId)?.title || saved.bookId;
        book.speakerCount = saved.speakers.length;
        book.updatedAt = (await fileIo.stat(path)).mtime;
        books.push(book);
      } catch (_error) { /* 继续读取已保存的书籍。 */ }
    }
    return books.sort((left: RoleSpeechBook, right: RoleSpeechBook): number => right.updatedAt - left.updatedAt);
  }

  setVoices(configs: CustomTtsConfig[], selected: string): void {
    this.voices = RoleAiService.voiceOptions(configs, selected);
  }

  hasInvalidVoices(): boolean {
    return this.voiceUnavailable(this.book.narratorVoiceId) || this.voiceUnavailable(this.book.dialogueVoiceId) ||
      this.book.speakers.some((speaker: RoleSpeaker): boolean => this.voiceNeedsMatch(speaker));
  }

  async refreshInvalidVoices(client: JianjianAiService, active: () => boolean): Promise<void> {
    const ticket = this.epoch;
    this.state.analysing = true; this.state.error = '';
    try {
      const narratorInvalid = this.voiceUnavailable(this.book.narratorVoiceId);
      const dialogueInvalid = this.voiceUnavailable(this.book.dialogueVoiceId);
      if (narratorInvalid || dialogueInvalid) {
        if (narratorInvalid) this.book.narratorVoiceId = '';
        if (dialogueInvalid) this.book.dialogueVoiceId = '';
        await this.save();
        this.publish();
      }
      if (!this.enabled || !RoleAiService.instance.state.configured || this.voices.length === 0) return;
      for (const speaker of this.book.speakers) {
        if (ticket !== this.epoch || !active()) return;
        if (!this.voiceNeedsMatch(speaker)) continue;
        const request = new RoleVoiceRequest();
        request.speaker.id = speaker.id; request.speaker.name = speaker.name;
        request.speaker.profile = speaker.profile; request.speaker.voiceSource = 'ai';
        request.speaker.gender = RoleVoiceMetadata.gender(speaker.gender);
        request.speaker.genderSource = speaker.genderSource ?? 'ai';
        request.speaker.age = RoleVoiceMetadata.age(speaker.age);
        request.speaker.ageSource = speaker.ageSource ?? 'ai';
        request.known = this.book.speakers;
        request.voices = this.voices; request.context = this.voiceContext(speaker.id);
        const match = await RoleAiService.instance.reassign(request, client);
        if (ticket !== this.epoch || !active()) return;
        await this.setVoice(speaker.id, match.voiceId, 'ai', match.profile, match.gender,
          speaker.genderSource ?? 'ai', match.age, speaker.ageSource ?? 'ai');
      }
    } catch (error) {
      if (active() && ticket === this.epoch) {
        this.state.error = JianjianAiService.errorText(error instanceof Error ? error : new Error(String(error)));
      }
    } finally {
      if (ticket === this.epoch) this.state.analysing = false;
    }
  }

  boundaries(): number[] {
    const result: number[] = this.enabled ? [0, this.content.length] : [];
    if (this.enabled) for (const dialogue of this.dialogues) result.push(dialogue.start, dialogue.end);
    return result;
  }

  private save(): Promise<void> {
    const path = this.bookPath;
    const bookId = this.book.bookId;
    this.book.bookTitle = this.state.bookTitle;
    const content = JSON.stringify(this.book);
    const task = this.saveChain.catch((): void => {}).then(async (): Promise<void> => {
      const file = await fileIo.open(path, fileIo.OpenMode.CREATE | fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.TRUNC);
      try { await fileIo.write(file.fd, content); }
      finally { await fileIo.close(file); }
      emitter.emit<string>(ROLE_SPEECH_UPDATED, { data: bookId });
    });
    this.saveChain = task;
    return task;
  }

  async selectBook(context: common.Context, id: string, title: string): Promise<void> {
    if (this.state.bookId === id && this.bookPath) { this.state.bookTitle = title; return; }
    const ticket = this.epoch;
    const directory = `${context.filesDir}/role_speech`;
    if (!await fileIo.access(directory)) await fileIo.mkdir(directory, true);
    let settings = new RoleBookSettings();
    settings.bookId = id;
    let path = `${directory}/book-${Date.now()}.json`;
    for (const name of await fileIo.listFile(directory)) {
      if (!name.startsWith('book-') || !name.endsWith('.json')) continue;
      try {
        const saved: RoleBookSettings = JSON.parse(await fileIo.readText(`${directory}/${name}`));
        if (saved.bookId === id) { settings = saved; path = `${directory}/${name}`; break; }
      } catch (_error) { /* 继续查找本书设置。 */ }
    }
    if (ticket !== this.epoch) return;
    settings.chapters = settings.chapters ?? [];
    this.book = settings; this.bookPath = path;
    this.state.bookId = id; this.state.bookTitle = title; this.publish();
  }

  private publish(): void {
    this.state.narratorVoiceId = this.book.narratorVoiceId;
    this.state.dialogueVoiceId = this.book.dialogueVoiceId;
    this.state.speakers = this.book.speakers.slice();
  }

  async deleteBook(): Promise<void> {
    if (this === RoleSpeechService.instance) this.cancel();
    await this.saveChain;
    await fileIo.unlink(this.bookPath);
    this.book = new RoleBookSettings();
    this.bookPath = ''; this.content = ''; this.dialogues = []; this.windows = [];
    this.state.bookId = ''; this.state.bookTitle = ''; this.state.error = '';
    this.failed = false;
    this.publish();
  }

  async setVoice(roleId: string, voiceId: string, source: string = 'manual', profile: string = '',
    gender: string = 'pending', genderSource: string = 'ai', age: string = 'pending', ageSource: string = 'ai'): Promise<void> {
    if (!this.bookPath) return;
    if (roleId === '@narrator') this.book.narratorVoiceId = voiceId;
    else if (roleId === '@dialogue') this.book.dialogueVoiceId = voiceId;
    else {
      const speaker = this.book.speakers.find((item: RoleSpeaker): boolean => item.id === roleId);
      if (!speaker) return;
      speaker.voiceId = voiceId;
      speaker.voiceSource = source;
      speaker.gender = gender; speaker.genderSource = genderSource;
      speaker.age = age; speaker.ageSource = ageSource;
      if (profile) speaker.profile = profile;
    }
    await this.save();
    this.publish();
  }

  sample(roleId: string): string {
    if (roleId === '@narrator') {
      let start = 0;
      for (const dialogue of this.dialogues) {
        const text = this.content.substring(start, dialogue.start).trim();
        if (text) return text.slice(0, 120);
        start = dialogue.end;
      }
      return this.content.substring(start).trim().slice(0, 120);
    }
    const speaker = this.book.speakers.find((item: RoleSpeaker): boolean => item.id === roleId);
    const dialogue = this.dialogues.find((item: RoleDialogue): boolean =>
      roleId === '@dialogue' ? item.speaker === '?' : speaker !== undefined && item.speaker === speaker.name);
    return dialogue ? this.content.substring(dialogue.start, dialogue.end).trim().slice(0, 120) : '';
  }

  voiceContext(roleId: string): string {
    const speaker = this.book.speakers.find((item: RoleSpeaker): boolean => item.id === roleId);
    if (!speaker) return '';
    const dialogue = this.dialogues.find((item: RoleDialogue): boolean => item.speaker === speaker.name);
    const start = dialogue?.start ?? this.content.indexOf(speaker.name);
    if (start < 0) return '';
    return this.content.substring(Math.max(0, start - 1200), Math.min(this.content.length, (dialogue?.end ?? start) + 1200));
  }

  preview(offset: number): RoleSpeechSample[] {
    const samples: RoleSpeechSample[] = [];
    let start = Math.max(0, Math.min(offset, this.content.length));
    const limit = Math.min(this.content.length, start + 300);
    while (start < limit && samples.length < 6) {
      const dialogue = this.dialogueAt(start);
      const next = dialogue?.end ?? this.dialogues.find((item: RoleDialogue): boolean => item.start > start)?.start ?? limit;
      const end = Math.min(limit, next);
      if (end <= start) break;
      const text = this.content.substring(start, end).trim();
      if (text) samples.push(new RoleSpeechSample(text, this.voiceAt(start)));
      start = end;
    }
    return samples;
  }

  async prepare(context: common.Context, bookId: string, title: string, chapter: string,
    content: string, quotes: string): Promise<void> {
    this.cancel();
    const ticket = this.epoch;
    this.content = ''; this.dialogues = []; this.windows = [];
    this.failed = false; this.state.error = '';
    await RoleAiService.instance.initialize(context);
    await this.selectBook(context, bookId, title);
    if (ticket !== this.epoch || !this.enabled) return;
    this.activateChapter(chapter, content, quotes);
  }

  private chapterAnalysis(chapter: string, content: string, quotes: string): RoleChapterAnalysis {
    let analysis = this.book.chapters.find((item: RoleChapterAnalysis): boolean => item.chapter === chapter);
    if (analysis === undefined) {
      analysis = new RoleChapterAnalysis();
      analysis.chapter = chapter;
      analysis.dialogues = RoleSpeechPlanner.dialogues(content, quotes);
      this.book.chapters.push(analysis);
    }
    return analysis;
  }

  activateChapter(chapter: string, content: string, quotes: string): void {
    this.cancel();
    this.failed = false;
    this.state.error = '';
    this.content = content;
    this.dialogues = this.enabled ? this.chapterAnalysis(chapter, content, quotes).dialogues : [];
    this.windows = RoleSpeechPlanner.windows(this.dialogues);
    for (const window of this.windows) {
      window.complete = window.indices.every((id: number): boolean => this.dialogues[id].complete);
    }
  }

  cancel(): void {
    this.epoch++; this.pending.clear(); this.state.analysing = false;
    RoleAiService.instance.cancel();
    this.cancelAhead();
  }

  cancelAhead(): void { this.aheadClient.cancel(); }

  chapterBoundaries(chapter: string, content: string, quotes: string): number[] {
    if (!this.enabled) return [];
    const boundaries: number[] = [0, content.length];
    for (const dialogue of this.chapterAnalysis(chapter, content, quotes).dialogues) {
      boundaries.push(dialogue.start, dialogue.end);
    }
    return boundaries;
  }

  async prepareAhead(chapter: string, content: string, quotes: string,
    active: () => boolean, onReady: () => void): Promise<void> {
    if (!this.enabled) return;
    const analysis = this.chapterAnalysis(chapter, content, quotes);
    for (const task of this.pending.values()) await task;
    for (const window of RoleSpeechPlanner.windows(analysis.dialogues)) {
      if (!active() || !this.enabled) return;
      if (window.indices.every((id: number): boolean => this.dialogueReady(analysis.dialogues[id]))) continue;
      const request = RoleSpeechPlanner.request(content, analysis.dialogues, window);
      const result = await RoleAiService.instance.infer(request, this.book.speakers, this.voices, this.aheadClient);
      if (!active() || !this.enabled) return;
      this.applyAnswers(analysis.dialogues, window, request, result);
      await this.save();
      if (!active() || !this.enabled) return;
      onReady();
    }
  }

  chapterReadyAt(chapter: string, offset: number): boolean {
    if (!this.enabled) return true;
    const analysis = this.book.chapters.find((item: RoleChapterAnalysis): boolean => item.chapter === chapter);
    const dialogue = analysis?.dialogues.find((item: RoleDialogue): boolean => item.start <= offset && item.end > offset);
    return dialogue === undefined || this.dialogueReady(dialogue);
  }

  chapterVoiceAt(chapter: string, offset: number): string {
    if (!this.enabled) return '';
    const analysis = this.book.chapters.find((item: RoleChapterAnalysis): boolean => item.chapter === chapter);
    const dialogue = analysis?.dialogues.find((item: RoleDialogue): boolean => item.start <= offset && item.end > offset);
    if (!dialogue) return this.book.narratorVoiceId;
    const speaker = this.book.speakers.find((item: RoleSpeaker): boolean => item.name === dialogue.speaker);
    return speaker && speaker.voiceId ? speaker.voiceId : this.book.dialogueVoiceId;
  }

  private dialogueAt(offset: number): RoleDialogue | undefined {
    let low = 0; let high = this.dialogues.length;
    while (low < high) {
      const middle = Math.floor((low + high) / 2);
      if (this.dialogues[middle].end <= offset) low = middle + 1;
      else high = middle;
    }
    const item = this.dialogues[low];
    return item && item.start <= offset ? item : undefined;
  }

  readyAt(offset: number): boolean {
    if (!this.enabled || this.failed) return true;
    const dialogue = this.dialogueAt(offset);
    if (!dialogue) return true;
    return this.dialogueReady(dialogue);
  }

  private dialogueReady(dialogue: RoleDialogue): boolean {
    const speaker = this.book.speakers.find((item: RoleSpeaker): boolean => item.name === dialogue.speaker);
    return dialogue.complete && (speaker === undefined || !this.voiceNeedsMatch(speaker));
  }

  private voiceNeedsMatch(speaker: RoleSpeaker): boolean {
    return this.voiceUnavailable(speaker.voiceId);
  }

  private voiceUnavailable(id: string): boolean {
    return id.length > 0 && !this.voices.some((voice: RoleVoiceOption): boolean => voice.id === id);
  }

  chapterReady(): boolean {
    return !this.enabled || this.failed || this.dialogues.every((dialogue: RoleDialogue): boolean => this.dialogueReady(dialogue));
  }

  async ensureChapter(onReady: (() => void) | null = null): Promise<void> {
    if (!this.enabled || this.failed) return;
    const ticket = this.epoch;
    for (const task of this.pending.values()) await task;
    if (ticket !== this.epoch || !this.enabled || this.failed) return;
    onReady?.();
    for (let index = 0; index < this.windows.length; index++) {
      if (ticket !== this.epoch || !this.enabled || this.failed) return;
      const window = this.windows[index];
      if (window.indices.every((id: number): boolean => this.dialogueReady(this.dialogues[id]))) continue;
      await this.analyse(index);
      if (ticket !== this.epoch || !this.enabled || this.failed) return;
      onReady?.();
    }
  }

  voiceAt(offset: number): string {
    if (!this.enabled) return '';
    const dialogue = this.dialogueAt(offset);
    if (!dialogue) return this.book.narratorVoiceId;
    const speaker = this.book.speakers.find((item: RoleSpeaker): boolean => item.name === dialogue.speaker);
    return speaker !== undefined && speaker.voiceId.length > 0 ? speaker.voiceId : this.book.dialogueVoiceId;
  }

  private analyse(index: number): Promise<void> {
    const existing = this.pending.get(index);
    if (existing !== undefined) return existing;
    const ticket = this.epoch;
    const window = this.windows[index];
    const task = (async (): Promise<void> => {
      try {
        this.state.analysing = true;
        const request = RoleSpeechPlanner.request(this.content, this.dialogues, window);
        const result = await RoleAiService.instance.infer(request, this.book.speakers, this.voices);
        if (ticket !== this.epoch || !this.enabled) return;
        this.applyAnswers(this.dialogues, window, request, result);
        await this.save();
      } catch (error) {
        if (ticket !== this.epoch) return;
        if (!(error instanceof JianjianAiError && error.code === JianjianAiErrorCode.CANCELLED)) {
          this.failed = true;
          this.state.error = JianjianAiService.errorText(error instanceof Error ? error : new Error(String(error)));
        }
      } finally {
        if (ticket === this.epoch) { this.pending.delete(index); this.state.analysing = this.pending.size > 0; }
      }
    })();
    this.pending.set(index, task);
    return task;
  }

  private applyAnswers(dialogues: RoleDialogue[], window: RoleAnalysisWindow, request: RoleInferenceRequest,
    result: RoleModelAnswer[]): void {
    const answers = RoleSpeechPlanner.answers(result, window.indices.length, request.context, this.book.speakers, this.voices);
    for (let position = 0; position < window.indices.length; position++) {
      const dialogue = dialogues[window.indices[position]];
      const answer = answers[position];
      const name = answer.speaker;
      if (name !== '?') {
        let speaker = this.book.speakers.find((item: RoleSpeaker): boolean => item.name === name);
        if (!speaker) {
          speaker = new RoleSpeaker(); speaker.name = name; speaker.id = name;
          speaker.voiceId = answer.voiceId; speaker.voiceSource = 'ai';
          this.book.speakers.push(speaker);
        }
        if (speaker.voiceSource === 'ai' || this.voiceNeedsMatch(speaker)) {
          speaker.voiceId = answer.voiceId; speaker.voiceSource = 'ai';
        }
        if (speaker.genderSource !== 'manual') {
          if (answer.gender !== 'pending' || !speaker.gender) speaker.gender = answer.gender;
          speaker.genderSource = 'ai';
        }
        if (speaker.ageSource !== 'manual') {
          speaker.age = answer.age; speaker.ageSource = 'ai';
        }
        if (answer.profile) speaker.profile = answer.profile;
      }
      dialogue.speaker = name; dialogue.complete = true;
    }
    window.complete = true; this.publish();
  }

  async retryChapter(): Promise<void> {
    this.cancel();
    for (const dialogue of this.dialogues) { dialogue.complete = false; dialogue.speaker = '?'; }
    for (const window of this.windows) window.complete = false;
    this.failed = false; this.state.error = '';
    if (this.bookPath) await this.save();
  }
}

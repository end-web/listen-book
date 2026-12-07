import { fileIo } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';
import { BookCoverImageService } from './BookCoverImageService';
import { Kf8BookText } from './Kf8BookText';
import { MobiHuffDecoder } from './MobiHuffDecoder';
import { decodeMobiBatch } from 'libhsda_core.so';

export class MobiBookInfo {
  title: string = '';
  author: string = '';
  textLength: number = 0;
  cover: string = '';
  coverOffset: number = -1;
  thumbnailOffset: number = -1;
  encoding: string = 'utf-8';
  firstImageRecord: number = -1;
  textRecords: number = 0;
  recordOffsets: number[] = [];
  kf8: boolean = false;
  hybridHeaderRecord: number = -1;
}

class MobiTextLayout {
  bodyLength: number;
  totalLength: number;
  constructor(length: number) { this.bodyLength = length; this.totalLength = length; }
}

/** Bounded MOBI6/KF8 reads; hybrid MOBI uses its legacy rendition. */
export class MobiBookParser {
  static readonly MAX_FILE_BYTES: number = 128 * 1024 * 1024;
  static readonly MAX_TEXT_BYTES: number = 32 * 1024 * 1024;

  private static invalid(): Error { return new Error('import_mobi_invalid'); }

  private static u16(bytes: Uint8Array, offset: number): number {
    if (offset < 0 || offset + 2 > bytes.length) throw MobiBookParser.invalid();
    return bytes[offset] * 256 + bytes[offset + 1];
  }

  private static u32(bytes: Uint8Array, offset: number): number {
    return MobiBookParser.u16(bytes, offset) * 65536 + MobiBookParser.u16(bytes, offset + 2);
  }

  private static signature(bytes: Uint8Array, offset: number, value: string): boolean {
    for (let index = 0; index < value.length; index++) {
      if (bytes[offset + index] !== value.charCodeAt(index)) return false;
    }
    return true;
  }

  private static async readBytes(fd: number, offset: number, length: number,
    limit: number = 1024 * 1024): Promise<Uint8Array> {
    if (length <= 0 || length > limit) throw MobiBookParser.invalid();
    const bytes = new Uint8Array(length);
    let read = 0;
    while (read < length) {
      const buffer = new ArrayBuffer(length - read);
      const count = await fileIo.read(fd, buffer, { offset: offset + read, length: length - read });
      if (count <= 0) throw MobiBookParser.invalid();
      bytes.set(new Uint8Array(buffer, 0, count), read);
      read += count;
    }
    return bytes;
  }

  private static decode(bytes: Uint8Array, encoding: string): string {
    return util.TextDecoder.create(encoding).decodeToString(bytes).replace(/\u0000/g, '').trim();
  }

  /** recindex is one-based and relative to the first image record. */
  static async readImage(fd: number, info: MobiBookInfo, recindex: number): Promise<ArrayBuffer> {
    const record = info.firstImageRecord + recindex - 1;
    if (!Number.isInteger(recindex) || recindex < 1 || info.firstImageRecord <= info.textRecords ||
      record < info.firstImageRecord || record + 1 >= info.recordOffsets.length) {
      throw new Error('import_mobi_image_missing');
    }
    const length = info.recordOffsets[record + 1] - info.recordOffsets[record];
    if (length <= 0 || length > 20 * 1024 * 1024) throw new Error('import_mobi_image_limit');
    return (await MobiBookParser.readBytes(fd, info.recordOffsets[record], length, 20 * 1024 * 1024)).buffer;
  }

  private static metadata(header: Uint8Array, headerLength: number, encoding: string): MobiBookInfo {
    const info = new MobiBookInfo();
    info.encoding = encoding;
    info.textLength = MobiBookParser.u32(header, 4);
    const titleOffset = MobiBookParser.u32(header, 84);
    const titleLength = MobiBookParser.u32(header, 88);
    if (titleLength > 0) {
      if (titleOffset < 16 + headerLength || titleOffset + titleLength > header.length) {
        throw MobiBookParser.invalid();
      }
      info.title = MobiBookParser.decode(header.subarray(titleOffset, titleOffset + titleLength), encoding);
    }
    if (headerLength < 116 || (MobiBookParser.u32(header, 128) & 0x40) === 0) return info;
    const start = 16 + headerLength;
    if (!MobiBookParser.signature(header, start, 'EXTH')) throw MobiBookParser.invalid();
    const end = start + MobiBookParser.u32(header, start + 4);
    const count = MobiBookParser.u32(header, start + 8);
    if (end > header.length || end < start + 12 || count > (end - start - 12) / 8) {
      throw MobiBookParser.invalid();
    }
    let offset = start + 12;
    for (let index = 0; index < count; index++) {
      if (offset + 8 > end) throw MobiBookParser.invalid();
      const type = MobiBookParser.u32(header, offset);
      const length = MobiBookParser.u32(header, offset + 4);
      if (length < 8 || offset + length > end) throw MobiBookParser.invalid();
      if (type === 100 || type === 503) {
        const value = MobiBookParser.decode(header.subarray(offset + 8, offset + length), encoding);
        if (type === 100 && !info.author) info.author = value;
        if (type === 503 && value) info.title = value;
      } else if (type === 121 && length === 12) {
        const record = MobiBookParser.u32(header, offset + 8);
        if (record !== 0xFFFFFFFF) info.hybridHeaderRecord = record;
      } else if ((type === 201 || type === 202) && length === 12) {
        const imageOffset = MobiBookParser.u32(header, offset + 8);
        if (imageOffset !== 0xFFFFFFFF) {
          if (type === 201) info.coverOffset = imageOffset;
          else info.thumbnailOffset = imageOffset;
        }
      }
      offset += length;
    }
    info.title = info.title.substring(0, 512);
    info.author = info.author.substring(0, 512);
    return info;
  }

  private static async extractCover(fd: number, firstImage: number, offsets: number[], textRecords: number,
    info: MobiBookInfo, directory: string): Promise<string> {
    if (directory.length === 0 || firstImage <= textRecords || firstImage >= offsets.length - 1) return '';
    const candidates: number[] = [];
    if (info.coverOffset >= 0) candidates.push(firstImage + info.coverOffset);
    if (info.thumbnailOffset >= 0) candidates.push(firstImage + info.thumbnailOffset);
    // Older MOBI books may omit EXTH cover metadata and use the first image as their cover.
    if (candidates.length === 0) candidates.push(firstImage);
    for (const record of candidates) {
      if (record < firstImage || record >= offsets.length - 1) continue;
      const length = offsets[record + 1] - offsets[record];
      if (length <= 0 || length > 16 * 1024 * 1024) continue;
      try {
        const bytes = await MobiBookParser.readBytes(fd, offsets[record], length, 16 * 1024 * 1024);
        const cover = await BookCoverImageService.decode(bytes.buffer, directory);
        if (cover.length > 0) return cover;
      } catch (_error) {
        // A broken optional image must not prevent the book text from being imported.
        await fileIo.unlink(`${directory}/cover.jpg`).catch((): void => {});
      }
    }
    return '';
  }

  /** Extra-data lengths are reverse variable integers, including their own length bytes. */
  private static textRecord(bytes: Uint8Array, flags: number): Uint8Array {
    let end = bytes.length;
    for (let bit = 1; bit < 16; bit++) {
      if ((flags & (1 << bit)) === 0) continue;
      let size = 0;
      let shift = 0;
      let cursor = end;
      let terminated = false;
      while (cursor > 0 && shift < 28) {
        const value = bytes[--cursor];
        size += (value & 0x7F) * Math.pow(2, shift);
        shift += 7;
        if ((value & 0x80) !== 0) { terminated = true; break; }
      }
      if (!terminated || size < end - cursor || size > end) throw MobiBookParser.invalid();
      end -= size;
    }
    if ((flags & 1) !== 0) {
      if (end === 0) throw MobiBookParser.invalid();
      end -= (bytes[end - 1] & 3) + 1;
      if (end < 0) throw MobiBookParser.invalid();
    }
    return bytes.subarray(0, end);
  }

  private static async textLayout(header: Uint8Array, info: MobiBookInfo,
    load: (index: number) => Promise<Uint8Array>): Promise<MobiTextLayout> {
    const layout = new MobiTextLayout(info.textLength);
    if (!info.kf8) return layout;
    const record = MobiBookParser.u32(header, 192);
    if (record === 0 || record === 0xFFFFFFFF) {
      if (MobiBookParser.u32(header, 196) > 1) throw MobiBookParser.invalid();
      return layout;
    }
    const table = await load(record);
    if (!MobiBookParser.signature(table, 0, 'FDST')) throw MobiBookParser.invalid();
    const start = MobiBookParser.u32(table, 4);
    const count = MobiBookParser.u32(table, 8);
    if (start < 12 || count < 1 || count > (table.length - start) / 8) throw MobiBookParser.invalid();
    let previous = 0;
    for (let index = 0; index < count; index++) {
      const from = MobiBookParser.u32(table, start + index * 8);
      const end = MobiBookParser.u32(table, start + index * 8 + 4);
      if (from !== previous || end < from || (index === 0 && end === 0)) throw MobiBookParser.invalid();
      if (end > MobiBookParser.MAX_TEXT_BYTES) throw new Error('import_mobi_size');
      if (index === 0) layout.bodyLength = end;
      previous = end;
    }
    layout.totalLength = previous;
    return layout;
  }

  private static bookInfo(header: Uint8Array, offsets: number[]): MobiBookInfo {
    if (MobiBookParser.u16(header, 12) !== 0) throw new Error('import_mobi_encrypted');
    if (!MobiBookParser.signature(header, 16, 'MOBI')) throw MobiBookParser.invalid();
    const headerLength = MobiBookParser.u32(header, 20);
    if (headerLength < 76 || headerLength + 16 > header.length) throw MobiBookParser.invalid();
    const version = MobiBookParser.u32(header, 36);
    if (version > 8) throw new Error('import_mobi_kf8');
    if (version === 8 && headerLength < 240) throw MobiBookParser.invalid();
    const compression = MobiBookParser.u16(header, 0);
    if (compression !== 1 && compression !== 2 && compression !== 17480) throw new Error('import_mobi_compression');
    const codepage = MobiBookParser.u32(header, 28);
    if (codepage !== 65001 && codepage !== 1252) throw new Error('import_mobi_encoding');
    const encoding = codepage === 65001 ? 'utf-8' : 'windows-1252';
    const info = MobiBookParser.metadata(header, headerLength, encoding);
    info.kf8 = version === 8;
    const records = MobiBookParser.u16(header, 8);
    info.textRecords = records;
    info.recordOffsets = offsets;
    info.firstImageRecord = headerLength >= 96 ? MobiBookParser.u32(header, 108) : -1;
    const recordSize = MobiBookParser.u16(header, 10);
    if (info.textLength > MobiBookParser.MAX_TEXT_BYTES) throw new Error('import_mobi_size');
    if (records === 0 || records >= offsets.length - 1 || recordSize === 0 || info.textLength === 0 ||
      info.textLength > records * recordSize) throw MobiBookParser.invalid();
    return info;
  }

  /** Match legacy SVG images to the shared resources through Kindle source IDs. */
  static async readHybridImageReferences(fd: number, info: MobiBookInfo): Promise<Map<string, number>> {
    const references = new Map<string, number>();
    const record = info.hybridHeaderRecord;
    if (info.kf8 || record <= info.textRecords || record + 1 >= info.recordOffsets.length) return references;
    const offsets = info.recordOffsets.slice(record);
    const header = await MobiBookParser.readBytes(fd, offsets[0], offsets[1] - offsets[0]);
    const hybrid = MobiBookParser.bookInfo(header, offsets);
    if (!hybrid.kf8) return references;
    let pending = '';
    await MobiBookParser.readText(fd, header, hybrid, async (text: string): Promise<void> => {
      pending += text;
      const end = pending.lastIndexOf('>') + 1;
      const complete = pending.substring(0, end);
      pending = pending.substring(end);
      const pattern = /<(?:img|image)\b[^>]*>/gi;
      let tag = pattern.exec(complete);
      while (tag !== null) {
        const source = /\samzn-src-id\s*=\s*["']([^"']+)["']/i.exec(tag[0]);
        const embedded = /\s(?:src|(?:xlink:)?href)\s*=\s*["']kindle:embed:([0-9a-v]+)(?:\?[^"']*)?["']/i.exec(tag[0]);
        if (source !== null && embedded !== null) references.set(source[1], parseInt(embedded[1], 32));
        tag = pattern.exec(complete);
      }
    }, true);
    return references;
  }

  static async read(uri: string,
    consume?: (text: string, info: MobiBookInfo, percent: number) => Promise<void>,
    coverDirectory: string = ''): Promise<MobiBookInfo> {
    const file = await fileIo.open(uri, fileIo.OpenMode.READ_ONLY);
    try {
      const size = (await fileIo.stat(file.fd)).size;
      if (size > MobiBookParser.MAX_FILE_BYTES) throw new Error('import_mobi_size');
      if (size < 94) throw MobiBookParser.invalid();
      const pdb = await MobiBookParser.readBytes(file.fd, 0, 78);
      if (!MobiBookParser.signature(pdb, 60, 'BOOKMOBI') || MobiBookParser.u32(pdb, 72) !== 0) {
        throw MobiBookParser.invalid();
      }
      const count = MobiBookParser.u16(pdb, 76);
      if (count < 2 || 78 + count * 8 > size) throw MobiBookParser.invalid();
      const table = await MobiBookParser.readBytes(file.fd, 78, count * 8);
      const offsets: number[] = [];
      for (let index = 0; index < count; index++) {
        const offset = MobiBookParser.u32(table, index * 8);
        if (offset < 78 + count * 8 || offset >= size || (index > 0 && offset <= offsets[index - 1])) {
          throw MobiBookParser.invalid();
        }
        offsets.push(offset);
      }
      offsets.push(size);
      const header = await MobiBookParser.readBytes(file.fd, offsets[0], offsets[1] - offsets[0]);
      const info = MobiBookParser.bookInfo(header, offsets);
      if (MobiBookParser.u32(header, 20) >= 96 && coverDirectory.length > 0) {
        info.cover = await MobiBookParser.extractCover(file.fd, info.firstImageRecord,
          offsets, info.textRecords, info, coverDirectory);
      }
      if (consume !== undefined) await MobiBookParser.readText(file.fd, header, info, consume);
      return info;
    } finally {
      await fileIo.close(file);
    }
  }

  private static async readText(fd: number, header: Uint8Array, info: MobiBookInfo,
    consume: (text: string, info: MobiBookInfo, percent: number) => Promise<void>,
    rawFlows: boolean = false): Promise<void> {
    const offsets = info.recordOffsets;
    const records = info.textRecords;
    const recordSize = MobiBookParser.u16(header, 10);
    const compression = MobiBookParser.u16(header, 0);
    const headerLength = MobiBookParser.u32(header, 20);
    const version = MobiBookParser.u32(header, 36);
    let huff: MobiHuffDecoder | null = null;
    try {
      const load = async (index: number): Promise<Uint8Array> => {
        if (!Number.isInteger(index) || index <= records || index + 1 >= offsets.length) throw MobiBookParser.invalid();
        return MobiBookParser.readBytes(fd, offsets[index], offsets[index + 1] - offsets[index]);
      };
      const layout = await MobiBookParser.textLayout(header, info, load);
      if (layout.totalLength > records * recordSize) throw MobiBookParser.invalid();
      huff = compression === 17480 ? await MobiHuffDecoder.create(MobiBookParser.u32(header, 112),
        MobiBookParser.u32(header, 116), recordSize, load) : null;
      const flags = version >= 5 && headerLength >= 228 ? MobiBookParser.u16(header, 242) : 0;
      const decoder = util.TextDecoder.create(info.encoding);
      const rebuild = info.kf8 && !rawFlows;
      const kf8Text = rebuild ? new Uint8Array(layout.bodyLength) : new Uint8Array(0);
      let decoded = 0;
      for (let batchStart = 1; batchStart <= records; batchStart += 16) {
        const packed: Uint8Array[] = [];
        const batchEnd = Math.min(records + 1, batchStart + 16);
        for (let index = batchStart; index < batchEnd; index++) {
          const raw = await MobiBookParser.readBytes(fd, offsets[index], offsets[index + 1] - offsets[index]);
          packed.push(MobiBookParser.textRecord(raw, flags));
        }
        const batch: Uint8Array[] = huff !== null ? await huff.unpackBatch(packed) :
          compression === 2 ? await decodeMobiBatch(packed, recordSize, undefined) : packed;
        for (let item = 0; item < batch.length; item++) {
          const index = batchStart + item;
          const bytes = batch[item];
          if (bytes.length > recordSize) throw MobiBookParser.invalid();
          // KF8 records contain the main HTML flow followed by CSS/SVG flows.
          // Validate the full FDST extent, retaining only the body for text reconstruction.
          const remaining = layout.totalLength - decoded;
          // Some Kindle books end with a separate zero-padding text record.
          if (remaining === 0) {
            if (bytes.some((byte: number): boolean => byte !== 0)) throw MobiBookParser.invalid();
          } else if (index < records && bytes.length > remaining) {
            throw MobiBookParser.invalid();
          }
          const actual = bytes.subarray(0, Math.min(bytes.length, remaining));
          if (rebuild && decoded < kf8Text.length) {
            kf8Text.set(actual.subarray(0, Math.min(actual.length, kf8Text.length - decoded)), decoded);
          }
          decoded += actual.length;
          if (!rebuild) await consume(decoder.decodeToString(actual, { stream: index < records }), info,
            Math.floor(index * 100 / records));
        }
      }
      if (decoded !== layout.totalLength) throw MobiBookParser.invalid();
      if (rebuild) {
        const sections = await Kf8BookText.sections(header, kf8Text, info.encoding, load);
        for (let index = 0; index < sections.length; index++) {
          await consume(sections[index] + '\n<mbp:pagebreak/>\n', info, Math.floor((index + 1) * 100 / sections.length));
        }
      }
    } finally {
      if (huff !== null) huff.release();
    }
  }
}

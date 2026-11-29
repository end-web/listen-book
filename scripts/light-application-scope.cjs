// Keep search selection and reader actions in the existing application services.
module.exports = function applicationScope(name, text) {
  if (name === 'core/book/ReaderImageDimensions.ts') {
    text = text.replace(/\/\*\*\n \* 正文图片[\s\S]*?\*\//,
      '/** Share image-header dimensions between cache writes and reader layout. */')
      .replace(/  \/\*\* 图片标记[^\n]+\*\//,
        '  /** Preserve explicit marker dimensions and fill remaining dimensions from the registry. */')
      .replace(/  \/\*\* 从图片文件头[^\n]+\*\//,
        '  /** Read supported image headers; rotated photos use the platform image decoder. */')
      .replace(/^      \/\/[^\n]+\n(?=      if \(marker === 0x01)/m,
        '      // Standalone JPEG markers advance by two bytes.\n')
      .replace(/^        \/\/ 照片方向[^\n]+\n/m,
        '        // Rotated photos obtain their displayed dimensions from the platform image decoder.\n');
  }
  if (name === 'core/book/ReaderActionMarker.ts') {
    text = text.replace(/  \/\*\*\n   \* 书内链接[\s\S]*?\*\//,
      '  /** Preserve the original link label when stripping or limiting book-link markers. */')
      .replace(/  \/\*\* 书内链接标记[^\n]+\*\//,
        '  /** Extract text from book-link markers selected by their encoded scheme prefix. */');
  }
  if (name === 'core/http/HttpClient.ts') {
    text = text.replace(/  \/\*\*\n   \* false：[\s\S]*?\*\//,
      '  /** Return each redirect to the caller on API 22+; earlier systems follow redirects automatically. */');
  }
  if (name === 'core/nativesource/NativeSourceRunner.ts') {
    text = text.replace(/  \/\*\* 作者主页[^\n]+\*\//,
      '  /** Optional author webpage supplied by the detail stage for host presentation. */');
  }
  if (name === 'core/nativesource/NativeSourceService.ts') {
    text = text.replace(/  \/\*\* 原生书源在详情阶段[^\n]+\*\//,
      '  /** Read the native detail-stage author webpage, using an empty string for absent metadata. */');
  }
  if (name === 'core/book/SearchCoordinator.ts') {
    text = text.replace("import { SourceFormProfile } from './SourceFormProfile';\n", '')
      .replace(/^ +if \(book\.name && book\.bookUrl\) SourceFormProfile\.note\([^\n]+\);\n/gm, '');
  }
  if (name === 'core/book/WebBookService.ts') {
    text = text.replace("import { MixedVideoChapter } from './MixedVideoChapter';\n", '')
      .replace(/^ +\/\/[^\n]+\n +if \(!debugContext && MixedVideoChapter\.isMixedVideo\(book, chapter\)\) return MixedVideoChapter\.cardText\(chapter\);\n/m, '');
  }
  return text;
};

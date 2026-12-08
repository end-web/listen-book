// Share opening tags, attribute text and paired ranges across selectors in one evaluation.
module.exports = function selectorDocumentIndex(name, text) {
  if (name !== 'core/rule/AnalyzeRule.ts' || text.includes('class SelectorOpeningTag')) return text;
  text = text.replace('class ElementSpanIndex {', `class SelectorOpeningTag {
  constructor(readonly start: number, readonly opening: string, readonly tag: string,
    readonly attrs: string, readonly generic: boolean) {}
}

class ElementSpanIndex {
  private openings: SelectorOpeningTag[] | null = null;
  private byTag: Map<string, SelectorOpeningTag[]> = new Map();

  matching(tag: string): SelectorOpeningTag[] {
    if (this.openings === null) {
      this.openings = [];
      if (AnalyzeRule.elementDocumentScanner) {
        const values = AnalyzeRule.elementDocumentScanner(this.html);
        for (let at = 0; at < values.length; at += 5) {
          const start = values[at], end = values[at + 1], nameEnd = values[at + 2];
          const name = this.html.substring(start + 1, nameEnd);
          const entry = new SelectorOpeningTag(start, this.html.substring(start, end), name,
            this.html.substring(nameEnd, end - 1), values[at + 4] === 1);
          const key = name.toLowerCase();
          let entries = this.byTag.get(key);
          if (entries === undefined) { entries = []; this.byTag.set(key, entries); }
          entries.push(entry);
          if (entry.generic) this.openings.push(entry);
          let ends = this.ends.get(key);
          if (ends === undefined) { ends = new Map(); this.ends.set(key, ends); }
          ends.set(start, values[at + 3]);
        }
      } else {
        const regex = /<([a-zA-Z][a-zA-Z0-9_-]*)(\\s[^>]*)?>/gi;
        let match: RegExpExecArray | null;
        while ((match = regex.exec(this.html)) !== null) {
          const entry = new SelectorOpeningTag(match.index, match[0], match[1], match[2] || '', true);
          this.openings.push(entry);
          const key = entry.tag.toLowerCase();
          let entries = this.byTag.get(key);
          if (entries === undefined) { entries = []; this.byTag.set(key, entries); }
          entries.push(entry);
        }
      }
    }
    return tag ? this.byTag.get(tag.toLowerCase()) || [] : this.openings;
  }
`);
  text = text.replace('export class AnalyzeRule {',
    'export class AnalyzeRule {\n  static elementDocumentScanner: ((html: string) => number[]) | undefined;');
  text = text.replace('    if (this.sharedElementSpans === null) return new ElementSpanIndex(html);',
    '    if (this.sharedElementSpans === null) this.sharedElementSpans = new Map<string, ElementSpanIndex>();');
  const start = text.indexOf('    const tagPattern = parsed.tag ?');
  const end = text.indexOf('      let filtered = parsed.excludeIndices', start);
  if (start < 0 || end < 0) throw new Error('Selector document index anchors missing');
  text = text.slice(0, start) + `    try {
      const res: string[] = [];
      const spans = this.elementSpans(html);
      for (const entry of spans.matching(parsed.tag)) {
        if (!this.matchSelectorAttrs(entry.attrs, parsed.id, parsed.classes, parsed.attrs)) continue;
        if (this.matchExcludedAttrs(entry.attrs, parsed.notAttrs)) continue;
        if (!this.matchNthPseudo(html, entry.start, entry.tag, parsed.nthChild, parsed.nthOfType)) continue;
        res.push(spans.slice(entry.start, entry.opening, entry.tag));
        if (res.length > AnalyzeRule.MAX_LIST_RESULTS) break;
      }
` + text.slice(end);
  return text;
};

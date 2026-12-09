export class ReadingPaperPalette {
  paper: string;
  ink: string;
  secondary: string;
  rule: string;
  accent: string;

  constructor(paper: string, ink: string, secondary: string, rule: string, accent: string) {
    this.paper = paper;
    this.ink = ink;
    this.secondary = secondary;
    this.rule = rule;
    this.accent = accent;
  }
}

export class ReadingPaper {
  static readonly light: ReadingPaperPalette = new ReadingPaperPalette(
    '#FAF7EF', '#35372F', '#747466', '#DEDBCF', '#9C7750');
  static readonly dark: ReadingPaperPalette = new ReadingPaperPalette(
    '#282723', '#EDE9DE', '#B6B1A2', '#4C493E', '#C5A87E');
  static readonly fontFamily: string = 'serif';

  static palette(dark: boolean): ReadingPaperPalette { return dark ? ReadingPaper.dark : ReadingPaper.light; }

  static date(timestamp: number): string {
    const date = new Date(timestamp);
    return `${date.getFullYear()}.${String(date.getMonth() + 1).padStart(2, '0')}.` +
      String(date.getDate()).padStart(2, '0');
  }
}

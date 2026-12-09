import { HeatPoint, StatsBundle } from './StatsService';
import { BookPresentation } from '../model/BookPresentation';

export class ReadingJourneySummary {
  activeDays: number = 0;
  firstDay: string = '';
  latestDay: string = '';
  todaySeconds: number = 0;
  weekSeconds: number = 0;
  weekDays: number = 0;
  weekBookTitle: string = '';
}

export class ReadingJourneyService {
  static day(date: Date): string {
    return `${date.getFullYear()}-${String(date.getMonth() + 1).padStart(2, '0')}-` +
      String(date.getDate()).padStart(2, '0');
  }

  static hiddenBooks(): Set<string> {
    const ids = new Set<string>();
    for (const edit of BookPresentation.edits) {
      if (edit.hidden) ids.add(edit.bookId);
    }
    return ids;
  }

  static summarize(stats: StatsBundle): ReadingJourneySummary {
    const result = new ReadingJourneySummary();
    const today = ReadingJourneyService.day(new Date());
    const weekStart = new Date();
    weekStart.setDate(weekStart.getDate() - 6);
    const start = ReadingJourneyService.day(weekStart);
    const days = new Set<string>();
    let mostSeconds: number = 0;
    result.todaySeconds = stats.summary.todaySeconds;
    result.weekSeconds = stats.summary.weekSeconds;
    result.weekDays = stats.heatDays.filter((day: HeatPoint): boolean => day.day >= start && day.seconds > 0).length;
    for (const record of stats.records) {
      let seconds: number = 0;
      for (const day of record.days) {
        if (day.listenSeconds <= 0 || day.day > today) continue;
        days.add(day.day);
        if (result.firstDay.length === 0 || day.day < result.firstDay) result.firstDay = day.day;
        if (day.day > result.latestDay) result.latestDay = day.day;
        if (day.day >= start) seconds += day.listenSeconds;
      }
      if (seconds > mostSeconds) {
        mostSeconds = seconds;
        result.weekBookTitle = BookPresentation.get(record.bookId)?.title || record.title;
      }
    }
    result.activeDays = days.size;
    return result;
  }

  static greeting(summary: ReadingJourneySummary): Resource {
    const yesterday = new Date();
    yesterday.setDate(yesterday.getDate() - 1);
    if (summary.todaySeconds > 0) {
      if (summary.todaySeconds < 60) return $r('app.string.journey_today_moment');
      if (summary.todaySeconds < 600) return $r('app.string.journey_today_short', Math.floor(summary.todaySeconds / 60));
      return $r('app.string.journey_today_time', Math.floor(summary.todaySeconds / 60));
    }
    if (summary.latestDay && summary.latestDay < ReadingJourneyService.day(yesterday)) {
      return $r('app.string.journey_welcome_back');
    }
    return summary.activeDays > 0 ? $r('app.string.journey_ready') : $r('app.string.journey_first_page');
  }

  static medalStory(hours: number): Resource {
    switch (hours) {
      case 1: return $r('app.string.journey_medal_story_1');
      case 10: return $r('app.string.journey_medal_story_10');
      case 50: return $r('app.string.journey_medal_story_50');
      case 100: return $r('app.string.journey_medal_story_100');
      case 300: return $r('app.string.journey_medal_story_300');
      case 500: return $r('app.string.journey_medal_story_500');
      case 1000: return $r('app.string.journey_medal_story_1000');
      case 2000: return $r('app.string.journey_medal_story_2000');
      default: return $r('app.string.journey_medal_story_5000');
    }
  }
}

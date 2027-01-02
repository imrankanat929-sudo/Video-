import type { DateRange } from '@/domain/analytics';
import { addDays, dateParts, endOfMonth, startOfMonth, weekdayIndex } from '@/domain/dates';
import type { IsoDate, Transaction } from '@/domain/types';

import type { Dictionary } from './ru';

const at = (list: readonly string[], index: number) => list[index] ?? '';

/** «5 марта» или «5 марта 2025», если год не текущий. */
export function formatDay(s: Dictionary, date: IsoDate, today: IsoDate): string {
  const { year, month, day } = dateParts(date);
  const base = `${day} ${at(s.monthsGenitive, month - 1)}`;
  return year === dateParts(today).year ? base : `${base} ${year}`;
}

/** «Сегодня», «Вчера» или обычная дата. */
export function formatRelativeDay(s: Dictionary, date: IsoDate, today: IsoDate): string {
  if (date === today) return s.common.today;
  if (date === addDays(today, -1)) return s.common.yesterday;
  return formatDay(s, date, today);
}

export function formatDayWithWeekday(s: Dictionary, date: IsoDate, today: IsoDate): string {
  return `${formatRelativeDay(s, date, today)}, ${at(s.weekdays, weekdayIndex(date))}`;
}

/** «Март 2026». */
export function formatMonth(s: Dictionary, date: IsoDate): string {
  const { year, month } = dateParts(date);
  return `${at(s.months, month - 1)} ${year}`;
}

/** «март» — для подписей внутри фраз. */
export function monthName(s: Dictionary, date: IsoDate): string {
  const name = at(s.months, dateParts(date).month - 1);
  return s.capitalizeMonths ? name : name.toLowerCase();
}

export function monthShort(s: Dictionary, date: IsoDate): string {
  return at(s.monthsShort, dateParts(date).month - 1);
}

/** «2025 год», «март 2026», «1–12 марта», «28 февраля – 6 марта». */
export function formatRange(s: Dictionary, range: DateRange, today: IsoDate): string {
  const from = dateParts(range.from);
  const to = dateParts(range.to);
  if (range.from === `${from.year}-01-01` && range.to === `${from.year}-12-31`) return s.yearLabel(from.year);
  if (range.from === startOfMonth(range.from) && range.to === endOfMonth(range.from)) {
    return `${monthName(s, range.from)} ${from.year}`;
  }
  if (range.from === range.to) return formatDay(s, range.from, today);
  if (from.year === to.year && from.month === to.month) {
    return `${from.day}–${formatDay(s, range.to, today)}`;
  }
  if (from.year === to.year) {
    return `${from.day} ${at(s.monthsGenitive, from.month - 1)} – ${formatDay(s, range.to, today)}`;
  }
  return `${formatDay(s, range.from, today)} – ${formatDay(s, range.to, today)}`;
}

export function formatPercent(ratio: number): string {
  const percent = Math.abs(ratio) * 100;
  return percent > 0 && percent < 1 ? '<1%' : `${Math.round(percent)}%`;
}

export function transactionTitle(s: Dictionary, t: Transaction): string {
  return t.title || s.categories[t.categoryId];
}

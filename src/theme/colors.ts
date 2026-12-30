import type { CategoryId, ExpenseCategoryId } from '@/domain/types';

export interface Colors {
  background: string;
  card: string;
  border: string;
  /** Подложка полей ввода, дорожек и переключателей. */
  subtle: string;
  /** Выбранный сегмент, приподнятый над `subtle`. */
  raised: string;
  text: string;
  textSecondary: string;
  /** Главные кнопки. */
  primary: string;
  onPrimary: string;
  accent: string;
  accentSoft: string;
  /** Зелёный текст: контраст не ниже 4.5:1. */
  accentText: string;
  hero: string;
  heroOrnament: string;
  onHero: string;
  onHeroSecondary: string;
  danger: string;
  dangerSoft: string;
  warning: string;
  warningSoft: string;
  onWarningSoft: string;
  overlay: string;
  chartIncome: string;
  chartExpense: string;
  chartGrid: string;
  category: Record<ExpenseCategoryId, string>;
}

/*
 * Порядок категориальных цветов проверен на различимость соседних секторов при нарушениях
 * цветовосприятия, отдельно для светлого и тёмного фона. При замене цветов проверку нужно повторить.
 */
export const lightColors: Colors = {
  background: '#F5F8F6',
  card: '#FFFFFF',
  border: '#E2EAE5',
  subtle: '#EBF1ED',
  raised: '#FFFFFF',
  text: '#17211C',
  textSecondary: '#586860',
  primary: '#0B3D2E',
  onPrimary: '#FFFFFF',
  accent: '#0E9F6E',
  accentSoft: '#DCF4E9',
  accentText: '#08704C',
  hero: '#0B3D2E',
  heroOrnament: '#1C6A50',
  onHero: '#FFFFFF',
  onHeroSecondary: '#A9D3C1',
  danger: '#BF3132',
  dangerSoft: '#FBE8E7',
  warning: '#E59A08',
  warningSoft: '#FDF1D8',
  onWarningSoft: '#6E4700',
  overlay: 'rgba(8, 24, 17, 0.45)',
  chartIncome: '#0B7A55',
  chartExpense: '#F47230',
  chartGrid: '#E2EAE5',
  category: {
    groceries: '#257DE0',
    transport: '#F47230',
    entertainment: '#00B894',
    shopping: '#F2A600',
    education: '#EE7FAC',
    health: '#008A17',
    home: '#6A4CE2',
    other_expense: '#7C8983',
  },
};

export const darkColors: Colors = {
  background: '#0A1410',
  card: '#12211B',
  border: '#22362D',
  subtle: '#1B2D25',
  raised: '#2E483D',
  text: '#EAF2EE',
  textSecondary: '#9BAEA5',
  primary: '#2BC48A',
  onPrimary: '#04170F',
  accent: '#2BC48A',
  accentSoft: '#16392C',
  accentText: '#55D6A3',
  hero: '#0E4434',
  heroOrnament: '#1D6B52',
  onHero: '#FFFFFF',
  onHeroSecondary: '#A9D3C1',
  danger: '#F07C7C',
  dangerSoft: '#3A1F20',
  warning: '#F0AE33',
  warningSoft: '#3A2D12',
  onWarningSoft: '#F7D38D',
  overlay: 'rgba(0, 0, 0, 0.6)',
  chartIncome: '#12A876',
  chartExpense: '#E76624',
  chartGrid: '#22362D',
  category: {
    groceries: '#338CED',
    transport: '#E76624',
    entertainment: '#00A888',
    shopping: '#D28E05',
    education: '#E24D8B',
    health: '#0AAC23',
    home: '#9887EF',
    other_expense: '#87968F',
  },
};

/** Доходные категории не сравниваются на диаграммах, поэтому у них один общий цвет. */
export function categoryColor(colors: Colors, id: CategoryId): string {
  return id in colors.category ? colors.category[id as ExpenseCategoryId] : colors.accent;
}

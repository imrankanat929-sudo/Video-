import { addDays, addMonths, dateParts, startOfMonth } from '@/domain/dates';
import { MINOR_PER_TENGE } from '@/domain/money';
import type { Budget, CategoryId, IsoDate, Transaction, TransactionType } from '@/domain/types';

type Template = [day: number, type: TransactionType, category: CategoryId, title: string, tenge: number];

/** Один условный месяц. Суммы слегка меняются от месяца к месяцу, но всегда одинаково. */
const MONTH: Template[] = [
  [1, 'expense', 'home', 'Аренда квартиры', 160_000],
  [2, 'expense', 'groceries', 'Продукты на неделю', 18_400],
  [3, 'expense', 'transport', 'Пополнение проездного', 5_000],
  [4, 'expense', 'entertainment', 'Кино', 4_800],
  [5, 'income', 'salary', 'Зарплата', 420_000],
  [6, 'expense', 'groceries', 'Рынок', 12_700],
  [7, 'expense', 'health', 'Аптека', 7_350],
  [8, 'expense', 'education', 'Курс английского', 28_000],
  [9, 'expense', 'transport', 'Такси', 2_300],
  [10, 'expense', 'groceries', 'Продукты на неделю', 16_900],
  [12, 'expense', 'shopping', 'Одежда', 34_500],
  [13, 'expense', 'entertainment', 'Кафе с друзьями', 9_600],
  [14, 'expense', 'home', 'Коммунальные услуги', 21_800],
  [15, 'income', 'side_job', 'Подработка', 65_000],
  [16, 'expense', 'transport', 'Такси', 1_900],
  [17, 'expense', 'groceries', 'Продукты на неделю', 19_200],
  [19, 'expense', 'home', 'Интернет и связь', 9_500],
  [20, 'expense', 'shopping', 'Подарок маме', 15_000],
  [22, 'expense', 'entertainment', 'Подписка на музыку', 1_990],
  [23, 'expense', 'groceries', 'Рынок', 11_300],
  [25, 'expense', 'health', 'Стоматолог', 25_000],
  [26, 'expense', 'transport', 'Такси', 2_700],
  [27, 'expense', 'other_expense', 'Химчистка', 6_200],
  [28, 'expense', 'groceries', 'Продукты на неделю', 14_800],
];

const MONTHS = 8;
const VARIATION = [1, 0.92, 1.08, 0.97, 1.15, 0.88, 1.04, 0.95];

export function createDemoData(today: IsoDate): { transactions: Transaction[]; budgets: Budget[] } {
  const transactions: Transaction[] = [];
  for (let m = 0; m < MONTHS; m++) {
    const monthStart = addMonths(startOfMonth(today), -m);
    MONTH.forEach(([day, type, categoryId, title, tenge], i) => {
      const date = addDays(monthStart, day - 1);
      if (date > today) return;
      const factor = type === 'income' ? 1 : (VARIATION[(m * 3 + i) % VARIATION.length] ?? 1);
      const stamp = `${date}T09:${String(i).padStart(2, '0')}:00.000Z`;
      transactions.push({
        id: `demo-${dateParts(date).year}-${dateParts(date).month}-${i}`,
        type,
        categoryId,
        title,
        amount: Math.round((tenge * factor) / 10) * 10 * MINOR_PER_TENGE,
        date,
        note: '',
        createdAt: stamp,
        updatedAt: stamp,
      });
    });
  }
  const updatedAt = `${today}T00:00:00.000Z`;
  const budget = (id: Budget['id'], tenge: number): Budget => ({
    id,
    limit: tenge * MINOR_PER_TENGE,
    updatedAt,
  });
  return {
    transactions,
    budgets: [
      budget('total', 450_000),
      budget('groceries', 110_000),
      budget('transport', 20_000),
      budget('entertainment', 15_000),
      budget('shopping', 60_000),
    ],
  };
}

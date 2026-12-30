import { useState } from 'react';
import { Pressable, StyleSheet, View } from 'react-native';

import { addMonths, dateParts, monthGrid, startOfMonth } from '@/domain/dates';
import { useToday } from '@/hooks/use-today';
import { useStrings } from '@/i18n';
import { formatDayWithWeekday, formatMonth } from '@/i18n/format';
import { radius, useColors } from '@/theme';

import { AppText } from './app-text';
import { IconButton } from './buttons';
import { ChevronLeft, ChevronRight } from './icons';

interface CalendarPickerProps {
  value: string;
  max: string;
  onSelect: (date: string) => void;
}

/** Собственный календарь: одинаков на iOS, Android и в браузере и понимает локализацию приложения. */
export function CalendarPicker({ value, max, onSelect }: CalendarPickerProps) {
  const colors = useColors();
  const s = useStrings();
  const today = useToday();
  const [month, setMonth] = useState(() => startOfMonth(value));
  return (
    <View>
      <View style={styles.header}>
        <IconButton icon={ChevronLeft} label={s.calendar.previousMonth} onPress={() => setMonth(addMonths(month, -1))} />
        <AppText variant="heading">{formatMonth(s, month)}</AppText>
        <IconButton
          icon={ChevronRight}
          label={s.calendar.nextMonth}
          disabled={addMonths(month, 1) > max}
          onPress={() => setMonth(addMonths(month, 1))}
        />
      </View>
      <View style={styles.week}>
        {s.weekdaysShort.map((day) => (
          <AppText key={day} variant="tiny" secondary center style={styles.cell}>
            {day}
          </AppText>
        ))}
      </View>
      {monthGrid(month).map((week, i) => (
        <View key={i} style={styles.week}>
          {week.map((date, j) => {
            if (!date) return <View key={j} style={styles.cell} />;
            const selected = date === value;
            const disabled = date > max;
            return (
              <Pressable
                key={date}
                accessibilityRole="button"
                accessibilityLabel={formatDayWithWeekday(s, date, today)}
                accessibilityState={{ selected, disabled }}
                disabled={disabled}
                onPress={() => onSelect(date)}
                style={styles.cell}
              >
                <View
                  style={[
                    styles.day,
                    date === today && { borderWidth: 1.5, borderColor: colors.accent },
                    selected && { backgroundColor: colors.primary },
                    disabled && { opacity: 0.3 },
                  ]}
                >
                  <AppText variant={selected ? 'strong' : 'body'} color={selected ? colors.onPrimary : colors.text}>
                    {dateParts(date).day}
                  </AppText>
                </View>
              </Pressable>
            );
          })}
        </View>
      ))}
    </View>
  );
}

const styles = StyleSheet.create({
  header: { flexDirection: 'row', alignItems: 'center', justifyContent: 'space-between', marginBottom: 8 },
  week: { flexDirection: 'row' },
  cell: { flex: 1, minHeight: 24, alignItems: 'center', justifyContent: 'center' },
  day: { width: 40, height: 42, borderRadius: radius.sm, alignItems: 'center', justifyContent: 'center' },
});

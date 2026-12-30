import { StyleSheet, View } from 'react-native';

import type { CategoryId } from '@/domain/types';
import { categoryColor, useColors } from '@/theme';

import {
  Briefcase, Bus, Clapperboard, Gift, GraduationCap, HeartPulse, Laptop, Send, Shapes, ShoppingBag,
  ShoppingBasket, Sofa, Undo, Wallet, type IconType,
} from './icons';

const ICONS: Record<CategoryId, IconType> = {
  groceries: ShoppingBasket,
  transport: Bus,
  entertainment: Clapperboard,
  shopping: ShoppingBag,
  education: GraduationCap,
  health: HeartPulse,
  home: Sofa,
  other_expense: Shapes,
  salary: Briefcase,
  side_job: Laptop,
  transfer: Send,
  gift: Gift,
  refund: Undo,
  other_income: Wallet,
};

export function CategoryIcon({ id, size = 42 }: { id: CategoryId; size?: number }) {
  const colors = useColors();
  const color = categoryColor(colors, id);
  const Icon = ICONS[id];
  return (
    // `22` — прозрачность 13%: подложка того же оттенка, что и сама иконка.
    <View style={[styles.box, { width: size, height: size, borderRadius: size / 3, backgroundColor: `${color}22` }]}>
      <Icon size={size * 0.48} color={color} />
    </View>
  );
}

const styles = StyleSheet.create({ box: { alignItems: 'center', justifyContent: 'center' } });

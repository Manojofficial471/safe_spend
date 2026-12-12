import type { IconName } from '@/phone/icons';

/** What a price might be buying, so the hours calculator talks about real things. */
export function itemFor(price: number): { name: string; cat: string; icon: IconName } {
  if (price < 150) return { name: 'Tea and a samosa', cat: 'food', icon: 'local_cafe' };
  if (price < 450) return { name: 'Movie ticket', cat: 'fun', icon: 'movie' };
  if (price < 1500) return { name: 'Dinner out', cat: 'food', icon: 'restaurant' };
  if (price < 4500) return { name: 'Sneakers', cat: 'shopping', icon: 'shopping_bag' };
  if (price < 12000) return { name: 'Headphones', cat: 'shopping', icon: 'shopping_bag' };
  if (price < 32000) return { name: 'New phone', cat: 'shopping', icon: 'smartphone' };
  return { name: 'Laptop', cat: 'shopping', icon: 'shopping_bag' };
}

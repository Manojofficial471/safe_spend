const inr = new Intl.NumberFormat('en-IN', { maximumFractionDigits: 0 });

/** ₹1,23,456, same format as the app. */
export const money = (v: number) => `₹${inr.format(Math.round(v))}`;

export const HOURS_PER_MONTH = 176;

export const workHours = (amount: number, income: number) =>
  income <= 0 ? 0 : amount / (income / HOURS_PER_MONTH);

/** "9.8 hrs of work", mirrors hoursLabel() in lib/core/format.dart. */
export function hoursLabel(h: number) {
  if (h <= 0) return '';
  if (h < 1) return `${Math.round(h * 60)} min of work`;
  if (h < 10) return `${h.toFixed(1)} hrs of work`;
  return `${Math.round(h)} hrs of work`;
}

export const clamp = (v: number, a = 0, b = 1) => Math.min(b, Math.max(a, v));
export const lerp = (a: number, b: number, t: number) => a + (b - a) * t;
export const smooth = (a: number, b: number, v: number) => {
  const t = clamp((v - a) / (b - a));
  return t * t * (3 - 2 * t);
};

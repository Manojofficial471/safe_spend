'use client';

import { create } from 'zustand';
import type { IconName } from '@/phone/icons';
import { money } from './money';

/** The screens of the app that the 3D phone can show. */
export type Screen =
  | 'home' | 'stats' | 'jars' | 'more'
  | 'spend' | 'scan' | 'cards' | 'bills' | 'split' | 'wait';

export interface Activity {
  id: number;
  icon: IconName;
  title: string;
  sub: string;
  amount: number;
  income?: boolean;
}

export interface Goal {
  name: string;
  icon: IconName;
  saved: number;
  target: number;
  seed: number;
}

/** The full-screen "coins leave the jar" moment after a spend. */
export interface Burst {
  id: number;
  at: number;
  title: string;
  amount: number;
  before: number;
  after: number;
  capacity: number;
  caption: string;
  income: boolean;
  label: string;
}

export const BURST_MS = 2300;

// A believable month: ₹45,000 in, ₹32,000 budget, the 12th of a 30-day month.
export const MONTH = { income: 45000, budget: 32000, spentBefore: 6160, day: 12, days: 30 };
export const DAYS_LEFT = MONTH.days - MONTH.day + 1;

export const QUICK: { note: string; amount: number; icon: IconName }[] = [
  { note: 'Tea', amount: 20, icon: 'local_cafe' },
  { note: 'Auto', amount: 60, icon: 'local_taxi' },
  { note: 'Lunch', amount: 150, icon: 'restaurant' },
];

const START_SPENT = 520;

const startActivity: Activity[] = [
  { id: 1, icon: 'shopping_cart', title: 'Vegetables', sub: 'Today, 6:12 pm · UPI', amount: 340 },
  { id: 2, icon: 'restaurant', title: 'Lunch', sub: 'Today, 1:04 pm · UPI', amount: 180 },
  { id: 3, icon: 'work', title: 'Salary', sub: '1 Dec · Income', amount: 45000, income: true },
];

const startGoals: Goal[] = [
  { name: 'Goa trip', icon: 'flight', saved: 24800, target: 40000, seed: 11 },
  { name: 'New phone', icon: 'smartphone', saved: 14000, target: 38000, seed: 5 },
  { name: 'Safety net', icon: 'health_and_safety', saved: 61000, target: 75000, seed: 29 },
  { name: 'Bike', icon: 'two_wheeler', saved: 16200, target: 95000, seed: 17 },
];

/** Same rollover maths as the app's AppController. */
export function limits(spentToday: number) {
  const remaining = Math.max(0, MONTH.budget - MONTH.spentBefore);
  const today = remaining / DAYS_LEFT;
  const spentMonth = MONTH.spentBefore + spentToday;
  const left = today - spentToday;
  return {
    today,
    left,
    ratio: today <= 0 ? 0 : Math.min(1, Math.max(0, left / today)),
    tomorrow: Math.max(0, MONTH.budget - spentMonth) / (DAYS_LEFT - 1),
    spentMonth,
    available: MONTH.income - spentMonth,
    pace: MONTH.budget - (spentMonth / MONTH.day) * MONTH.days,
  };
}

interface Demo {
  screen: Screen;
  from: Screen;
  changedAt: number;
  spentToday: number;
  activity: Activity[];
  goals: Goal[];
  price: number;
  income: number;
  burst: Burst | null;
  /** Goes up each time the phone should do a full turn. */
  flips: number;
  scanFoundAt: number;

  go: (screen: Screen, opts?: { flip?: boolean }) => void;
  spend: (amount: number, note: string, icon: IconName, mode?: string) => void;
  deposit: (index: number, amount: number) => void;
  endBurst: () => void;
  setPrice: (v: number) => void;
  setIncome: (v: number) => void;
  runScan: () => void;
  resetDay: () => void;
}

let nextId = 100;
let scanTimers: ReturnType<typeof setTimeout>[] = [];
let flipTimer: ReturnType<typeof setTimeout> | undefined;
const clearScan = () => {
  scanTimers.forEach(clearTimeout);
  scanTimers = [];
};

export const useDemo = create<Demo>((set, get) => ({
  screen: 'home',
  from: 'home',
  changedAt: -1e6,
  spentToday: START_SPENT,
  activity: startActivity,
  goals: startGoals,
  price: 2499,
  income: MONTH.income,
  burst: null,
  flips: 0,
  scanFoundAt: 0,

  go: (screen, opts) => {
    clearTimeout(flipTimer);
    clearScan();
    const swap = () => {
      const s = get();
      if (s.screen === screen) return set({ burst: null });
      set({
        screen,
        from: s.screen,
        changedAt: opts?.flip ? -1e6 : performance.now(),
        burst: null,
        scanFoundAt: 0,
      });
    };
    if (!opts?.flip) return swap();
    // Turn the phone and swap the screen while its back is to you.
    set((s) => ({ flips: s.flips + 1 }));
    flipTimer = setTimeout(swap, 330);
  },

  spend: (amount, note, icon, mode = 'UPI') => {
    const s = get();
    const before = limits(s.spentToday);
    const spentToday = s.spentToday + amount;
    const after = limits(spentToday);
    set({
      spentToday,
      activity: [
        { id: nextId++, icon, title: note, sub: `Just now · ${mode}`, amount },
        ...s.activity,
      ].slice(0, 6),
      burst: {
        id: nextId++,
        at: performance.now(),
        title: 'SPENT',
        amount,
        before: before.available,
        after: after.available,
        capacity: MONTH.income,
        caption:
          after.left >= 0
            ? `${money(after.left)} still safe to spend today`
            : `Over today by ${money(-after.left)}. Tomorrow adjusts.`,
        income: false,
        label: 'AVAILABLE COINS',
      },
    });
  },

  deposit: (index, amount) => {
    const goals = get().goals.map((g) => ({ ...g }));
    const g = goals[index];
    if (!g) return;
    const before = g.saved;
    g.saved = Math.min(g.target, g.saved + amount);
    set({
      goals,
      burst: {
        id: nextId++,
        at: performance.now(),
        title: `DROPPED IN ${g.name.toUpperCase()}`,
        amount,
        before,
        after: g.saved,
        capacity: g.target,
        caption: g.saved >= g.target ? `${g.name} is fully funded.` : `${money(g.target - g.saved)} to go`,
        income: true,
        label: 'IN THIS JAR',
      },
    });
  },

  endBurst: () => set({ burst: null }),
  setPrice: (price) => set({ price }),
  setIncome: (income) => set({ income }),

  runScan: () => {
    get().go('scan');
    scanTimers = [
      setTimeout(() => set({ scanFoundAt: performance.now() }), 1500),
      setTimeout(() => {
        get().spend(20, 'Ganesh Tea Stall', 'local_cafe');
        set({ screen: 'home', from: 'home', changedAt: -1e6, scanFoundAt: 0 });
      }, 3400),
    ];
  },

  resetDay: () => set({ spentToday: 0, burst: null }),
}));

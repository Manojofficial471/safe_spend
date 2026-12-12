import { create } from 'zustand';

export const LINES = [
  'That tea was 5 minutes of work.',
  'Hoo asked for a third jacket?',
  'Wait 48 hours. Still want it?',
  'Psst. Try shaking the phone.',
  'Wise. Very wise.',
];

interface OwlState {
  line: string | null;
  pokes: number;
  /** Where the speech bubble lives; moved every frame. */
  el: HTMLElement | null;
  say: (line: string | null) => void;
  poke: () => void;
}

let quiet: ReturnType<typeof setTimeout> | undefined;
export const useOwl = create<OwlState>((set, get) => ({
  line: null,
  pokes: 0,
  el: null,
  say: (line) => {
    clearTimeout(quiet);
    set({ line });
    if (line) quiet = setTimeout(() => set({ line: null }), 3600);
  },
  poke: () => set({ pokes: get().pokes + 1 }),
}));

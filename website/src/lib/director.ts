import type { Screen } from './demo';

/** How the phone travels between scenes: as a shower of coins, as one spinning coin, carried by the owl, by diving into its screen, dropped in from above, melted into gold, saved up in a jar, or pulled over by a hand. */
export type Fx = 'shower' | 'spin' | 'carry' | 'dive' | 'drop' | 'liquid' | 'save' | 'hand';

/**
 * One plain object the 3D scene reads every frame. The page writes to it on
 * scroll, so scrolling never re-renders React.
 */
export const director = {
  /** 0 hero · 1 safe number · 2 hours · 3 scan · 4 try it (fractional between). */
  p: 0,
  /** False once the 3D stage has scrolled out of view. */
  visible: true,
  reduced: false,
  /** The live site uses this one; FxSwitch changes it while testing. */
  fx: 'hand' as Fx,
  /** True while the 3D stage changes the phone's screen itself, once the phone is out of sight. */
  swaps: false,
  /** The scenes' elements, so the 3D stage can dim their words as it passes over. */
  scenes: [] as HTMLElement[],
};

/** An upright screen: words under the phone instead of beside it. Same limit as the stylesheet's. */
export const upright = () => innerWidth / innerHeight < 0.95;

/** Themes of the five stage scenes, in order. */
export const THEMES = ['graphite', 'cloud', 'cloud', 'graphite', 'graphite'] as const;

/** What the phone shows in each of them. */
export const SCENE_SCREENS: Screen[] = ['home', 'home', 'spend', 'scan', 'home'];

'use client';

import { useEffect, useRef } from 'react';
import { useDemo, type Screen } from '@/lib/demo';
import { director } from '@/lib/director';

/**
 * The working app as a flat phone, for small screens with Reduce Motion on, where the 3D one is left out.
 * Every copy on the page shows the same phone and only draws while it can be seen.
 */
export default function LivePhone({ screen, replaces, crop = false }: { screen: Screen; /** Only take over from this screen, so one the visitor picked stays. */ replaces?: Screen; crop?: boolean }) {
  const ref = useRef<HTMLCanvasElement>(null);

  useEffect(() => {
    const canvas = ref.current!;
    const compact = matchMedia('(max-width: 767px) and (prefers-reduced-motion: reduce)');
    let stop: (() => void) | undefined;

    const start = () => {
      let raf = 0;
      let dead = false;
      let seen = false;
      let inside = false;
      let io: IntersectionObserver | undefined;
      let onClick: ((e: MouseEvent) => void) | undefined;

      import('@/phone/renderer').then(({ phone }) => {
        if (dead) return;
        const ui = phone();
        canvas.width = ui.canvas.width;
        canvas.height = ui.canvas.height;
        const c = canvas.getContext('2d', { alpha: false })!;
        let frame = -1;
        const loop = () => {
          ui.draw(performance.now(), director.reduced);
          if (frame !== ui.frame) {
            frame = ui.frame;
            c.drawImage(ui.canvas, 0, 0);
          }
          raf = requestAnimationFrame(loop);
        };
        onClick = (e) => {
          const r = canvas.getBoundingClientRect();
          ui.tap(((e.clientX - r.left) / r.width) * 360, ((e.clientY - r.top) / r.height) * 783);
        };
        canvas.addEventListener('click', onClick);
        io = new IntersectionObserver(
          ([e]) => {
            if (e.isIntersecting !== seen) {
              seen = e.isIntersecting;
              cancelAnimationFrame(raf);
              if (seen) loop();
            }
            // Open what this part of the page is about, once, as the phone comes into view.
            const now = e.intersectionRatio >= 0.1;
            const demo = useDemo.getState();
            if (now && !inside && (!replaces || demo.screen === replaces)) demo.go(screen);
            inside = now;
          },
          { threshold: [0, 0.1] },
        );
        io.observe(canvas.parentElement!);
      });

      return () => {
        dead = true;
        cancelAnimationFrame(raf);
        io?.disconnect();
        if (onClick) canvas.removeEventListener('click', onClick);
      };
    };

    const sync = () => {
      stop?.();
      stop = compact.matches ? start() : undefined;
    };
    sync();
    compact.addEventListener('change', sync);
    return () => {
      compact.removeEventListener('change', sync);
      stop?.();
    };
  }, [screen, replaces]);

  return (
    <div className={`live-phone${crop ? ' crop' : ''}`}>
      <canvas ref={ref} width={720} height={1566} role="img" aria-label="The KaasuWise app, live. Tap it to use it." />
    </div>
  );
}

'use client';

import { useEffect, useRef, useState } from 'react';

const NOPE = ['Account', 'Bank login', 'Servers', 'Ads'];

export default function Privacy() {
  const list = useRef<HTMLUListElement>(null);
  const [seen, setSeen] = useState(false);

  useEffect(() => {
    const io = new IntersectionObserver(([e]) => e.isIntersecting && setSeen(true), { threshold: 0.45 });
    io.observe(list.current!);
    return () => io.disconnect();
  }, []);

  return (
    <section id="private" className="private on-graphite" data-theme="graphite">
      <div>
        <h2>Nobody’s watching but the owl</h2>
        <p>
          What you spend never leaves your phone. The app uses the internet only to check for updates. Your backup is a
          file, and you decide where it goes.
        </p>
      </div>
      <ul ref={list} className={seen ? 'nope seen' : 'nope'} aria-label="Things KaasuWise does not need">
        {NOPE.map((n, i) => (
          <li key={n} style={{ '--i': i } as React.CSSProperties}>
            <s>{n}</s>
          </li>
        ))}
      </ul>
    </section>
  );
}

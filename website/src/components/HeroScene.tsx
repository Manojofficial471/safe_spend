'use client';

import dynamic from 'next/dynamic';

function PhoneFallback() {
  return (
    <div className="phone-card">
      <div className="phone-top"><span>9:41</span><span className="phone-signal">● ▰</span></div>
      <div className="phone-heading">Good morning,<br /><b>Manoj 👋</b></div>
      <div className="phone-label">TODAY&apos;S SAFE SPEND</div>
      <div className="phone-amount">₹ 1,240</div>
      <div className="phone-progress"><span /></div>
      <div className="phone-foot"><span>Spent today</span><b>₹760</b></div>
      <div className="phone-nav"><i /><i /><i /><i /></div>
    </div>
  );
}

const ThreeHeroCanvas = dynamic(() => import('./ThreeHeroCanvas'), {
  ssr: false,
  loading: () => <PhoneFallback />,
});

export default function HeroScene() {
  return (
    <div className="hero-scene" aria-hidden="true">
      <ThreeHeroCanvas />
      <span className="scene-hint">MOVE YOUR POINTER TO TILT</span>
    </div>
  );
}

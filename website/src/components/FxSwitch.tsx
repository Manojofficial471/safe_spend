'use client';

import { useEffect, useState } from 'react';
import { director, type Fx } from '@/lib/director';

const CHOICES: [Fx, string][] = [
  ['hand', 'Hand pull'],
  ['save', 'Savings jar'],
  ['liquid', 'Liquid gold'],
  ['drop', 'Drop'],
  ['dive', 'Dive in'],
  ['carry', 'Owl delivery'],
  ['spin', 'Coin spin'],
  ['shower', 'Coin shower'],
];

/** For trying out scene transitions. Only shown by `next dev`. */
export default function FxSwitch() {
  const [fx, setFx] = useState<Fx>('hand');
  useEffect(() => {
    director.fx = fx;
  }, [fx]);
  return (
    <div className="fx-switch" role="group" aria-label="Transition to test">
      {CHOICES.map(([id, name]) => (
        <button key={id} type="button" aria-pressed={fx === id} onClick={() => setFx(id)}>
          {name}
        </button>
      ))}
    </div>
  );
}

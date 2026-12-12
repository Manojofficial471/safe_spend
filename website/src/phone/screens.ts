import type { IconName } from './icons';
import { QR_ROWS } from './qr';
import { drawCoin, drawJar, drawOwl } from './art';
import { C, H, Painter, W, easeIn, easeInOut, easeOut, rng } from './painter';
import { clamp, hoursLabel, lerp, money, workHours } from '@/lib/money';
import { itemFor } from '@/lib/item';
import { BURST_MS, DAYS_LEFT, MONTH, QUICK, limits, type Screen, type useDemo } from '@/lib/demo';

type S = ReturnType<typeof useDemo.getState>;
type Draw = (p: Painter, s: S) => void;

const X = 18;
const IW = W - X * 2;
const R = W - X;

/* ───────────────────────── shared pieces ───────────────────────── */

export const TABS: { screen: Screen; label: string; icon: IconName; on: IconName }[] = [
  { screen: 'home', label: 'Home', icon: 'space_dashboard_o', on: 'space_dashboard' },
  { screen: 'stats', label: 'Stats', icon: 'insights_o', on: 'insights' },
  { screen: 'jars', label: 'Jars', icon: 'savings_o', on: 'savings' },
  { screen: 'more', label: 'More', icon: 'grid_view_o', on: 'grid_view' },
];
export const isTab = (s: Screen) => TABS.some((t) => t.screen === s);

/** lib/screens/notch_nav_bar.dart: the notch glides under the active tab. */
export function drawNav(p: Painter, s: S) {
  const tab = Math.max(0, TABS.findIndex((t) => t.screen === s.screen));
  const pos = p.tween('nav', tab, 420);
  const c = p.ctx;
  const top = H - 84;
  const slot = W / TABS.length;
  const x = slot * (pos + 0.5);
  const nr = 32;
  const sh = 14;
  const cl = clamp(x - nr - sh, 0, 24);
  const cr = clamp(W - (x + nr + sh), 0, 24);

  const fade = c.createLinearGradient(0, top - 70, 0, top + 20);
  fade.addColorStop(0, 'rgba(0,0,0,0)');
  fade.addColorStop(1, 'rgba(0,0,0,.9)');
  c.fillStyle = fade;
  c.fillRect(0, top - 70, W, 160);

  c.beginPath();
  c.moveTo(0, top + cl);
  c.quadraticCurveTo(0, top, cl, top);
  c.lineTo(x - nr - sh, top);
  c.bezierCurveTo(x - nr + 2, top, x - nr + 2, top + nr, x, top + nr);
  c.bezierCurveTo(x + nr - 2, top + nr, x + nr - 2, top, x + nr + sh, top);
  c.lineTo(W - cr, top);
  c.quadraticCurveTo(W, top, W, top + cr);
  c.lineTo(W, H);
  c.lineTo(0, H);
  c.closePath();
  c.fillStyle = '#121212';
  c.fill();
  c.strokeStyle = 'rgba(255,255,255,.14)';
  c.lineWidth = 0.8;
  c.stroke();

  p.circle(x, top + 1, 25, '#fff');
  p.icon(TABS[tab].on, x, top + 1, 24, '#000');

  TABS.forEach((t, i) => {
    const k = clamp(1 - Math.abs(pos - i));
    const cx = slot * (i + 0.5);
    p.icon(t.icon, cx, top + 24 + 10 * k, 22, '#8a8a8a', 1 - k);
    p.text(t.label, cx, top + 50 + 2 * k, {
      size: 10.5,
      weight: k > 0.5 ? 700 : 500,
      align: 'center',
      color: k > 0.5 ? '#fff' : '#8a8a8a',
    });
    p.hit(`tab:${t.screen}`, slot * i, top - 18, slot, 102, () => s.go(t.screen));
  });
}

export function drawStatusBar(p: Painter) {
  p.text('9:41', 46, 33, { size: 14.5, weight: 700, align: 'center' });
  p.rr(W / 2 - 52, 11, 104, 30, 15, '#000');
  const x = W - 62;
  for (let i = 0; i < 4; i++) p.rr(x + i * 4.6, 32 - (4 + i * 2.2), 3.2, 4 + i * 2.2, 1, '#fff');
  p.rr(x + 24, 21.5, 22, 11, 3.6, undefined, 'rgba(255,255,255,.45)');
  p.rr(x + 25.8, 23.3, 16, 7.4, 2, '#fff');
}

export const drawHomeIndicator = (p: Painter) => p.rr(W / 2 - 58, H - 10, 116, 4.5, 3, '#fff');

function title(p: Painter, s: string, sub?: string) {
  p.text(s, X, 88, { size: 24, weight: 800, ls: -0.6 });
  if (sub) p.text(sub, X, 108, { size: 12.5, color: C.muted });
}

function appBar(p: Painter, s: S, label: string) {
  p.icon('arrow_back', X + 10, 80, 22);
  p.hit('back', 0, 54, 60, 52, () => s.go('more'));
  p.text(label, 56, 87, { size: 20, weight: 800, ls: -0.3 });
}

function section(p: Painter, label: string, y: number, action?: string) {
  p.text(label, X + 3, y, { size: 15, weight: 700, ls: -0.2 });
  if (action) p.text(action, R, y, { size: 11.5, weight: 600, color: C.muted, align: 'right' });
}

function row(p: Painter, y: number, o: { icon: IconName; filled?: boolean; title: string; sub: string; amount: string; tag?: string }) {
  p.card(X, y, IW, 62, 18);
  p.badge(o.icon, X + 10, y + 10, 42, o.filled);
  const aw = p.measure(o.amount, { size: 14, weight: 800 });
  p.text(o.title, X + 64, y + 28, { size: 14, weight: 700, max: IW - 90 - aw });
  p.text(o.sub, X + 64, y + 45, { size: 11, color: C.muted, max: IW - 130 });
  p.text(o.amount, R - 14, y + (o.tag ? 28 : 36), { size: 14, weight: 800, align: 'right' });
  if (o.tag) p.text(o.tag, R - 14, y + 45, { size: 10.5, color: C.muted, align: 'right' });
}

const idle = (p: Painter, seed: number) => ((p.now / 5200 + (seed % 100) / 100) % 1 + 1) % 1;

/* ───────────────────────── Home ───────────────────────── */

const home: Draw = (p, s) => {
  const l = limits(s.spentToday);
  // Header: the owl blinks every few seconds and looks around, like the app.
  const t = (p.now / 7000) % 2;
  const blinkAt = (a: number) => (t % 1 > a && t % 1 < a + 0.04 ? Math.sin(((t % 1) - a) / 0.04 * Math.PI) : 0);
  const look = t > 1.3 && t < 1.62 ? Math.sin(((t - 1.3) / 0.32) * Math.PI * 2) * 0.9 : 0;
  drawOwl(p.ctx, X - 4, 54, 46, { blink: Math.max(blinkAt(0.05), blinkAt(0.78)), look, tilt: look * 0.07, swing: -look * 0.4 });
  const kw = p.text('Kaasu', 64, 79, { size: 18, weight: 900, ls: -0.4 });
  p.text('Wise', 64 + kw, 79, { size: 18, weight: 400, ls: -0.4 });
  p.text('காசுவைஸ்', 64, 93, { size: 9.5, weight: 600, color: C.muted });
  p.badge('person_o', R - 40, 60, 40);

  p.text('Good evening', X, 126, { size: 12.5, weight: 500, color: C.muted });
  p.text('Kavya', X, 150, { size: 23, weight: 800, ls: -0.6 });

  // Jar hero
  p.card(X, 166, IW, 172);
  const avail = p.tween('avail', l.available);
  drawJar(p, X + 18, 184, 98, 136, clamp(avail / MONTH.income), 3, idle(p, 3));
  const rx = X + 136;
  const rw = R - 18 - rx;
  p.label('AVAILABLE COINS', rx, 198);
  p.text(money(avail), rx, 228, { size: 28, weight: 900, ls: -0.8 });
  p.text(`of ${money(MONTH.income)} this month`, rx, 246, { size: 11, color: C.muted });
  const left = p.tween('left', l.left);
  p.text(left < 0 ? 'Over today by' : 'Safe today', rx, 279, { size: 11.5, color: C.muted });
  p.text(money(Math.abs(left)), rx + rw, 280, { size: 16, weight: 900, align: 'right' });
  p.bar(rx, 289, rw, 6, p.tween('ratio', l.ratio));
  p.text(`Tomorrow ${money(l.tomorrow)} · ${DAYS_LEFT} days left`, rx, 314, { size: 10.5, color: C.muted, max: rw });

  // Quick actions
  const acts: [IconName, string, () => void][] = [
    ['north_east', 'Spend', () => s.go('spend')],
    ['south_west', 'Income', () => s.go('spend')],
    ['qr_code_scanner', 'Scan & Pay', () => s.runScan()],
  ];
  const aw = (IW - 20) / 3;
  acts.forEach(([icon, label, act], i) => {
    const x = X + i * (aw + 10);
    const on = i === 0;
    p.rr(x + 0.5, 350.5, aw - 1, 73, 18, on ? '#fff' : C.surface, on ? '#fff' : C.border);
    p.icon(icon, x + 24, 374, 22, on ? '#000' : '#fff');
    p.text(label, x + 14, 410, { size: 12, weight: 700, color: on ? '#000' : '#fff' });
    p.hit(`act:${i}`, x, 350, aw, 74, act);
  });

  // One-tap chips
  p.label('ONE TAP', X, 458, { size: 8.5 });
  let cx = X + 58;
  QUICK.forEach((q, i) => {
    const w = 34 + p.measure(`${q.note} ${money(q.amount)}`, { size: 12, weight: 700 }) + 14;
    if (cx + w > W + 30) return;
    p.rr(cx, 438, w, 34, 17, C.surface2, C.border);
    p.icon(q.icon, cx + 19, 455, 15);
    const tw = p.text(q.note, cx + 32, 459.5, { size: 12, weight: 600 });
    p.text(money(q.amount), cx + 32 + tw + 5, 459.5, { size: 12, weight: 800 });
    p.hit(`quick:${i}`, cx, 434, w, 42, () => s.spend(q.amount, q.note, q.icon));
    cx += w + 8;
  });

  // Today strip
  p.card(X, 486, IW, 90);
  const cells: [IconName, string, string][] = [
    ['today', money(p.tween('spent', s.spentToday)), 'Spent today'],
    ['local_fire_department_o', '6 days', 'Logged in a row'],
    ['schedule', `${Math.round(workHours(l.spentMonth, MONTH.income))} hrs`, 'Worked to pay'],
  ];
  cells.forEach(([icon, v, label], i) => {
    const x = X + 16 + i * ((IW - 8) / 3);
    if (i) p.rr(x - 12, 505, 1, 52, 0, C.border);
    p.icon(icon, x + 9, 512, 18, C.muted);
    p.text(v, x, 544, { size: 15, weight: 800 });
    p.text(label, x, 560, { size: 9.8, color: C.muted, max: 92 });
  });

  // Pace note
  p.card(X, 588, IW, 50, 20);
  p.icon('trending_up', X + 26, 613, 21);
  let nx = X + 48;
  nx += p.text("At this pace you'll save ", nx, 617, { size: 11.5, color: C.muted });
  nx += p.text(money(Math.max(0, l.pace)), nx, 617, { size: 11.5, weight: 800 });
  p.text(' this month.', nx, 617, { size: 11.5, color: C.muted });

  section(p, 'Recent activity', 668, 'See all');
  s.activity.slice(0, 3).forEach((a, i) =>
    row(p, 682 + i * 70, {
      icon: a.icon,
      filled: a.income,
      title: a.title,
      sub: a.sub,
      amount: `${a.income ? '+' : '−'} ${money(a.amount)}`,
      tag: a.income ? undefined : hoursLabel(workHours(a.amount, MONTH.income)).replace(' of work', ''),
    }),
  );
};

/* ───────────────────────── Spend sheet ───────────────────────── */

const CATS: [string, string, IconName][] = [
  ['food', 'Food', 'restaurant'],
  ['grocery', 'Groceries', 'shopping_cart'],
  ['travel', 'Travel', 'local_taxi'],
  ['shopping', 'Shopping', 'shopping_bag'],
  ['bills', 'Bills', 'receipt_long'],
  ['fun', 'Fun', 'movie'],
  ['health', 'Health', 'medical_services'],
  ['fuel', 'Fuel', 'local_gas_station'],
  ['gifts', 'Gifts', 'card_giftcard'],
  ['other', 'Other', 'category'],
];

function toggle(p: Painter, label: string, x: number, y: number, w: number, h: number, on: boolean) {
  p.rr(x, y, w, h, 14, on ? '#fff' : C.surface2);
  p.text(label, x + w / 2, y + h / 2 + 4.5, { size: 13, weight: 700, align: 'center', color: on ? '#000' : C.muted });
}

const spend: Draw = (p, s) => {
  const item = itemFor(s.price);
  const hrs = workHours(s.price, s.income);
  const l = limits(s.spentToday);
  const top = 112;
  p.ctx.fillStyle = 'rgba(0,0,0,.62)';
  p.ctx.fillRect(0, 0, W, H);
  p.hit('scrim', 0, 0, W, top, () => s.go('home'));
  p.rr(0, top, W, H - top + 40, 28, C.surface, 'rgba(255,255,255,.08)');
  p.rr(W / 2 - 20, top + 13, 40, 4, 2, C.muted);
  p.circle(R - 8, top + 26, 14, C.surface2);
  p.icon('close', R - 8, top + 26, 16);
  p.hit('close', R - 34, top, 60, 52, () => s.go('home'));

  toggle(p, 'Spend', X, 164, IW / 2 - 4, 42, true);
  toggle(p, 'Income', X + IW / 2 + 4, 164, IW / 2 - 4, 42, false);

  const v = money(p.tween('price', s.price, 260)).slice(1);
  const vw = p.measure(v, { size: 50, weight: 900, ls: -1.5 });
  const x0 = (W - vw - 32) / 2;
  p.text('₹', x0, 268, { size: 31, weight: 700, color: C.muted });
  p.text(v, x0 + 32, 270, { size: 50, weight: 900, ls: -1.5 });
  if ((p.now / 530) % 2 < 1) p.rr(x0 + 36 + vw, 232, 2, 42, 1, '#fff');

  p.pill(hoursLabel(hrs), W / 2, 288, 'schedule', 'center');
  if (s.price > l.left) p.pill("Above today's safe limit", W / 2, 320, undefined, 'center');

  const tw = (IW - 36) / 5;
  CATS.forEach(([id, label, icon], i) => {
    const x = X + (i % 5) * (tw + 9);
    const y = 360 + Math.floor(i / 5) * (tw + 9);
    const on = id === item.cat;
    p.rr(x + 0.75, y + 0.75, tw - 1.5, tw - 1.5, 18, on ? 'rgba(255,255,255,.12)' : C.surface2, on ? '#fff' : undefined, 1.5);
    p.icon(icon, x + tw / 2, y + 23, 22, on ? '#fff' : C.muted);
    p.text(label, x + tw / 2, y + 47, { size: 9.5, color: on ? '#fff' : C.muted, align: 'center' });
  });

  p.rr(X, 504, IW, 48, 16, C.surface2);
  p.icon('edit_note', X + 24, 528, 22, C.muted);
  p.text(item.name, X + 46, 533, { size: 14.5 });

  const want = item.cat === 'shopping' || item.cat === 'fun' || item.cat === 'food';
  toggle(p, 'Need', X, 564, IW / 2 - 5, 42, !want);
  toggle(p, 'Want', X + IW / 2 + 5, 564, IW / 2 - 5, 42, want);
  ['UPI', 'Cash', 'Card'].forEach((m, i) => toggle(p, m, X + i * ((IW + 10) / 3), 616, (IW - 20) / 3, 40, i === 0));

  p.button('save', `Spend ${money(s.price)}`, X, 676, IW, 56, () => {
    s.go('home');
    s.spend(s.price, item.name, item.icon);
  }, 'north');
};

/* ───────────────────────── Scan & Pay ───────────────────────── */

export function drawQr(p: Painter, x: number, y: number, size: number, fg = '#000') {
  const n = QR_ROWS.length;
  const u = size / n;
  p.ctx.fillStyle = fg;
  QR_ROWS.forEach((r, j) => {
    for (let i = 0; i < n; i++) if (r[i] === '1') p.ctx.fillRect(x + i * u, y + j * u, u + 0.3, u + 0.3);
  });
}

const scan: Draw = (p, s) => {
  const c = p.ctx;
  const g = c.createLinearGradient(0, 0, W, H);
  g.addColorStop(0, '#2b2c2f');
  g.addColorStop(0.5, '#1a1b1e');
  g.addColorStop(1, '#0c0c0d');
  c.fillStyle = g;
  c.fillRect(0, 0, W, H);

  const drift = Math.sin(p.now / 1400) * 5;
  const box = 248;
  const bx = (W - box) / 2;
  const by = 214;

  // What the camera sees: a tea stall's QR stand.
  c.save();
  c.translate(W / 2 + drift, by + box / 2 + Math.cos(p.now / 1700) * 4);
  c.rotate(-0.04 + Math.sin(p.now / 2100) * 0.012);
  p.rr(-112, -148, 224, 300, 18, '#F2F4F1');
  p.text('Ganesh Tea Stall', 0, -114, { size: 17, weight: 800, color: '#111', align: 'center' });
  drawQr(p, -84, -94, 168, '#111');
  p.text('Scan with any UPI app', 0, 110, { size: 12, weight: 600, color: '#555', align: 'center' });
  c.restore();

  c.save();
  c.beginPath();
  c.rect(0, 0, W, H);
  c.roundRect(bx, by, box, box, 32);
  c.fillStyle = 'rgba(0,0,0,.62)';
  c.fill('evenodd');
  c.restore();
  const found = s.scanFoundAt > 0;
  p.rr(bx, by, box, box, 32, undefined, found ? '#fff' : '#D6D6D6', found ? 4 : 3);
  if (!found) {
    const k = (Math.sin(p.now / 560) + 1) / 2;
    c.shadowColor = 'rgba(255,255,255,.8)';
    c.shadowBlur = 24;
    p.rr(bx + 16, by + 16 + k * (box - 34), box - 32, 3, 2, '#fff');
    c.shadowBlur = 0;
  }

  for (const [x, icon, act] of [
    [38, 'close', () => s.go('home')],
    [W - 38, 'flashlight_on', () => undefined],
  ] as const) {
    p.circle(x, 84, 21, 'rgba(255,255,255,.16)');
    p.icon(icon, x, 84, 21);
    p.hit(`scan:${icon}`, x - 26, 58, 52, 52, act);
  }

  p.text('Scan any UPI QR', W / 2, 560, { size: 21, weight: 800, align: 'center' });
  p.text('We pre-fill the shop, you pay in your UPI app,', W / 2, 584, { size: 12, color: 'rgba(255,255,255,.7)', align: 'center' });
  p.text('and the expense is logged automatically.', W / 2, 601, { size: 12, color: 'rgba(255,255,255,.7)', align: 'center' });

  if (found) {
    const k = easeOut((p.now - s.scanFoundAt) / 420);
    const y = H - 312 * k;
    p.rr(0, y, W, 360, 28, C.surface, 'rgba(255,255,255,.1)');
    p.rr(W / 2 - 20, y + 12, 40, 4, 2, C.muted);
    p.badge('local_cafe', X, y + 36, 48, true);
    p.text('Ganesh Tea Stall', X + 62, y + 58, { size: 18, weight: 800 });
    p.text('Paying by UPI', X + 62, y + 77, { size: 12, color: C.muted });
    p.pill('Remembered: Food · last paid ₹20', X, y + 104);
    p.text('₹', W / 2 - 46, y + 194, { size: 30, weight: 700, color: C.muted });
    p.text('20', W / 2 - 18, y + 196, { size: 50, weight: 900, ls: -1 });
    p.button('pay', 'Pay ₹20 via UPI', X, y + 228, IW, 54, () => undefined);
  }
};

/* ───────────────────────── Stats ───────────────────────── */

const DAILY = [420, 780, 260, 540, 1120, 310, 640, 480, 890, 180, 540, 520];

const stats: Draw = (p, s) => {
  const l = limits(s.spentToday);
  title(p, 'Stats', 'December 2026');

  p.card(X, 126, IW, 190);
  p.label('SPENT THIS MONTH', X + 18, 154);
  const pl = '18% vs last month';
  const pw = p.measure(pl, { size: 10.5, weight: 600 }) + 36;
  p.rr(R - 16 - pw, 138, pw, 24, 12, 'rgba(255,255,255,.08)', 'rgba(255,255,255,.25)');
  p.icon('arrow_downward', R - pw, 150, 12);
  p.text(pl, R - pw + 9, 154, { size: 10.5, weight: 600 });
  p.text(money(p.tween('month', l.spentMonth)), X + 18, 196, { size: 34, weight: 900, ls: -1 });
  const used = l.spentMonth / MONTH.budget;
  p.bar(X + 18, 212, IW - 36, 6, p.tween('used', used));
  p.text(`${Math.round(used * 100)}% of ${money(MONTH.budget)} monthly budget used`, X + 18, 238, { size: 11, color: C.muted });
  p.rr(X + 18, 252, IW - 36, 1, 0, C.border);
  (
    [
      ['south_west', money(MONTH.income), 'Money in'],
      ['north_east', money(l.spentMonth), 'Money out'],
      ['savings_o', money(l.available), 'Left'],
    ] as [IconName, string, string][]
  ).forEach(([icon, v, label], i) => {
    const x = X + 18 + i * 98;
    p.icon(icon, x + 8, 283, 16, C.muted);
    p.text(v, x + 22, 282, { size: 13, weight: 800 });
    p.text(label, x + 22, 297, { size: 10, color: C.muted });
  });

  section(p, 'Daily spending', 348);
  p.card(X, 362, IW, 160);
  const days = [...DAILY.slice(0, 11), s.spentToday];
  const max = Math.max(...days) * 1.12;
  const avg = days.reduce((a, b) => a + b, 0) / days.length;
  const bw = (IW - 40) / 12;
  days.forEach((v, i) => {
    const h = Math.max(3, (p.tween(`d${i}`, v) / max) * 106);
    p.rr(X + 20 + i * bw + 5, 484 - h, bw - 10, h, 4, i === 11 ? '#fff' : 'rgba(255,255,255,.35)');
    if (i === 0 || (i + 1) % 5 === 0 || i === 11)
      p.text(String(i + 1), X + 20 + i * bw + bw / 2, 504, { size: 10, color: C.muted, align: 'center' });
  });
  const ay = 484 - (avg / max) * 106;
  p.ctx.setLineDash([4, 4]);
  p.ctx.strokeStyle = 'rgba(255,255,255,.4)';
  p.ctx.lineWidth = 1;
  p.ctx.beginPath();
  p.ctx.moveTo(X + 16, ay);
  p.ctx.lineTo(R - 16, ay);
  p.ctx.stroke();
  p.ctx.setLineDash([]);
  p.text(`avg ${money(avg)}`, R - 18, ay - 6, { size: 10, color: '#c8c8c8', align: 'right' });

  section(p, 'Where it went', 556);
  p.card(X, 570, IW, 250);
  (
    [
      ['restaurant', 'Food', 0.34],
      ['shopping_cart', 'Groceries', 0.27],
      ['local_taxi', 'Travel', 0.18],
      ['movie', 'Fun', 0.12],
    ] as [IconName, string, number][]
  ).forEach(([icon, label, share], i) => {
    const y = 586 + i * 54;
    p.badge(icon, X + 16, y, 38);
    p.text(label, X + 66, y + 16, { size: 13, weight: 600 });
    p.text(money(l.spentMonth * share), R - 58, y + 16, { size: 13, weight: 800, align: 'right' });
    p.text(`${Math.round(share * 100)}%`, R - 18, y + 16, { size: 11, color: C.muted, align: 'right' });
    p.bar(X + 66, y + 26, IW - 84, 4, share);
  });
};

/* ───────────────────────── Jars ───────────────────────── */

const jars: Draw = (p, s) => {
  const total = s.goals.reduce((a, g) => a + g.saved, 0);
  title(p, 'Savings jars', `${money(p.tween('jartotal', total))} saved so far`);
  p.badge('add', R - 46, 66, 46, true);
  const w = (IW - 14) / 2;
  const h = 262;
  s.goals.forEach((g, i) => {
    const x = X + (i % 2) * (w + 14);
    const y = 130 + Math.floor(i / 2) * (h + 14);
    const prog = p.tween(`goal${i}`, g.saved / g.target, 1300);
    p.card(x, y, w, h);
    drawJar(p, x + 26, y + 16, w - 52, 178, prog, g.seed, idle(p, g.seed));
    const c = p.ctx;
    c.shadowColor = '#000';
    c.shadowBlur = 22;
    p.icon(g.icon, x + w / 2, y + 104, 26);
    p.text(`${Math.round(prog * 100)}%`, x + w / 2, y + 138, { size: 19, weight: 900, align: 'center' });
    p.text(`${Math.round(prog * 100)}%`, x + w / 2, y + 138, { size: 19, weight: 900, align: 'center' });
    c.shadowBlur = 0;
    p.text(g.name, x + w / 2, y + 222, { size: 14.5, weight: 800, align: 'center' });
    p.text(`${money(g.saved)} / ${money(g.target)}`, x + w / 2, y + 241, { size: 10.5, color: C.muted, align: 'center' });
    p.hit(`goal:${i}`, x, y, w, h, () => s.deposit(i, 500));
  });
};

/* ───────────────────────── More ───────────────────────── */

const TOOLS: [IconName, string, string, Screen | null][] = [
  ['qr_code_scanner', 'Scan & Pay', 'Pay any UPI QR & auto-log', 'scan'],
  ['receipt_long_o', 'Bills & EMIs', 'Reminders before due dates', 'bills'],
  ['credit_card', 'Credit cards', 'Bill dates, dues & interest', 'cards'],
  ['fact_check_o', 'Weekly catch-up', 'Find spends you forgot', null],
  ['hourglass_empty', 'Wait list', '48h cool-off for impulses', 'wait'],
  ['payments_o', 'Cash wallet', 'Count notes in your wallet', null],
  ['call_split', 'Split bill', 'Share via QR, no internet', 'split'],
  ['menu_book', 'Udhaar', 'Who owes whom', null],
];

const more: Draw = (p, s) => {
  p.text('Toolkit', X + 4, 92, { size: 24, weight: 800, ls: -0.6 });
  const w = (IW - 12) / 2;
  const h = 136;
  TOOLS.forEach(([icon, label, sub, to], i) => {
    const x = X + (i % 2) * (w + 12);
    const y = 112 + Math.floor(i / 2) * (h + 12);
    p.card(x, y, w, h);
    p.badge(icon, x + 15, y + 15, 44);
    p.text(label, x + 15, y + 98, { size: 14.5, weight: 800 });
    p.text(sub, x + 15, y + 116, { size: 10.5, color: C.muted, max: w - 24 });
    if (to) p.hit(`tool:${to}`, x, y, w, h, () => (to === 'scan' ? s.runScan() : s.go(to)));
  });
};

/* ───────────────────────── Tools ───────────────────────── */

function cardFace(p: Painter, x: number, y: number, w: number, bank: string, last4: string, net: string) {
  const c = p.ctx;
  const h = w / 1.586;
  const g = c.createLinearGradient(x, y, x + w, y + h);
  g.addColorStop(0, '#3D3D3D');
  g.addColorStop(0.5, '#1C1C1C');
  g.addColorStop(1, '#0A0A0A');
  p.rr(x, y, w, h, 16, g, 'rgba(255,255,255,.24)');
  c.save();
  c.beginPath();
  c.roundRect(x, y, w, h, 16);
  c.clip();
  const k = ((p.now / 4200) % 1) * 1.8 - 0.4;
  const sx = x + w * k;
  const sg = c.createLinearGradient(sx - 70, y, sx + 70, y + 60);
  sg.addColorStop(0, 'rgba(255,255,255,0)');
  sg.addColorStop(0.5, 'rgba(255,255,255,.09)');
  sg.addColorStop(1, 'rgba(255,255,255,0)');
  c.fillStyle = sg;
  c.fillRect(x, y, w, h);
  c.restore();
  p.text(bank, x + 20, y + 36, { size: 17, weight: 800, ls: 0.3 });
  p.icon('contactless_o', x + w - 32, y + 31, 25, 'rgba(255,255,255,.75)');
  const cg = c.createLinearGradient(x + 20, y + 54, x + 72, y + 92);
  cg.addColorStop(0, '#E6E6E6');
  cg.addColorStop(0.5, '#9E9E9E');
  cg.addColorStop(1, '#D0D0D0');
  p.rr(x + 20, y + 56, 50, 38, 7, cg);
  c.strokeStyle = '#6E6E6E';
  c.lineWidth = 1;
  c.beginPath();
  for (const t of [0.35, 0.65]) {
    c.moveTo(x + 20, y + 56 + 38 * t);
    c.lineTo(x + 70, y + 56 + 38 * t);
  }
  c.moveTo(x + 45, y + 56);
  c.lineTo(x + 45, y + 94);
  c.stroke();
  p.text(`••••  ••••  ••••  ${last4}`, x + 20, y + h - 46, { size: 17, weight: 600, ls: 1.2 });
  p.text('KAVYA', x + 20, y + h - 19, { size: 11, weight: 600, color: 'rgba(255,255,255,.6)', ls: 1.2 });
  c.save();
  c.font = `italic 900 18px ${p.font}`;
  c.textAlign = 'right';
  c.fillStyle = '#fff';
  c.fillText(net, x + w - 20, y + h - 18);
  c.restore();
  return h;
}

const cards: Draw = (p, s) => {
  appBar(p, s, 'Credit cards');
  p.card(X, 112, IW, 74);
  [
    ['OWED ON CARDS', '₹14,210'],
    ['BILLS TO PAY', '₹8,640'],
    ['LIMIT LEFT', '₹1,05,790'],
  ].forEach(([l, v], i) => {
    p.label(l, X + 16 + i * 102, 141, { size: 7.8, ls: 0.8 });
    p.text(v, X + 16 + i * 102, 165, { size: 15.5, weight: 800 });
  });
  const h = cardFace(p, X, 204, IW, 'Kaveri Bank', '4471', 'RuPay');
  let y = 204 + h + 28;
  p.text('₹14,210 used', X, y, { size: 12, weight: 700 });
  p.text('₹1,05,790 of ₹1,20,000 left', R, y, { size: 11, color: C.muted, align: 'right' });
  p.bar(X, y + 9, IW, 5, 0.118, '#fff', C.surface2);
  p.icon('event_o', X + 9, y + 40, 17);
  p.text('Bill ₹8,640 · due 15 Dec (in 3 days)', X + 26, y + 44, { size: 12, weight: 700 });
  p.rr(R - 56, y + 26, 56, 29, 15, '#fff');
  p.text('Pay', R - 28, y + 45, { size: 12, weight: 800, color: '#000', align: 'center' });
  y += 78;
  section(p, 'On this card', y + 6);
  row(p, y + 20, { icon: 'shopping_bag', title: 'Winter jacket', sub: '9 Dec · Card', amount: '− ₹3,199', tag: '13 hrs' });
  row(p, y + 90, { icon: 'local_gas_station', title: 'Fuel', sub: '7 Dec · Card', amount: '− ₹1,000', tag: '3.9 hrs' });
};

const bills: Draw = (p, s) => {
  const l = limits(s.spentToday);
  appBar(p, s, 'Bills & EMIs');
  p.card(X, 112, IW, 156);
  p.label('STILL TO PAY THIS MONTH', X + 18, 141);
  p.text('₹17,089', X + 18, 175, { size: 31, weight: 900, ls: -1 });
  p.text('4 bills left', X + 18, 194, { size: 11, color: C.muted });
  p.rr(X + 18, 209, IW - 36, 1, 0, C.border);
  [
    [money(l.available - 17089), 'Coins after bills'],
    ['₹17,089', 'Bills per month'],
    ['₹51,200', 'EMIs left'],
  ].forEach(([v, label], i) => {
    p.text(v, X + 18 + i * 98, 236, { size: 14, weight: 800 });
    p.text(label, X + 18 + i * 98, 252, { size: 10, color: C.muted });
  });
  section(p, 'Coming up', 302);
  (
    [
      ['bolt', 'Electricity', '13 Dec · Monthly', 'Due tomorrow', '₹1,240', true],
      ['home_o', 'Rent', '15 Dec · Monthly', 'Due in 3 days', '₹12,000', false],
      ['subscriptions_o', 'Streaming', '18 Dec · Monthly · Autopay', 'Due in 6 days', '₹649', false],
      ['account_balance_o', 'Bike loan', '20 Dec · EMI 9 of 24', 'Due in 8 days', '₹3,200', false],
    ] as [IconName, string, string, string, string, boolean][]
  ).forEach(([icon, name, sub, due, amt, hot], i) => {
    const y = 316 + i * 92;
    const emi = name === 'Bike loan';
    p.card(X, y, IW, emi ? 108 : 84, 22);
    p.badge(icon, X + 12, y + 18, 46, hot);
    p.text(name, X + 70, y + 32, { size: 14, weight: 700 });
    p.text(sub, X + 70, y + 49, { size: 11, color: C.muted });
    p.text(due, X + 70, y + 66, { size: 11, weight: 700, color: hot ? '#fff' : C.muted });
    p.text(amt, R - 14, y + 32, { size: 14, weight: 800, align: 'right' });
    p.rr(R - 62, y + 44, 48, 26, 10, hot ? '#fff' : undefined, hot ? undefined : 'rgba(255,255,255,.2)');
    p.text('Pay', R - 38, y + 61.5, { size: 11.5, weight: 800, align: 'center', color: hot ? '#000' : '#fff' });
    if (emi) p.bar(X + 14, y + 90, IW - 28, 4, 8 / 24);
  });
};

const split: Draw = (p, s) => {
  appBar(p, s, 'Split a bill');
  p.text('Ask friends to scan', W / 2, 160, { size: 22, weight: 800, align: 'center' });
  p.text('Dinner, ₹1,680 between 4', W / 2, 184, { size: 13, color: C.muted, align: 'center' });
  p.rr(W / 2 - 134, 212, 268, 268, 24, '#fff');
  drawQr(p, W / 2 - 112, 234, 224);
  p.text('Each owes you ₹420', W / 2, 526, { size: 20, weight: 800, align: 'center' });
  p.text('Added to your Udhaar list so you', W / 2, 551, { size: 12.5, color: C.muted, align: 'center' });
  p.text('can track who paid back.', W / 2, 568, { size: 12.5, color: C.muted, align: 'center' });
  let x = X + 44;
  for (const n of ['Arun', 'Divya', 'Joseph']) {
    const w = p.measure(n, { size: 13, weight: 600 }) + 30;
    p.rr(x, 594, w, 36, 12, C.surface2);
    p.text(n, x + 15, 617, { size: 13, weight: 600 });
    x += w + 10;
  }
  p.button('done', 'Done', X, 676, IW, 56, () => s.go('home'));
};

const wait: Draw = (p, s) => {
  appBar(p, s, 'Wait list');
  p.card(X, 112, IW, 84);
  p.label('SAVED BY WAITING', X + 18, 141);
  p.text('₹11,498', X + 18, 175, { size: 30, weight: 900, ls: -0.8 });
  section(p, 'Cooling off', 230);
  (
    [
      ['Noise-cancelling headphones', '₹18,999', '31h 20m left to decide', 0.35],
      ['Sneakers', '₹2,499', '6h 04m left to decide', 0.87],
    ] as [string, string, string, number][]
  ).forEach(([n, v, t, k], i) => {
    const y = 244 + i * 156;
    p.card(X, y, IW, 146);
    p.text(n, X + 16, y + 31, { size: 14, weight: 800, max: 200 });
    p.text(v, R - 16, y + 31, { size: 14, weight: 800, align: 'right' });
    p.text(t, X + 16, y + 49, { size: 11, color: C.muted });
    p.bar(X + 16, y + 64, IW - 32, 6, k, '#D6D6D6');
    p.button(`buy${i}`, 'Bought', X + 16, y + 86, (IW - 42) / 2, 42, () => undefined, undefined, false);
    p.button(`skip${i}`, "Don't need it", X + 26 + (IW - 42) / 2, y + 86, (IW - 42) / 2, 42, () => undefined);
  });
  section(p, 'History', 588);
  row(p, 602, { icon: 'shopping_bag', title: 'Smart watch', sub: 'Skipped. Saved!', amount: '₹6,999' });
  row(p, 672, { icon: 'shopping_bag', title: 'Second jacket', sub: 'Skipped. Saved!', amount: '₹4,499' });
};

export const SCREENS: Record<Screen, Draw> = { home, stats, jars, more, spend, scan, cards, bills, split, wait };

/* ───────────────────────── "Coins leave the jar" ───────────────────────── */

export function drawBurst(p: Painter, s: S) {
  const b = s.burst;
  if (!b) return;
  const age = p.now - b.at;
  const v = clamp(age / BURST_MS);
  const c = p.ctx;
  c.save();
  c.globalAlpha = Math.min(1, age / 180) * (1 - easeIn((age - BURST_MS + 240) / 240));
  c.fillStyle = 'rgba(0,0,0,.93)';
  c.fillRect(0, 0, W, H);

  const lw = p.measure(b.title, { size: 10, weight: 700, ls: 2 }) + 26;
  p.rr((W - lw) / 2, 128, lw, 26, 13, undefined, 'rgba(255,255,255,.24)');
  p.text(b.title, W / 2 + 1, 145, { size: 10, weight: 700, ls: 2, color: C.muted, align: 'center' });
  const pop = 0.85 + 0.15 * easeOut((age - 80) / 350);
  c.save();
  c.translate(W / 2, 196);
  c.scale(pop, pop);
  p.text(`${b.income ? '+' : '−'} ${money(b.amount)}`, 0, 0, { size: 42, weight: 900, ls: -1, align: 'center' });
  c.restore();

  const k = easeInOut(clamp((v - 0.1) / 0.6));
  const level = clamp(lerp(b.before, b.after, k) / b.capacity, 0.05, 1);
  const jw = 168;
  const jh = 226;
  const jx = (W - jw) / 2;
  const jy = 318;
  const pile = drawJar(p, jx, jy, jw, jh, level, 3);

  const n = b.amount < 100 ? 4 : b.amount < 1000 ? 6 : 8;
  const rnd = rng(b.id);
  for (let i = 0; i < n; i++) {
    const jit = rnd() * 2 - 1;
    const t = clamp((v - 0.06 - i * (0.5 / n)) / 0.3);
    if (t <= 0 || t >= 1) continue;
    const e = b.income ? easeIn(t) : easeOut(t);
    const y = b.income ? lerp(246, pile, e) : lerp(pile, 246, e);
    const x = W / 2 + jit * 26 * (b.income ? 1 - t : t);
    c.globalAlpha = Math.min(1, (1 - t) * 5, t * 8);
    drawCoin(c, x, y, 21, Math.abs(Math.cos(t * Math.PI * 2.5 + i)));
    c.globalAlpha = 1;
  }

  p.label(b.label, W / 2, 586, { align: 'center', size: 10, ls: 2 });
  p.text(money(lerp(b.before, b.after, k)), W / 2, 618, { size: 30, weight: 800, align: 'center' });
  c.globalAlpha *= clamp((age - 500) / 300);
  p.text(b.caption, W / 2, 646, { size: 12.5, color: '#b5b5b5', align: 'center', max: W - 40 });
  c.restore();
}

import HeroScene from '@/components/HeroScene';
import TerminalAbout from '@/components/TerminalAbout';
import type { Metadata } from 'next';
import './portfolio.css';

export const metadata: Metadata = {
  title: 'Manoj Janaki Raman | Flutter Developer',
  description: 'Manoj Janaki Raman is a Flutter developer in Chennai, India, building thoughtful cross-platform mobile apps with Flutter and Dart.',
};

const skills = [
  'Flutter', 'Dart', 'REST APIs', 'GraphQL', 'Firebase', 'GetX', 'Provider', 'Riverpod',
  'WebSockets', 'Google Maps', 'Responsive UI', 'App Store deployment',
];

const experience = [
  {
    role: 'Flutter Developer', company: 'Instiqa', place: 'Chennai', period: 'May 2025 — Present',
    points: [
      'Build responsive, pixel-precise interfaces for an employee management SaaS platform.',
      'Integrate REST APIs, GraphQL projections and WebSockets for real-time product features.',
      'Improve reliability by resolving critical bugs and strengthening Provider-based state management.',
    ],
  },
  {
    role: 'Flutter Developer', company: 'Lumy Software Solution', place: 'Chennai, India', period: 'Feb 2024 — May 2025',
    points: [
      'Developed and maintained Flutter apps for multiple clients using GetX.',
      'Integrated REST APIs, Firebase Authentication, Firestore and Google Maps.',
      'Worked with senior developers to deliver responsive screens and improve app performance.',
    ],
  },
];

type Project = {
  number: string;
  name: string;
  kind: string;
  description: string;
  tags: string[];
  detail: string;
  tone: string;
  href?: string;
};

const projects: Project[] = [
  {
    number: '01', name: 'Barrow', kind: 'Work project · CRM & workforce',
    description: 'A workforce management platform with job diaries, timesheets, site audits, meetings, invoices, assets and attendance.',
    tags: ['Flutter', 'Provider', 'Firebase', 'WebSockets'],
    detail: 'Built responsive modules, real-time chat and role-based access for admins, managers and employees.',
    tone: 'mint',
  },
  {
    number: '02', name: 'Davos Taxi', kind: 'Work project · Ride hailing',
    description: 'A driver and rider experience for booking trips, following rides live and navigating to destinations.',
    tags: ['Flutter', 'GetX', 'Google Maps', 'Firebase'],
    detail: 'Implemented OTP sign-in, live ride tracking, dynamic requests and the booking-to-completion flow.',
    tone: 'blue',
  },
  {
    number: '03', name: 'Grivalam', kind: 'Work project · Bus booking',
    description: 'A bus booking app that helps travellers choose dates, check available seats and get their tickets.',
    tags: ['Flutter', 'GetX', 'Firebase'],
    detail: 'Connected Firebase data for current availability and a smooth ticket booking experience.',
    tone: 'peach',
  },
  {
    number: '04', name: 'Kerala Cabs', kind: 'Work project · Driver & rider apps',
    description: 'Two connected cab booking experiences for passengers and drivers, from requesting a ride to reviewing trip history.',
    tags: ['Flutter', 'GetX', 'Firebase'],
    detail: 'Worked on authentication, ride management and a clear, reliable booking experience.',
    tone: 'lavender',
  },
  {
    number: '05', name: 'SafeSpend', kind: 'Personal project · KaasuWise',
    description: 'A private, offline-first spending planner that helps people understand what is safe to spend today.',
    tags: ['Flutter', 'Dart', 'Personal finance'],
    detail: 'Designed around simple daily spending guidance, local data and a friendly product experience.',
    tone: 'yellow',
    href: 'https://github.com/Manojofficial471/safe_spend',
  },
  {
    number: '06', name: 'Paadal', kind: 'Personal project',
    description: 'A Spotify companion app built with Flutter, with a player that shifts its colours to match the music.',
    tags: ['Flutter', 'Riverpod', 'Spotify Web API', 'OAuth PKCE'],
    detail: 'Features synced lyrics, queue controls, music search and a tactile orb navigation that springs between tabs.',
    tone: 'pink',
    href: 'https://github.com/Manojofficial471/paadal',
  },
  {
    number: '07', name: 'Blood Donation', kind: 'Personal project · Community health',
    description: 'A Flutter app connecting blood donors with people who need blood, with search and request flows.',
    tags: ['Flutter', 'Dart', 'Firebase'],
    detail: 'Includes donation eligibility guidance and quick call or message actions to reach donors.',
    tone: 'peach', href: 'https://github.com/Manojofficial471/Blood_donate',
  },
  {
    number: '08', name: 'Spotify UI Clone', kind: 'Personal project · Music interface',
    description: 'A responsive recreation of Spotify’s web music experience, built to explore interface and interaction design.',
    tags: ['Flutter', 'Dart', 'Responsive UI'],
    detail: 'Dark styling, interactive playlists, smooth navigation and a dynamic player layout.',
    tone: 'mint', href: 'https://github.com/Manojofficial471/spotify-web',
  },
  {
    number: '09', name: 'AI Chatbot', kind: 'Personal project · Conversational AI',
    description: 'A Flutter chat experience powered by the Gemini API for quick, contextual conversations.',
    tags: ['Flutter', 'Gemini API', 'REST API'],
    detail: 'A responsive chat interface with API-driven replies and animated interactions.',
    tone: 'lavender', href: 'https://github.com/Manojofficial471/Ai_chatbot',
  },
];

function Arrow() {
  return <svg aria-hidden="true" viewBox="0 0 20 20" fill="none"><path d="M4.2 10h11.3M10 4.5l5.5 5.5L10 15.5" stroke="currentColor" strokeWidth="1.6" strokeLinecap="round" strokeLinejoin="round" /></svg>;
}

export default function Page() {
  return (
    <main id="portfolio-root">
      <header className="topbar wrap" id="top">
        <a className="wordmark" href="#top" aria-label="Manoj Janaki Raman, home"><span className="mark">m.</span><span>manoj<span className="wordmark-muted">.dev</span></span></a>
        <nav aria-label="Main navigation">
          <a href="#work">Work</a><a href="#projects">Projects</a><a href="#about">About</a>
        </nav>
        <a className="top-contact" href="mailto:Manojofficial471@gmail.com">Let&apos;s talk <Arrow /></a>
      </header>

      <section className="hero wrap" aria-labelledby="hero-title">
        <div className="hero-copy">
          <p className="eyebrow"><span className="status-dot" /> FLUTTER DEVELOPER <span className="eyebrow-divider">/</span> CHENNAI, INDIA</p>
          <h1 id="hero-title">I build apps<br />that feel <span className="hand-underline">right.</span></h1>
          <p className="hero-intro">Hey, I&apos;m Manoj — a Flutter developer turning thoughtful ideas into dependable mobile experiences for people and businesses.</p>
          <div className="hero-actions"><a className="button button-dark" href="#projects">Explore my work <Arrow /></a><a className="text-link" href="/Manoj-Resume.pdf" download>Download résumé <span className="download-icon">↓</span></a><a className="text-link terminal-jump" href="#terminal">Try my terminal <span>↵</span></a></div>
          <div className="hero-meta"><span>2+ years building with Flutter</span><span className="meta-line" /><span>APIs · realtime · responsive UI</span></div>
        </div>
        <div className="hero-art" aria-label="Decorative abstract illustration representing mobile app development">
          <div className="art-grid" />
          <HeroScene />
          <div className="floating-chip chip-flutter"><span>◈</span> Flutter</div>
          <div className="floating-chip chip-dart"><span>◆</span> Dart</div>
          <div className="art-caption">MADE WITH CARE <span>✳</span></div>
        </div>
        <a className="scroll-cue" href="#work"><span className="scroll-cue-line" /> SCROLL TO EXPLORE</a>
      </section>

      <section className="work-section" id="work">
        <div className="wrap">
          <div className="section-heading"><div><p className="eyebrow">A LITTLE ABOUT MY JOURNEY</p><h2>Good work is<br /><span>built together.</span></h2></div><p className="section-intro">I enjoy the whole process: understanding a problem, shaping a useful interface and making sure every detail works in the real world.</p></div>
          <div className="experience-list">
            {experience.map((job, i) => <article className="experience-row" key={job.company}>
              <div className="experience-index">0{i + 1}</div>
              <div className="experience-title"><h3>{job.role}</h3><p>{job.company} <span>·</span> {job.place}</p></div>
              <div className="experience-detail"><ul>{job.points.map(point => <li key={point}>{point}</li>)}</ul></div>
              <div className="experience-period">{job.period}</div>
            </article>)}
          </div>
        </div>
      </section>

      <section className="about-story-section" id="about">
        <div className="wrap about-story-grid">
          <div className="about-story-copy">
            <p className="eyebrow">ABOUT ME, WITH A LITTLE INTERACTION</p>
            <h2>Thoughtful apps.<br /><span>Thoughtful details.</span></h2>
            <p className="about-story-intro">I&apos;m Manoj Janaki Raman, a Flutter developer in Chennai. I work across the mobile stack, from shaping a responsive screen to connecting APIs and real-time behavior.</p>
            <div className="build-loop">
              <div><span>01</span><p><b>Understand the flow</b><small>Start with what a person needs to do.</small></p></div>
              <div><span>02</span><p><b>Make it feel natural</b><small>Turn that flow into clear, responsive UI.</small></p></div>
              <div><span>03</span><p><b>Make it dependable</b><small>Connect the data, state and edge cases.</small></p></div>
            </div>
            <p className="build-signature">Flutter is the canvas. The details are the craft. <span>✳</span></p>
          </div>
          <TerminalAbout />
        </div>
      </section>

      <section className="projects-section wrap" id="projects">
        <div className="section-heading projects-heading"><div><p className="eyebrow">SELECTED PROJECTS</p><h2>Built for the<br /><span>everyday.</span></h2></div><p className="section-intro">A mix of products I&apos;ve helped bring to life at work and ideas I&apos;m exploring on my own.</p></div>
        <div className="project-grid">
          {projects.map(project => <article className={`project-card ${project.tone}`} key={project.number}>
            <div className="project-topline"><span>{project.number} / {String(projects.length).padStart(2, '0')}</span><span className="project-star">✳</span></div>
            <p className="project-kind">{project.kind}</p><h3>{project.name}</h3><p className="project-description">{project.description}</p>
            <div className="project-detail">{project.detail}</div>
            <ul className="tag-list">{project.tags.map(tag => <li key={tag}>{tag}</li>)}</ul>
            {project.href && <a className="project-link" href={project.href} target="_blank" rel="noreferrer">View on GitHub <Arrow /></a>}
          </article>)}
        </div>
      </section>

      <section className="about-section" id="toolkit">
        <div className="wrap about-layout">
          <div><p className="eyebrow">TOOLS I WORK WITH</p><h2>My toolkit.</h2><p className="about-copy">The right tools help good ideas hold up as they grow. These are the ones I reach for most.</p><p className="education-note"><b>Education</b><br />Master of Computer Applications · Sri Venkateswara College of Engineering<br />Bachelor of Computer Applications · D.R.B.C.C. Hindu College</p></div>
          <div className="skill-cloud">{skills.map((skill, i) => <span className={i < 3 ? 'skill featured-skill' : 'skill'} key={skill}>{skill}</span>)}</div>
        </div>
      </section>

      <footer className="footer wrap">
        <div className="footer-cta"><p className="eyebrow">HAVE A GOOD ONE IN MIND?</p><h2>Let&apos;s build<br />something <span>useful.</span></h2><a className="button button-light" href="mailto:Manojofficial471@gmail.com">Get in touch <Arrow /></a></div>
        <div className="footer-bottom"><a className="wordmark" href="#top"><span className="mark">m.</span><span>manoj<span className="wordmark-muted">.dev</span></span></a><p>Flutter developer based in Chennai, India.</p><div className="footer-links"><a href="mailto:manojofficial471@gmail.com">Email</a><a href="tel:+919943657195">Phone</a><a href="https://github.com/Manojofficial471" target="_blank" rel="noreferrer">GitHub</a></div><span className="copyright">© 2026 Manoj Janaki Raman</span></div>
      </footer>
    </main>
  );
}

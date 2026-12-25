'use client';

import { useRef, useState, type FormEvent } from 'react';

type ActionLink = { label: string; href: string; download?: boolean };
type Entry = { command: string; lines: string[]; action?: ActionLink };

const quickCommands = ['about', 'projects', 'skills', 'contact'];

export default function TerminalAbout() {
  const [entries, setEntries] = useState<Entry[]>([]);
  const [value, setValue] = useState('');
  const input = useRef<HTMLInputElement>(null);

  const runCommand = (raw: string) => {
    const command = raw.trim().toLowerCase();
    if (!command) return;
    setValue('');

    if (command === 'clear') {
      setEntries([]);
      return;
    }

    let entry: Entry;
    switch (command) {
      case 'help':
        entry = { command, lines: ['about  projects  skills  experience  contact  resume  clear', 'Tip: use a command button below or type one here.'] };
        break;
      case 'about':
      case 'whoami':
        entry = { command, lines: ['Manoj Janaki Raman — Flutter developer in Chennai, India.', 'I like turning messy requirements into calm, dependable mobile experiences.'] };
        break;
      case 'projects':
        entry = { command, lines: ['Paadal · Spotify companion with a music-reactive player', 'SafeSpend · offline-first daily spending planner', 'Blood Donation · donor search and request app', 'AI Chatbot · Gemini-powered Flutter chat'] };
        break;
      case 'skills':
        entry = { command, lines: ['Flutter · Dart · REST · GraphQL · Firebase', 'Riverpod · Provider · GetX · WebSockets · Google Maps'] };
        break;
      case 'experience':
        entry = { command, lines: ['Instiqa · Flutter Developer · May 2025 — Present', 'Lumy Software Solution · Flutter Developer · Feb 2024 — May 2025'] };
        break;
      case 'contact':
        entry = { command, lines: ['Let’s talk about a product worth building.'], action: { label: 'Email Manoj', href: 'mailto:manojofficial471@gmail.com' } };
        break;
      case 'resume':
      case 'cv':
        entry = { command, lines: ['Résumé ready to download.'], action: { label: 'Download résumé', href: '/Manoj-Resume.pdf', download: true } };
        break;
      case 'open paadal':
        entry = { command, lines: ['Opening the Paadal project repository.'], action: { label: 'View Paadal on GitHub', href: 'https://github.com/Manojofficial471/paadal' } };
        break;
      case 'open safeSpend'.toLowerCase():
        entry = { command, lines: ['Opening the SafeSpend project repository.'], action: { label: 'View SafeSpend on GitHub', href: 'https://github.com/Manojofficial471/safe_spend' } };
        break;
      default:
        entry = { command, lines: [`Command not found: ${command}`, 'Type “help” to see what this terminal understands.'] };
    }

    setEntries(current => [...current, entry].slice(-8));
  };

  const submit = (event: FormEvent<HTMLFormElement>) => {
    event.preventDefault();
    runCommand(value);
  };

  return (
    <div className="terminal" id="terminal" aria-label="Interactive About Me terminal">
      <div className="terminal-titlebar">
        <div className="terminal-lights" aria-hidden="true"><i /><i /><i /></div>
        <span>manoj@flutter <b>~/about</b></span>
        <span className="terminal-zsh">zsh</span>
      </div>
      <div className="terminal-screen">
        <p className="terminal-welcome"><span>manoj@flutter</span>:<b>~/about</b>$ ./introduce.sh</p>
        <p className="terminal-welcome-copy">A developer, a few shipped apps, and a soft spot for the details people feel.</p>
        <div className="terminal-output" role="log" aria-live="polite" aria-relevant="additions text">
          {entries.map((entry, index) => <div className="terminal-entry" key={`${entry.command}-${index}`}>
            <p className="terminal-command"><span>$</span> {entry.command}</p>
            {entry.lines.map(line => <p className="terminal-line" key={line}>{line}</p>)}
            {entry.action && <a className="terminal-action" href={entry.action.href} download={entry.action.download}>{entry.action.label} ↗</a>}
          </div>)}
        </div>
        <form className="terminal-form" onSubmit={submit}>
          <label htmlFor="terminal-command"><span>$</span><span className="sr-only">Type a terminal command</span></label>
          <input ref={input} id="terminal-command" value={value} onChange={event => setValue(event.target.value)} placeholder="type help" autoComplete="off" spellCheck={false} />
          <button type="submit" aria-label="Run command">↵</button>
        </form>
        <div className="terminal-quick" aria-label="Suggested commands">
          {quickCommands.map(command => <button key={command} type="button" onClick={() => runCommand(command)}>{command}</button>)}
        </div>
      </div>
      <p className="terminal-footnote">No tricks. Just the bits you came to know.</p>
    </div>
  );
}

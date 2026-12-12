import OwlMark from './OwlMark';
import { site } from '@/lib/site';

export default function Footer() {
  const stores = [
    ['App Store', site.appStoreUrl],
    ['Google Play', site.playStoreUrl],
  ] as const;
  const live = stores.filter(([, url]) => url);

  return (
    <footer id="get" className="foot on-graphite" data-theme="graphite">
      <div className="foot-top">
        <h2>Give your money an owl</h2>
        <div className="chips">
          {live.map(([name, url]) => (
            <a key={name} className="btn" href={url!}>
              Get it on {name}
            </a>
          ))}
          {site.apkUrl && !site.playStoreUrl && (
            <a className="btn" href={site.apkUrl}>
              Download for Android
            </a>
          )}
          <a className="btn quiet" href={site.github}>
            See the code on GitHub
          </a>
        </div>
        {site.apkUrl && !site.playStoreUrl && (
          <p>Open the downloaded file to install it. Android may ask you to allow apps from your browser first.</p>
        )}
        {!site.appStoreUrl && <p>The iPhone app is coming soon.</p>}
      </div>

      {/* The coin from the top of the page, setting like a sun. */}
      <div className="sunset">
        <OwlMark className="sunset-owl" watch />
        <svg className="sunset-ring" viewBox="-500 -500 1000 1000" aria-hidden="true">
          <defs>
            <path id="ring" d="M-473 0a473 473 0 1 1 946 0a473 473 0 1 1 -946 0" />
          </defs>
          <circle r="494" fill="none" stroke="var(--gold-shade)" strokeWidth="3" />
          <circle r="466" fill="none" stroke="var(--gold-shade)" strokeWidth="2" />
          <text fontSize="21" fontWeight="800" fill="var(--gold-shade)">
            <textPath href="#ring" textLength="2950" lengthAdjust="spacing">
              {'KAASUWISE • காசுவைஸ் • '.repeat(10)}
            </textPath>
          </text>
        </svg>
        <div className="sunset-words">
          <p className="made">
            Made with{' '}
            <svg className="heart" viewBox="0 0 24 24" role="img" aria-label="love">
              <path d="M12 21.2 10.6 20C5.4 15.3 2 12.2 2 8.4 2 5.3 4.4 3 7.4 3c1.8 0 3.5.8 4.6 2.2C13.1 3.8 14.8 3 16.6 3 19.6 3 22 5.3 22 8.4c0 3.8-3.4 6.9-8.6 11.6z" />
            </svg>{' '}
            by{' '}
            {/* Tamil letters need their own language tag and looser spacing. */}
            {site.author.split(/([\u0B80-\u0BFF]+)/).map((part, i) =>
              i % 2 ? (
                <span key={i} className="made-tamil" lang="ta">
                  {part}
                </span>
              ) : (
                part
              ),
            )}
          </p>
        </div>
      </div>
    </footer>
  );
}

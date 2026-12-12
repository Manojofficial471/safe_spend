import type { Metadata, Viewport } from 'next';
import { Anek_Latin, Anek_Tamil, Inter } from 'next/font/google';
import { site } from '@/lib/site';
import './globals.css';

// One Indian type family for the whole page, Latin and Tamil drawn together.
const anek = Anek_Latin({ subsets: ['latin', 'latin-ext'], axes: ['wdth'], variable: '--font-anek', display: 'swap' });
const anekTamil = Anek_Tamil({ subsets: ['tamil'], axes: ['wdth'], variable: '--font-anek-tamil', display: 'swap' });
// Only used inside the phone, standing in for the system font.
const inter = Inter({ subsets: ['latin', 'latin-ext'], variable: '--font-inter', display: 'swap' });

export const metadata: Metadata = {
  title: 'KaasuWise: know what’s safe to spend today',
  description: site.description,
  openGraph: { title: 'KaasuWise', description: site.description, type: 'website' },
};

export const viewport: Viewport = { themeColor: '#1C1D20', width: 'device-width', initialScale: 1 };

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en" className={`${anek.variable} ${anekTamil.variable} ${inter.variable}`}>
      <body>{children}</body>
    </html>
  );
}

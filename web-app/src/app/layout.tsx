import type { Metadata, Viewport } from 'next';
import { Instrument_Sans, JetBrains_Mono, Spectral } from 'next/font/google';
import { cookies, headers } from 'next/headers';
import type { ReactNode } from 'react';
import { preconnect } from 'react-dom';
import { loadPublicConfig } from '@/core/configuration/public-config';
import { ContainerProvider } from '@/core/di/container-provider';
import { StyleNonce } from '@/shared/components/style-nonce';
import { Toaster } from '@/shared/components/ui/toaster';
import { parseTheme, themeCookie } from '@/shared/lib/theme';
import './globals.css';

// The phone's typefaces. Downloaded at build time and served from here.
// `subsets` is what loads ahead; letters outside it load when a page has them.
const sans = Instrument_Sans({ subsets: ['latin'], variable: '--font-instrument-sans' });
const serif = Spectral({ subsets: ['latin'], weight: ['400', '500'], variable: '--font-spectral' });
const mono = JetBrains_Mono({ subsets: ['latin'], variable: '--font-jetbrains-mono', preload: false });

export const metadata: Metadata = {
  title: { default: 'Days Together', template: '%s · Days Together' },
  // Private to two people; nothing here belongs in a search engine.
  robots: { index: false, follow: false },
};

export const viewport: Viewport = { viewportFit: 'cover' };

export default async function RootLayout({ children }: { children: ReactNode }) {
  // Reading the request also makes every page render per request, which the
  // nonce and the run-time configuration need.
  const nonce = (await headers()).get('x-nonce') ?? '';
  const theme = parseTheme((await cookies()).get(themeCookie)?.value);
  const config = loadPublicConfig();
  // Every page asks Supabase for data as soon as its scripts run.
  preconnect(new URL(config.supabaseUrl).origin, { crossOrigin: 'anonymous' });
  return (
    <html
      lang="en"
      data-theme={theme === 'system' ? undefined : theme}
      className={`${sans.variable} ${serif.variable} ${mono.variable}`}
    >
      <body>
        <StyleNonce nonce={nonce} />
        <ContainerProvider config={config}>{children}</ContainerProvider>
        <Toaster />
      </body>
    </html>
  );
}

import type { Metadata } from 'next';
import { connection } from 'next/server';
import type { ReactNode } from 'react';
import { loadPublicConfig } from '@/core/configuration/public-config';
import { ContainerProvider } from '@/core/di/container-provider';

export const metadata: Metadata = {
  title: 'Days Together',
  // Private to two people; nothing here belongs in a search engine.
  robots: { index: false, follow: false },
};

export default async function RootLayout({ children }: { children: ReactNode }) {
  // Rendered per request: the nonce and the configuration are both run-time values.
  await connection();
  return (
    <html lang="en">
      <body>
        <ContainerProvider config={loadPublicConfig()}>{children}</ContainerProvider>
      </body>
    </html>
  );
}

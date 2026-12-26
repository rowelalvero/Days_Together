import type { NextConfig } from 'next';

const config: NextConfig = {
  output: 'standalone',
  // The repository root has its own package-lock.json; without these Next
  // takes that folder as the project root.
  outputFileTracingRoot: import.meta.dirname,
  turbopack: { root: import.meta.dirname },
  poweredByHeader: false,
  reactStrictMode: true,
  // This repository's rules for agents are in CLAUDE.md; don't generate more.
  agentRules: false,
  experimental: {
    agentUpgrade: false,
    // Without it, a page that can't be fetched reloads the tab, and what was being typed is lost.
    useOffline: true,
  },
  headers: async () => [
    {
      source: '/:path*',
      headers: [
        { key: 'X-Content-Type-Options', value: 'nosniff' },
        // Browsers heed it only over HTTPS, so local HTTP is unaffected.
        { key: 'Strict-Transport-Security', value: 'max-age=31536000' },
        { key: 'Cross-Origin-Opener-Policy', value: 'same-origin' },
        { key: 'Referrer-Policy', value: 'no-referrer' },
        { key: 'Permissions-Policy', value: 'camera=(), microphone=(), geolocation=()' },
      ],
    },
  ],
};

export default config;

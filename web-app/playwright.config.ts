import { defineConfig } from '@playwright/test';

// Runs the built standalone server, the same one the container runs.
export default defineConfig({
  testDir: 'e2e',
  forbidOnly: !!process.env.CI,
  // `github` posts each failure on the run, where it can be read without signing in.
  reporter: process.env.CI ? [['line'], ['github']] : 'list',
  use: {
    baseURL: 'http://127.0.0.1:3100',
    // PLAYWRIGHT_CHANNEL=chrome uses the installed Chrome instead of a download.
    channel: process.env.PLAYWRIGHT_CHANNEL,
  },
  webServer: {
    command: 'npm run start',
    url: 'http://127.0.0.1:3100/api/health',
    env: {
      PORT: '3100',
      HOSTNAME: '127.0.0.1',
      // auth.spec.ts needs a real local stack behind these; the rest need none.
      SUPABASE_URL: process.env.E2E_SUPABASE_URL ?? 'http://127.0.0.1:54321',
      SUPABASE_ANON_KEY: process.env.E2E_SUPABASE_ANON_KEY ?? 'smoke-test-key',
      DESIGN_PREVIEW: '1',
    },
  },
});

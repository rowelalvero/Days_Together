import { defineConfig, globalIgnores } from 'eslint/config';
import nextVitals from 'eslint-config-next/core-web-vitals';
import nextTypescript from 'eslint-config-next/typescript';

const noSupabase = {
  group: ['@supabase/*'],
  message: 'Only infrastructure/ and core/ talk to Supabase. Use a repository interface.',
};
const noDeepModules = {
  group: ['@/modules/*/*'],
  message: "Import another module through its index.ts ('@/modules/<name>').",
};
const pureLayers = {
  group: ['**/infrastructure/**', '**/presentation/**', '@/core/di/*', '@/core/supabase/*', 'react', 'react-dom', 'next', 'next/*'],
  message: 'domain/ and application/ depend on nothing outside themselves but plain core/ code.',
};
const restrict = (...patterns) => ({ 'no-restricted-imports': ['error', { patterns }] });

// Order matters: the last matching block replaces the rule's options.
export default defineConfig([
  ...nextVitals,
  ...nextTypescript,
  { files: ['src/**'], rules: restrict(noSupabase, noDeepModules) },
  { files: ['src/core/**', 'src/modules/*/infrastructure/**'], rules: restrict(noDeepModules) },
  { files: ['src/modules/*/{domain,application}/**'], rules: restrict(noSupabase, noDeepModules, pureLayers) },
  // The composition root is the one place that sees the implementations.
  { files: ['src/core/di/container.ts'], rules: { 'no-restricted-imports': 'off' } },
  globalIgnores(['.next/**', 'next-env.d.ts', 'playwright-report/**', 'test-results/**']),
]);

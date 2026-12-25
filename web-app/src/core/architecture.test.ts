// The import rules in eslint.config.mjs hold the layers apart; this proves
// they fire. A mistyped pattern would otherwise pass everything.
import { ESLint } from 'eslint';
import { expect, test } from 'vitest';

const eslint = new ESLint({ cwd: `${import.meta.dirname}/../..` });
const refused = async (filePath: string, from: string) => {
  const [result] = await eslint.lintText(`import '${from}';\n`, { filePath });
  return result?.messages.some((m) => m.ruleId === 'no-restricted-imports') ?? false;
};

test('layer and module boundaries are enforced', { timeout: 60_000 }, async () => {
  expect(await refused('src/modules/chat/presentation/x.tsx', '@supabase/supabase-js')).toBe(true);
  expect(await refused('src/app/x.tsx', '@supabase/ssr')).toBe(true);
  expect(await refused('src/modules/chat/infrastructure/x.ts', '@/modules/photos/domain/photo')).toBe(true);
  expect(await refused('src/modules/chat/domain/x.ts', '../infrastructure/y')).toBe(true);
  expect(await refused('src/modules/chat/application/x.ts', 'react')).toBe(true);
  expect(await refused('src/shared/components/x.tsx', '@/modules/chat')).toBe(true);
  expect(await refused('src/modules/chat/infrastructure/x.ts', 'zod')).toBe(true);

  expect(await refused('src/modules/chat/infrastructure/x.ts', '@supabase/supabase-js')).toBe(false);
  expect(await refused('src/modules/chat/domain/x.ts', '@/core/dates/wall-clock')).toBe(false);
  expect(await refused('src/modules/chat/application/x.ts', '@/modules/photos')).toBe(false);
  expect(await refused('src/core/di/container.ts', '@/modules/chat/infrastructure/x')).toBe(false);
});

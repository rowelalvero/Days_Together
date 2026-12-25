import { expect, test } from '@playwright/test';
import { watch } from './watch';

test('the page runs under the strict policy with a fresh nonce', async ({ page, request }) => {
  const problems = await watch(page);

  const response = await page.goto('/');
  expect(page.url()).toMatch(/\/sign-in$/);
  await expect(page.getByRole('heading', { name: 'Sign in' })).toBeVisible();
  // React attached: the scripts ran despite the policy.
  await page.waitForFunction(() => Object.keys(document.body).some((k) => k.startsWith('__react')));
  expect(problems()).toEqual([]);

  const policy = response?.headers()['content-security-policy'] ?? '';
  expect(policy).toContain("'strict-dynamic'");
  expect(policy).not.toContain('unsafe');
  expect(response?.headers()).toMatchObject({
    'strict-transport-security': 'max-age=31536000',
    'cross-origin-opener-policy': 'same-origin',
    'x-content-type-options': 'nosniff',
    'referrer-policy': 'no-referrer',
  });
  expect((await request.get('/')).headers()['content-security-policy']).not.toBe(policy);
});

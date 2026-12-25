import { expect, test } from '@playwright/test';

test('the page runs under the strict policy with a fresh nonce', async ({ page, request }) => {
  const problems: string[] = [];
  page.on('console', (m) => m.type() === 'error' && problems.push(m.text()));
  page.on('pageerror', (e) => problems.push(e.message));

  const response = await page.goto('/');
  await expect(page.getByRole('heading', { name: 'Days Together' })).toBeVisible();
  // React attached: the scripts ran despite the policy.
  await page.waitForFunction(() => Object.keys(document.body).some((k) => k.startsWith('__react')));
  expect(problems).toEqual([]);

  const policy = response?.headers()['content-security-policy'] ?? '';
  expect(policy).toContain("'strict-dynamic'");
  expect(policy).not.toContain('unsafe');
  expect((await request.get('/')).headers()['content-security-policy']).not.toBe(policy);
});

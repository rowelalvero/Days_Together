import { AxeBuilder } from '@axe-core/playwright';
import { expect, test } from '@playwright/test';
import { watch } from './watch';

// The preview's links lead to pages that don't exist yet, and Next prefetches them.
const real = (problems: string[]) => problems.filter((p) => !p.includes('404'));

const widths = { phone: 360, tablet: 768, laptop: 1280, desktop: 1920 };

for (const theme of ['light', 'dark'] as const) {
  test(`accessible and strict-policy clean, ${theme}`, async ({ page, context, baseURL }) => {
    const problems = await watch(page);
    await context.addCookies([{ name: 'theme', value: theme, url: baseURL! }]);
    for (const [name, width] of Object.entries(widths)) {
      await page.setViewportSize({ width, height: 800 });
      await page.goto('/design');
      const overflow = await page.evaluate(() => document.documentElement.scrollWidth - innerWidth);
      expect(overflow, `sideways scroll on ${name}`).toBeLessThanOrEqual(0);
      const { violations } = await new AxeBuilder({ page }).analyze();
      expect(violations.map((v) => `${name}: ${v.id} ${v.nodes[0]?.html}`)).toEqual([]);
    }
    expect(real(problems())).toEqual([]);
  });
}

test('the dialog takes focus, closes on Escape and gives focus back', async ({ page }) => {
  const problems = await watch(page);
  await page.goto('/design');
  const trigger = page.getByRole('button', { name: 'Ask to delete' });
  await trigger.click();
  const dialog = page.getByRole('dialog', { name: 'Ask Ben to delete this?' });
  await expect(dialog).toBeVisible();
  await expect(dialog.locator(':focus')).toHaveCount(1);
  expect((await new AxeBuilder({ page }).include('[role=dialog]').analyze()).violations).toEqual([]);
  await page.keyboard.press('Escape');
  await expect(dialog).toBeHidden();
  await expect(trigger).toBeFocused();
  await page.getByRole('button', { name: 'Show saved' }).click();
  await expect(page.getByText('Memory saved')).toBeVisible();
  expect(real(problems())).toEqual([]);
});

test('a chosen theme is in the page the server sends', async ({ page, request }) => {
  await page.goto('/design');
  await page.getByText('Dark', { exact: true }).click();
  await expect(page.locator('html')).toHaveAttribute('data-theme', 'dark');
  await expect(page.locator('body')).toHaveCSS('background-color', 'rgb(11, 13, 20)');
  const html = await (await request.get('/design', { headers: { cookie: 'theme=dark' } })).text();
  expect(html).toMatch(/<html[^>]*data-theme="dark"/);
});

test('one navigation at a time, and the skip link works', async ({ page }) => {
  await page.setViewportSize({ width: 360, height: 800 });
  await page.goto('/design');
  await expect(page.getByRole('navigation')).toHaveCount(1);
  await page.keyboard.press('Tab');
  await page.keyboard.press('Enter');
  await expect(page.locator('#content')).toBeFocused();
  await page.setViewportSize({ width: 1280, height: 800 });
  await expect(page.getByRole('navigation')).toHaveCount(1);
});

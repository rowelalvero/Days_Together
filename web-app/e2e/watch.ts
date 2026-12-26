import type { Page } from '@playwright/test';

/** What a browser reports that the site didn't do: loads cut off by leaving a page, and the style Playwright adds for a screenshot. */
const notOurs: Record<string, RegExp[]> = {
  firefox: [/The connection to ws:\S+ was interrupted while the page was loading/],
  webkit: [/^Load failed$/, /^Failed to fetch RSC payload .*Load failed$/, /^Refused to apply a stylesheet because its hash, its nonce/, /^Policy: style-src-elem inline$/],
};

/** Collects script errors and anything the content security policy refused. */
export async function watch(page: Page): Promise<() => string[]> {
  const problems: string[] = [];
  await page.addInitScript(() =>
    document.addEventListener('securitypolicyviolation', (e) => console.error(`Policy: ${e.violatedDirective} ${e.blockedURI}`)),
  );
  page.on('console', (m) => m.type() === 'error' && problems.push(m.text()));
  page.on('pageerror', (e) => problems.push(e.message));
  const ignored = notOurs[page.context().browser()?.browserType().name() ?? ''] ?? [];
  return () => problems.filter((p) => !ignored.some((n) => n.test(p)));
}

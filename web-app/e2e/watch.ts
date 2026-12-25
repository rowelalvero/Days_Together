import type { Page } from '@playwright/test';

/** Collects script errors and anything the content security policy refused. */
export async function watch(page: Page): Promise<() => string[]> {
  const problems: string[] = [];
  await page.addInitScript(() =>
    document.addEventListener('securitypolicyviolation', (e) => console.error(`Policy: ${e.violatedDirective} ${e.blockedURI}`)),
  );
  page.on('console', (m) => m.type() === 'error' && problems.push(m.text()));
  page.on('pageerror', (e) => problems.push(e.message));
  return () => problems;
}

// The web's colours are the phone's, and text in them is readable.
import { readFileSync } from 'node:fs';
import { expect, test } from 'vitest';

const css = readFileSync(new URL('./globals.css', import.meta.url), 'utf8');
const dart = readFileSync(new URL('../../../lib/app/theme/theme_manager.dart', import.meta.url), 'utf8');

/** A token's value per theme. */
function token(name: string) {
  const pair = new RegExp(`--${name}: light-dark\\((#\\w{6}), (#\\w{6})\\);`).exec(css);
  const single = new RegExp(`--${name}: (#\\w{6});`).exec(css);
  const [light, dark] = pair ? [pair[1], pair[2]] : [single?.[1], single?.[1]];
  if (!light || !dark) throw new Error(`No token ${name}`);
  return { light, dark };
}

function phone(theme: string, field: string) {
  const block = dart.slice(dart.indexOf(`name: '${theme}'`));
  const value = new RegExp(`${field}: Color\\(0xFF(\\w{6})\\)`).exec(block)?.[1];
  return `#${value?.toLowerCase()}`;
}

const channels = (hex: string) => [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16) / 255);
function luminance(hex: string) {
  const [r = 0, g = 0, b = 0] = channels(hex).map((v) => (v <= 0.03928 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4));
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}
function contrast(a: string, b: string) {
  const [low = 0, high = 0] = [luminance(a), luminance(b)].sort((x, y) => x - y);
  return (high + 0.05) / (low + 0.05);
}

test.each([
  ['background', 'backgroundColor'],
  ['foreground', 'textColor'],
  ['popover', 'primaryColor'],
  ['primary', 'accentColor'],
])('%s matches the phone', (name, field) => {
  expect(token(name)).toEqual({ light: phone('Keepsake Paper', field), dark: phone('Midnight Ink', field) });
});

test.each(['light', 'dark'] as const)('text is at least 4.5:1 and control edges 3:1, %s', (theme) => {
  for (const surface of ['background', 'card', 'popover', 'accent']) {
    const against = (name: string) => contrast(token(name)[theme], token(surface)[theme]);
    for (const text of ['foreground', 'muted-foreground', 'primary-text']) {
      expect(against(text), `${text} on ${surface}`).toBeGreaterThanOrEqual(4.5);
    }
    if (surface === 'accent') continue;
    for (const text of ['destructive-text', 'success-text']) {
      expect(against(text), `${text} on ${surface}`).toBeGreaterThanOrEqual(4.5);
    }
    expect(against('input'), `input on ${surface}`).toBeGreaterThanOrEqual(3);
  }
  for (const fill of ['primary', 'destructive']) {
    expect(contrast(token(`${fill}-foreground`)[theme], token(fill)[theme]), fill).toBeGreaterThanOrEqual(4.5);
  }
});

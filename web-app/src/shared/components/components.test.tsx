// @vitest-environment jsdom
import { getNonce } from 'get-nonce';
import { fireEvent, render, screen } from '@testing-library/react';
import { afterEach, expect, test, vi } from 'vitest';
import { cn } from '@/shared/lib/cn';
import { parseTheme } from '@/shared/lib/theme';
import { SidebarNavigation } from './navigation';
import { StyleNonce } from './style-nonce';
import { ThemePicker } from './theme-picker';
import { TextField } from './ui/field';

const path = vi.hoisted(() => ({ current: '/home' }));
vi.mock('next/navigation', () => ({ usePathname: () => path.current }));

afterEach(() => {
  delete document.documentElement.dataset.theme;
  document.cookie = 'theme=; max-age=0';
});

test('a field ties its label and error to the input', () => {
  const { rerender } = render(<TextField label="Email" hint="Work or personal" />);
  const input = screen.getByLabelText('Email');
  const note = () => document.getElementById(input.getAttribute('aria-describedby') ?? '')?.textContent;
  expect(note()).toBe('Work or personal');
  expect(input.getAttribute('aria-invalid')).toBeNull();
  rerender(<TextField label="Email" hint="Work or personal" error="Enter an email" />);
  expect(note()).toBe('Enter an email');
  expect(input.getAttribute('aria-invalid')).toBe('true');
});

test('navigation marks the section you are in, and only that one', () => {
  path.current = '/memories/42';
  render(<SidebarNavigation />);
  const current = screen.getAllByRole('link').filter((a) => a.getAttribute('aria-current') === 'page');
  expect(current.map((a) => a.textContent)).toEqual(['Memories']);
});

test('choosing a theme applies and remembers it; the device choice clears both', () => {
  render(<ThemePicker initial="system" />);
  fireEvent.click(screen.getByLabelText('Dark'));
  expect(document.documentElement.dataset.theme).toBe('dark');
  expect(document.cookie).toContain('theme=dark');
  fireEvent.click(screen.getByLabelText('Device'));
  expect(document.documentElement.dataset.theme).toBeUndefined();
  expect(document.cookie).not.toContain('theme=');
});

test('an unknown theme cookie follows the device', () => {
  expect(parseTheme('dark')).toBe('dark');
  expect(parseTheme('"><script>')).toBe('system');
  expect(parseTheme(undefined)).toBe('system');
});

test('type sizes and colours can be combined', () => {
  expect(cn('text-body text-foreground')).toBe('text-body text-foreground');
  expect(cn('text-body', 'text-caption')).toBe('text-caption');
});

test('styles keep the nonce the page loaded with, whatever a refresh brings', () => {
  const { rerender } = render(<StyleNonce nonce="first" />);
  rerender(<StyleNonce nonce="later" />);
  expect(getNonce()).toBe('first');
});

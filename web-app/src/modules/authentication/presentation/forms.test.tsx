// @vitest-environment jsdom
import { fireEvent, render, screen, waitFor } from '@testing-library/react';
import type { ReactNode } from 'react';
import { beforeEach, expect, test, vi } from 'vitest';
import type { Container } from '@/core/di/container';
import { ContainerContext } from '@/core/di/container-provider';
import { fakeContainer } from '@/core/di/fake-container';
import { AppError } from '@/core/errors/app-error';
import { startOver } from '@/core/session/start-over';
import { ForgotPasswordForm, NewPasswordForm, SessionWatcher, SignInForm, SignOutButton } from '..';

vi.mock('@/core/session/start-over', () => ({ startOver: vi.fn() }));
beforeEach(() => vi.mocked(startOver).mockClear());

const show = (ui: ReactNode, auth: Partial<Container['auth']> = {}) =>
  render(<ContainerContext value={fakeContainer({ auth })}>{ui}</ContainerContext>);
const type = (label: string, value: string) => fireEvent.change(screen.getByLabelText(label), { target: { value } });
const press = (name: string) => fireEvent.click(screen.getByRole('button', { name }));

test('signing in trims as the phone does, then starts afresh at home', async () => {
  const signIn = vi.fn(async () => {});
  show(<SignInForm />, { signIn });
  type('Email', ' ana@test.local ');
  type('Password', ' secret pass ');
  press('Sign in');
  await waitFor(() => expect(startOver).toHaveBeenCalledWith('/home'));
  expect(signIn).toHaveBeenCalledWith('ana@test.local', 'secret pass');
});

test('a refused sign-in says why and lets the user try again', async () => {
  show(<SignInForm />, { signIn: async () => { throw new AppError('invalid', 'invalid_credentials'); } });
  type('Email', 'ana@test.local');
  type('Password', 'wrong');
  press('Sign in');
  expect((await screen.findByRole('alert')).textContent).toMatch(/don't match/);
  expect(screen.getByRole('button', { name: 'Sign in' })).toHaveProperty('disabled', false);
  expect(startOver).not.toHaveBeenCalled();
});

test('missing fields are named and nothing is sent', async () => {
  const signIn = vi.fn();
  const { container } = show(<SignInForm />, { signIn });
  press('Sign in');
  expect(await screen.findByText('Please enter your email')).toBeDefined();
  expect(screen.getByText('Please enter your password')).toBeDefined();
  expect(signIn).not.toHaveBeenCalled();
  // A form sent before its script is ready must not put the password in the address.
  expect(container.querySelector('form')?.method).toBe('post');
});

test('asking for a reset link returns to this site and never says whether the account exists', async () => {
  const sendPasswordReset = vi.fn(async () => {});
  show(<ForgotPasswordForm />, { sendPasswordReset });
  type('Email', 'ana@test.local');
  press('Send reset link');
  expect((await screen.findByRole('status')).textContent).toMatch(/^If that email has an account/);
  expect(sendPasswordReset).toHaveBeenCalledWith('ana@test.local', `${window.location.origin}/auth/reset`);
});

test('a new password must be long enough without its outer spaces, and match', async () => {
  const setNewPassword = vi.fn(async () => {});
  show(<NewPasswordForm />, { setNewPassword });
  type('New password', '1234567 ');
  type('Confirm new password', 'different');
  press('Save password');
  expect(await screen.findByText('Password must be at least 8 characters')).toBeDefined();
  expect(screen.getByText('Passwords do not match')).toBeDefined();
  expect(setNewPassword).not.toHaveBeenCalled();

  type('New password', 'long enough ');
  type('Confirm new password', 'long enough ');
  press('Save password');
  await waitFor(() => expect(setNewPassword).toHaveBeenCalledWith('long enough'));
  await waitFor(() => expect(startOver).toHaveBeenCalledWith('/home'));
});

test('signing out leaves the page even when the server cannot be told', async () => {
  vi.spyOn(console, 'warn').mockImplementation(() => {});
  show(<SignOutButton />, { signOut: async () => { throw new AppError('offline'); } });
  press('Sign out');
  await waitFor(() => expect(startOver).toHaveBeenCalledWith('/sign-in'));
});

test('a page is left when its user changes, not when the same user is reported again', () => {
  let report: (id: string | null) => void = () => {};
  const stop = vi.fn();
  const { unmount } = show(<SessionWatcher userId="a" />, { onUserChange: (listener) => ((report = listener), stop) });
  report('a');
  expect(startOver).not.toHaveBeenCalled();
  report(null);
  report('b');
  expect(startOver).toHaveBeenCalledTimes(2);
  unmount();
  expect(stop).toHaveBeenCalled();
});

// @vitest-environment jsdom
import { render, screen } from '@testing-library/react';
import { expect, test, vi } from 'vitest';
import type { Container } from './container';
import { ContainerContext, ContainerProvider, useContainer } from './container-provider';

function Probe({ onContainer }: { onContainer?: (c: Container) => void }) {
  const container = useContainer();
  onContainer?.(container);
  return <p>ready</p>;
}

test('a component gets the container a test provides', () => {
  const fake: Container = { auth: { currentUser: async () => null, signOut: async () => {} }, workspace: { getMine: async () => null } };
  const seen = vi.fn();
  render(<ContainerContext value={fake}><Probe onContainer={seen} /></ContainerContext>);
  expect(seen).toHaveBeenCalledWith(fake);
});

test('the provider keeps one container across renders', () => {
  const config = { supabaseUrl: 'http://127.0.0.1:54321', supabaseAnonKey: 'k' };
  const seen = new Set<Container>();
  const tree = () => <ContainerProvider config={config}><Probe onContainer={(c) => seen.add(c)} /></ContainerProvider>;
  const { rerender } = render(tree());
  rerender(tree());
  expect(screen.getByText('ready')).toBeDefined();
  expect(seen.size).toBe(1);
});

test('using it with no provider fails clearly', () => {
  vi.spyOn(console, 'error').mockImplementation(() => {});
  expect(() => render(<Probe />)).toThrow(/ContainerProvider/);
});

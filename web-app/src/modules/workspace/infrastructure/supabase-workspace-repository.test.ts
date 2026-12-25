import { createClient } from '@supabase/supabase-js';
import { expect, test, vi } from 'vitest';
import { SupabaseWorkspaceRepository } from './supabase-workspace-repository';

/** The real client against scripted PostgREST answers, matched by URL. */
function repository(answers: [match: string, body: unknown, status?: number][]) {
  const fetch = vi.fn(async (input: RequestInfo | URL) => {
    const url = decodeURIComponent(String(input));
    const answer = answers.find(([match]) => url.includes(match));
    if (!answer) throw new Error(`Unexpected request: ${url}`);
    return Response.json(answer[1], { status: answer[2] ?? 200 });
  });
  const client = createClient('http://db.test', 'anon', { global: { fetch }, auth: { persistSession: false } });
  return { repo: new SupabaseWorkspaceRepository(client), fetch };
}

const couple = {
  id: 'c1', status: 'active', story_title: 'Us', start_date: '2024-02-14T00:00:00+00:00', start_time_hour: 18, start_time_minute: null,
};
const a = { id: 'a', display_name: 'Ana', avatar_url: null };
const b = { id: 'b', display_name: 'Ben', avatar_url: 'couples/c1/avatars/b_1.jpg' };

test('reads the couple from the signed-in side and keeps the start date as written', async () => {
  const { repo, fetch } = repository([
    ['onboarded_couple_id&id=eq.a', { couple_id: 'c1', onboarded_couple_id: 'c1' }],
    ['couples?', couple],
    ['couple_id=eq.c1', [b, a]],
  ]);
  expect(await repo.getMine('a')).toEqual({
    id: 'c1', status: 'active', title: 'Us', startDate: { date: '2024-02-14', hour: 18, minute: 0 },
    isSetUp: true,
    me: { id: 'a', name: 'Ana', avatarRef: null },
    partner: { id: 'b', name: 'Ben', avatarRef: 'couples/c1/avatars/b_1.jpg' },
  });
  for (const [url] of fetch.mock.calls) expect(String(url)).not.toMatch(/recovery|select=\*/);
});

test('no couple is null, and no partner yet is null', async () => {
  expect(await repository([['users?', { couple_id: null, onboarded_couple_id: null }]]).repo.getMine('a')).toBeNull();
  const { repo } = repository([
    ['id=eq.a', { couple_id: 'c1', onboarded_couple_id: 'an-earlier-couple' }],
    ['couples?', { ...couple, status: 'waiting', start_date: null }],
    ['couple_id=eq.c1', [a]],
  ]);
  expect(await repo.getMine('a')).toMatchObject({ status: 'waiting', startDate: null, isSetUp: false, partner: null });
});

test('a refused read is a typed error', async () => {
  const { repo } = repository([['users?', { code: '42501', message: 'permission denied' }, 403]]);
  await expect(repo.getMine('a')).rejects.toMatchObject({ kind: 'forbidden', code: '42501' });
});

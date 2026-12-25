import { createClient } from '@supabase/supabase-js';
import { expect, test } from 'vitest';
import { SupabaseMemoryRepository } from './supabase-memory-repository';

const row = {
  id: 'm1', title: 'Beach', description: null, location: '', date: '2026-03-01T08:00:00.123456+00:00', mood: null,
  photo_urls: [], network_image_url: null, is_pinned: null, created_by: null, comments: [], version: 3,
};
/** Answers each request in turn and keeps what was asked. */
function repository(...answers: unknown[]) {
  const asked: { url: URL; method: string; body: Record<string, unknown> }[] = [];
  const fetch = async (url: string | URL | Request, init?: RequestInit) => {
    asked.push({ url: new URL(String(url)), method: init?.method ?? 'GET', body: JSON.parse(String(init?.body ?? '{}')) });
    return Response.json(answers.shift());
  };
  return { asked, memories: new SupabaseMemoryRepository(createClient('http://db.test', 'k', { global: { fetch } })) };
}

test('old rows read as the phone reads them', async () => {
  const { memories } = repository([{ ...row, network_image_url: 'couples/c/timeline/old.jpg' }]);
  const { memories: [memory], next } = await memories.list('c', { limit: 2 });
  expect(memory).toMatchObject({ description: '', location: null, mood: '😍', isPinned: false, photoRefs: ['couples/c/timeline/old.jpg'] });
  expect(next).toBeNull();
});

test('one unreadable note hides neither the memory nor the other notes', async () => {
  const good = { id: 'n1', authorName: 'Ana', content: 'hi', date: '2026-03-01T10:00:00.000' };
  for (const comments of [[{ id: 'n0', date: 'soon' }, null, good], JSON.stringify([good])]) {
    const { memories } = repository({ ...row, comments });
    expect((await memories.get('m1'))?.comments).toEqual([
      { id: 'n1', authorId: null, authorName: 'Ana', content: 'hi', date: new Date(2026, 2, 1, 10), isPinned: false },
    ]);
  }
  expect((await repository({ ...row, comments: 'not json' }).memories.get('m1'))?.comments).toEqual([]);
});

test('the next page starts after the last row, to the microsecond', async () => {
  const { memories, asked } = repository([row], []);
  const { next } = await memories.list('c', { limit: 1 });
  await memories.list('c', { limit: 1, after: next! });
  expect(asked[1]!.url.searchParams.get('or')).toBe(`(date.lt."${row.date}",and(date.eq."${row.date}",id.lt.m1))`);
});

test("an edit hands back the phone's own columns and names its version", async () => {
  const { memories, asked } = repository({ image_path: '/data/local.jpg', is_image_card: true, network_image_url: 'a' }, { success: true, version: 4 });
  await memories.update('m1', 3, { title: 'T', description: 'D', location: null, date: new Date(0), mood: '🏠', photoRefs: ['a', 'b'] });
  expect(asked[1]!.body).toMatchObject({ p_expected_version: 3, p_image_path: '/data/local.jpg', p_is_image_card: true, p_network_image_url: 'a', p_photo_urls: ['a', 'b'] });
});

test("a new cover replaces the phone's local copy of the old one", async () => {
  const { memories, asked } = repository({ image_path: '/data/local.jpg', is_image_card: false, network_image_url: 'a' }, { success: true, version: 4 });
  await memories.update('m1', 3, { title: 'T', description: 'D', location: null, date: new Date(0), mood: '🏠', photoRefs: ['b'] });
  expect(asked[1]!.body).toMatchObject({ p_image_path: null, p_is_image_card: true, p_network_image_url: 'b' });
});

test('a stale edit is a conflict', async () => {
  const { memories } = repository({ image_path: null, is_image_card: false, network_image_url: null }, { success: false, error_code: 'conflict', version: 9 });
  await expect(memories.update('m1', 3, { title: 'T', description: '', location: null, date: new Date(0), mood: '🏠', photoRefs: [] })).rejects.toMatchObject({ kind: 'conflict' });
});

test('deleting what is already gone succeeds; a refused delete does not', async () => {
  await expect(repository([], null).memories.delete('m1')).resolves.toBeUndefined();
  await expect(repository([], row).memories.delete('m1')).rejects.toMatchObject({ kind: 'forbidden' });
});

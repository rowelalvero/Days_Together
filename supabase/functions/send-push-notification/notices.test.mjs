import test from 'node:test';
import assert from 'node:assert/strict';
import { LEGACY_BY_FEATURE, NOTICES, resolveNotification } from './notices.ts';

test('a named notice gets its catalog text, never the request text', () => {
  const r = resolveNotification({
    notice: 'memoryNote',
    title: 'Sam commented',
    body: 'i miss you so much',
    item_id: '3f2b8c1e-9a4d-4e6f-8b7a-1c2d3e4f5a6b',
    data: { body: 'leak' },
  });
  assert.equal(r.ok, true);
  assert.deepEqual(r.notice, NOTICES.memoryNote);
  assert.equal(r.itemId, '3f2b8c1e-9a4d-4e6f-8b7a-1c2d3e4f5a6b');
  assert.ok(!JSON.stringify(r).includes('miss you'));
});

test("an older build's request gets its feature's generic text", () => {
  const r = resolveNotification({
    feature: 'bucket_list',
    title: 'New Bucket List Idea',
    body: '❤️ Your partner added a new bucket list idea:\n"Propose in Kyoto"',
  });
  assert.equal(r.ok, true);
  assert.deepEqual(r.notice, LEGACY_BY_FEATURE.bucket_list);
  assert.ok(!JSON.stringify(r).includes('Kyoto'));
});

test('unknown notices and features are refused', () => {
  assert.equal(resolveNotification({ notice: 'freeText' }).ok, false);
  assert.equal(resolveNotification({ notice: 'toString' }).ok, false);
  assert.equal(resolveNotification({ notice: '__proto__' }).ok, false);
  assert.equal(resolveNotification({ feature: 'vault' }).ok, false);
  assert.equal(resolveNotification({ title: 'hi', body: 'there' }).ok, false);
  assert.equal(resolveNotification(null).ok, false);
  assert.equal(resolveNotification([]).ok, false);
});

test('item_id must be a short id', () => {
  assert.equal(resolveNotification({ notice: 'memoryAdded', item_id: 'a'.repeat(65) }).ok, false);
  assert.equal(resolveNotification({ notice: 'memoryAdded', item_id: 'has space' }).ok, false);
  assert.equal(resolveNotification({ notice: 'memoryAdded', item_id: 42 }).ok, false);
  assert.equal(resolveNotification({ notice: 'memoryAdded', item_id: '' }).itemId, null);
});

test('no catalog text quotes anything', () => {
  for (const n of [...Object.values(NOTICES), ...Object.values(LEGACY_BY_FEATURE)]) {
    assert.ok(!n.body.includes('"') && !n.body.includes(':'), n.body);
    assert.ok(n.title.trim() && n.body.trim());
  }
});

import { expect, test } from 'vitest';
import { requireChanged, unwrap, unwrapRpc } from './result';

const ok = (data: unknown) => ({ data, error: null, status: 200 });

test('an answer passes through and an error becomes an AppError', () => {
  expect(unwrap(ok([1]))).toEqual([1]);
  expect(() => unwrap({ data: null, error: { code: '42501' }, status: 403 })).toThrow(expect.objectContaining({ kind: 'forbidden' }));
});

test('an RPC that says no is a failure, whatever its HTTP status', () => {
  expect(unwrapRpc(ok({ success: true, version: 2 }))).toEqual({ success: true, version: 2 });
  expect(() => unwrapRpc(ok({ success: false, error_code: 'conflict' }))).toThrow(expect.objectContaining({ kind: 'conflict' }));
  expect(() => unwrapRpc(ok(null))).toThrow(expect.objectContaining({ kind: 'unexpected' }));
});

test('a write that touched no row is not a success', () => {
  expect(() => requireChanged(ok([{ id: '1' }]))).not.toThrow();
  expect(() => requireChanged(ok([]))).toThrow(expect.objectContaining({ kind: 'not-found' }));
});

import { AppError, toAppError } from '@/core/errors/app-error';

interface Result {
  data: unknown;
  error: unknown;
  status: number;
}

/** The rows, or the failure as an AppError. */
export function unwrap({ data, error, status }: Result): unknown {
  if (error) throw toAppError(error, status);
  return data;
}

/** For this project's RPCs that answer `{ success, error_code }`. */
export function unwrapRpc(result: Result): unknown {
  const answer = unwrap(result) as { success?: boolean; error_code?: string } | null;
  if (answer?.success !== true) throw toAppError({ code: answer?.error_code });
  return answer;
}

/** RLS drops rows a user may not change without an error, so look at what came back. */
export function requireChanged(result: Result): void {
  const rows = unwrap(result);
  if (!Array.isArray(rows) || rows.length === 0) throw new AppError('not-found');
}

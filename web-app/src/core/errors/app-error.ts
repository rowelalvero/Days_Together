export type AppErrorKind =
  | 'offline'
  | 'signed-out'
  | 'forbidden'
  | 'not-found'
  | 'conflict'
  | 'rate-limited'
  | 'invalid'
  | 'unexpected';

/** The only error type that leaves infrastructure/. */
export class AppError extends Error {
  override readonly name = 'AppError';

  constructor(
    readonly kind: AppErrorKind,
    /** The server's error code, safe to log. */
    readonly code?: string,
    options?: ErrorOptions,
  ) {
    super(code ? `${kind} (${code})` : kind, options);
  }
}

const byCode: Record<string, AppErrorKind> = {
  // Raised by this project's own triggers and RPCs.
  RL429: 'rate-limited',
  conflict: 'conflict',
  not_found: 'not-found',
  // Postgres.
  '42501': 'forbidden',
  '23514': 'invalid',
  '23502': 'invalid',
  '22P02': 'invalid',
  '23505': 'conflict',
  // PostgREST: no single row; expired or invalid token.
  PGRST116: 'not-found',
  PGRST301: 'signed-out',
  PGRST303: 'signed-out',
  // Supabase Auth.
  over_request_rate_limit: 'rate-limited',
  over_email_send_rate_limit: 'rate-limited',
  bad_jwt: 'signed-out',
  user_not_found: 'signed-out',
  session_not_found: 'signed-out',
  session_expired: 'signed-out',
  invalid_credentials: 'invalid',
  weak_password: 'invalid',
  same_password: 'invalid',
};

const byStatus: Record<number, AppErrorKind> = {
  401: 'signed-out',
  403: 'forbidden',
  404: 'not-found',
  429: 'rate-limited',
};

/** Maps whatever Supabase, fetch or an RPC's `error_code` gave to one type. */
export function toAppError(cause: unknown, httpStatus?: number): AppError {
  if (cause instanceof AppError) return cause;
  const e = (typeof cause === 'object' && cause !== null ? cause : {}) as Record<string, unknown>;
  const code = typeof e.code === 'string' && e.code ? e.code : undefined;
  const status = typeof e.status === 'number' ? e.status : httpStatus;

  // supabase-js reports a request that never got an answer as status 0.
  const kind =
    (code && byCode[code]) ||
    (status === 0 || e.name === 'AuthRetryableFetchError' || e.name === 'StorageUnknownError' ? 'offline' : undefined) ||
    (status && byStatus[status]) ||
    'unexpected';
  return new AppError(kind, code, { cause });
}

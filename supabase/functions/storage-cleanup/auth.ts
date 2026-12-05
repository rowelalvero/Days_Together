// Who may run storage-cleanup: the project's service-role key, or the cron
// token pg_cron presents (checked by the database, where it lives in Vault;
// see migration 20261206090000).

/** The bearer token from an Authorization header, or null. */
export function bearerToken(header: string | null): string | null {
  return header?.match(/^Bearer\s+(\S+)\s*$/i)?.[1] ?? null;
}

/** Compares two strings in time independent of where they differ. */
export function timingSafeEqual(a: string, b: string): boolean {
  const enc = new TextEncoder();
  const x = enc.encode(a);
  const y = enc.encode(b);
  let diff = x.length ^ y.length;
  for (let i = 0; i < Math.max(x.length, y.length); i++) {
    diff |= (x[i] ?? 0) ^ (y[i] ?? 0);
  }
  return diff === 0;
}

/**
 * Whether [token] may run the cleanup. [isCronToken] asks the database; it
 * is only consulted when the token is not the service-role key, and a
 * failure to ask counts as no.
 */
export async function isAuthorized(
  token: string | null,
  serviceRoleKey: string | undefined,
  isCronToken: (token: string) => Promise<boolean>,
): Promise<boolean> {
  if (!token) return false;
  if (serviceRoleKey && timingSafeEqual(token, serviceRoleKey)) return true;
  try {
    return (await isCronToken(token)) === true;
  } catch {
    return false;
  }
}

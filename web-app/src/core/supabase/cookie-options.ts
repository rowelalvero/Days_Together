/** HTTPS only wherever the site is served over HTTPS. `protocol` may be a proxy's list. */
export const sessionCookieOptions = (protocol: string | null | undefined) => ({
  secure: protocol?.startsWith('https') ?? false,
});

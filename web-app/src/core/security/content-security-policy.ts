/**
 * The session cookies must be readable by scripts (Realtime needs the token),
 * so no foreign script may ever run: scripts need this response's nonce.
 */
export function contentSecurityPolicy(options: { nonce: string; supabaseUrl: string; isDev: boolean }): string {
  const { nonce, isDev } = options;
  const supabase = new URL(options.supabaseUrl).origin;
  return [
    "default-src 'self'",
    `script-src 'self' 'nonce-${nonce}' 'strict-dynamic'${isDev ? " 'unsafe-eval'" : ''}`,
    // The dev server injects styles without a nonce.
    `style-src 'self' ${isDev ? "'unsafe-inline'" : `'nonce-${nonce}'`}`,
    // blob: photos are decrypted in the browser.
    "img-src 'self' blob: data:",
    "font-src 'self'",
    `connect-src 'self' ${supabase} ${supabase.replace(/^http/, 'ws')}${isDev ? ' ws:' : ''}`,
    "object-src 'none'",
    "base-uri 'self'",
    "form-action 'self'",
    "frame-ancestors 'none'",
  ].join('; ');
}

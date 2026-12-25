/**
 * The stylesheet Sonner injects when it loads. It can't carry a nonce, so this
 * exact text is allowed. The test prints the new hash after an upgrade. The
 * second is the empty string: Sonner adds the tag first and fills it after.
 */
const sonnerStyles = "'sha256-StEaX+se6YS7pqjzrzMIA0KaX9zF/8zAhvQXZAe5epY=' 'sha256-47DEQpj8HBSa+/TImW+5JCeuQeRkm5NMpJWZG3hSuFU='";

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
    `style-src 'self' ${isDev ? "'unsafe-inline'" : `'nonce-${nonce}' ${sonnerStyles}`}`,
    // blob: photos are decrypted in the browser.
    "img-src 'self' blob: data:",
    "font-src 'self'",
    `connect-src 'self' ${supabase} ${supabase.replace(/^http/, 'ws')}${isDev ? ' ws:' : ''}`,
    // The key opener: its own file, never a script made up on the page.
    "worker-src 'self'",
    "object-src 'none'",
    "base-uri 'self'",
    "form-action 'self'",
    "frame-ancestors 'none'",
  ].join('; ');
}

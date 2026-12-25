import { NextResponse, type NextRequest } from 'next/server';
import { loadPublicConfig } from '@/core/configuration/public-config';
import { contentSecurityPolicy } from '@/core/security/content-security-policy';

export function proxy(request: NextRequest) {
  const nonce = Buffer.from(crypto.randomUUID()).toString('base64');
  const policy = contentSecurityPolicy({
    nonce,
    supabaseUrl: loadPublicConfig().supabaseUrl,
    isDev: process.env.NODE_ENV === 'development',
  });
  // Next reads the nonce from the request's copy and puts it on its scripts.
  const headers = new Headers(request.headers);
  headers.set('Content-Security-Policy', policy);
  headers.set('x-nonce', nonce);
  const response = NextResponse.next({ request: { headers } });
  response.headers.set('Content-Security-Policy', policy);
  return response;
}

export const config = { matcher: '/((?!api/|_next/static|_next/image|favicon.ico).*)' };

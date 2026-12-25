import { NextResponse, type NextRequest } from 'next/server';
import { loadPublicConfig } from '@/core/configuration/public-config';
import { contentSecurityPolicy } from '@/core/security/content-security-policy';
import { refreshSession } from '@/core/supabase/refresh-session';

export async function proxy(request: NextRequest) {
  const publicConfig = loadPublicConfig();
  const nonce = Buffer.from(crypto.randomUUID()).toString('base64');
  const policy = contentSecurityPolicy({
    nonce,
    supabaseUrl: publicConfig.supabaseUrl,
    isDev: process.env.NODE_ENV === 'development',
  });
  // First: it updates the request's cookies, which the copy below takes along.
  const carrySession = await refreshSession(request, publicConfig);
  // Next reads the nonce from the request's copy and puts it on its scripts.
  const headers = new Headers(request.headers);
  headers.set('Content-Security-Policy', policy);
  headers.set('x-nonce', nonce);
  const response = NextResponse.next({ request: { headers } });
  response.headers.set('Content-Security-Policy', policy);
  carrySession(response);
  return response;
}

export const config = { matcher: '/((?!api/|_next/static|_next/image|favicon.ico).*)' };

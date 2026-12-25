import { cookies } from 'next/headers';
import { redirect } from 'next/navigation';
import type { NextRequest } from 'next/server';
import { getServerContainer } from '@/core/di/server-container';
import { toAppError } from '@/core/errors/app-error';
import { log } from '@/core/logging/logger';
import { recoveryCookie } from '@/core/session/start-over';

/** Where a reset email's link lands. An old link arrives with no code. */
export async function GET(request: NextRequest) {
  const code = request.nextUrl.searchParams.get('code');
  if (!code || !(await open(code))) redirect('/forgot-password?link=refused');
  (await cookies()).set(recoveryCookie, '1', { path: '/', sameSite: 'lax' });
  redirect('/reset-password');
}

async function open(code: string): Promise<boolean> {
  try {
    await (await getServerContainer()).auth.openPasswordReset(code);
    return true;
  } catch (error) {
    const { kind, code } = toAppError(error);
    log('warn', 'auth.reset_link_refused', { kind, code });
    return false;
  }
}

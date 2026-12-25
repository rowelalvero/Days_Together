import type { NextRequest } from 'next/server';
import { getServerContainer } from '@/core/di/server-container';
import { toAppError } from '@/core/errors/app-error';
import { withDeadline } from '@/core/errors/deadline';
import { log } from '@/core/logging/logger';
import { partnerNotices } from '@/core/notifications/partner-notifier';
import { z } from '@/core/validation';

const body = z.object({ notice: z.enum(partnerNotices), itemId: z.uuid().optional() });

/**
 * Passes a notice to the push function with the caller's own session; that
 * function checks who they are, limits the rate and picks the text. The body
 * must be JSON, which a form on another site can't send.
 */
export async function POST(request: NextRequest) {
  if (!request.headers.get('content-type')?.startsWith('application/json')) return new Response(null, { status: 415 });
  const parsed = body.safeParse(await request.json().catch(() => null));
  if (!parsed.success) return new Response(null, { status: 400 });
  try {
    await withDeadline((await getServerContainer()).notices.notify(parsed.data.notice, parsed.data.itemId));
  } catch (error) {
    const { kind, code } = toAppError(error);
    log('warn', 'push.not_sent', { kind, code });
  }
  // Best effort: the page has nothing to do about a push that wasn't sent.
  return new Response(null, { status: 204 });
}

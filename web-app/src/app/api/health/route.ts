import { loadPublicConfig } from '@/core/configuration/public-config';
import { log } from '@/core/logging/logger';

export const dynamic = 'force-dynamic';

/** For the container's health check: running, and configured. */
export function GET() {
  try {
    loadPublicConfig();
    return Response.json({ status: 'ok' });
  } catch {
    log('error', 'health.bad_configuration');
    return Response.json({ status: 'misconfigured' }, { status: 503 });
  }
}

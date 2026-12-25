import 'server-only';
import { cache } from 'react';
import { loadPublicConfig } from '@/core/configuration/public-config';
import { EdgePartnerNotifier } from '@/core/notifications/edge-partner-notifier';
import { createServerSupabase } from '@/core/supabase/server-client';
import { createContainer } from './container';

/** `cache` lasts for one request, so no user's client can serve another. */
export const getServerContainer = cache(async () => {
  const supabase = await createServerSupabase(loadPublicConfig());
  return createContainer({ supabase, notices: new EdgePartnerNotifier(supabase) });
});

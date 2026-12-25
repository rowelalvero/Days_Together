import 'server-only';
import { cache } from 'react';
import { loadPublicConfig } from '@/core/configuration/public-config';
import { createServerSupabase } from '@/core/supabase/server-client';
import { createContainer } from './container';

/** `cache` lasts for one request, so no user's client can serve another. */
export const getServerContainer = cache(async () =>
  createContainer({ supabase: await createServerSupabase(loadPublicConfig()) }),
);

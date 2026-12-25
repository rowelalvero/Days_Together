import type { SupabaseClient } from '@supabase/supabase-js';
import type { AuthGateway } from '@/modules/authentication';
import { SupabaseAuthGateway } from '@/modules/authentication/infrastructure/supabase-auth-gateway';
import type { WorkspaceRepository } from '@/modules/workspace';
import { SupabaseWorkspaceRepository } from '@/modules/workspace/infrastructure/supabase-workspace-repository';

/** What the app can reach, by interface. Tests supply their own. */
export interface Container {
  auth: AuthGateway;
  workspace: WorkspaceRepository;
}

/**
 * The composition root: the only place that picks implementations. Pure, so
 * the caller decides the lifetime: one per request on the server, one per
 * signed-in session in the browser.
 */
export function createContainer({ supabase }: { supabase: SupabaseClient }): Container {
  return {
    auth: new SupabaseAuthGateway(supabase),
    workspace: new SupabaseWorkspaceRepository(supabase),
  };
}

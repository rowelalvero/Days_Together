import { isAuthSessionMissingError, type SupabaseClient } from '@supabase/supabase-js';
import { toAppError } from '@/core/errors/app-error';
import type { AuthGateway, AuthUser } from '../domain/auth-gateway';

export class SupabaseAuthGateway implements AuthGateway {
  constructor(private readonly supabase: SupabaseClient) {}

  async currentUser(): Promise<AuthUser | null> {
    const { data, error } = await this.supabase.auth.getUser();
    if (error) {
      if (isAuthSessionMissingError(error)) return null;
      const appError = toAppError(error);
      if (appError.kind === 'signed-out') return null;
      throw appError;
    }
    return { id: data.user.id, email: data.user.email ?? null };
  }

  async signOut(): Promise<void> {
    // supabase-js defaults to 'global', which would sign the phone out too.
    const { error } = await this.supabase.auth.signOut({ scope: 'local' });
    if (error) throw toAppError(error);
  }
}

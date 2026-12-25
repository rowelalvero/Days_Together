import { isAuthSessionMissingError, isAuthWeakPasswordError, type SupabaseClient } from '@supabase/supabase-js';
import { AppError, toAppError } from '@/core/errors/app-error';
import type { AuthGateway, AuthUser } from '../domain/auth-gateway';

export class SupabaseAuthGateway implements AuthGateway {
  /** This page is signing itself out, and leaves once the server knows. */
  private signingOut = false;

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

  async signIn(email: string, password: string): Promise<void> {
    const { error } = await this.supabase.auth.signInWithPassword({ email, password });
    if (error) throw toAppError(error);
  }

  async sendPasswordReset(email: string, returnTo: string): Promise<void> {
    const { error } = await this.supabase.auth.resetPasswordForEmail(email, { redirectTo: returnTo });
    if (error) throw toAppError(error);
  }

  async openPasswordReset(code: string): Promise<void> {
    const { error } = await this.supabase.auth.exchangeCodeForSession(code);
    if (error) throw toAppError(error);
  }

  async setNewPassword(password: string): Promise<void> {
    const { error } = await this.supabase.auth.updateUser({ password });
    if (!error) return;
    // The server also refuses passwords seen in data breaches.
    if (isAuthWeakPasswordError(error) && error.reasons.includes('pwned')) {
      throw new AppError('invalid', 'pwned_password', { cause: error });
    }
    throw toAppError(error);
  }

  async signOut(): Promise<void> {
    // The library reports the sign-out before it tells the server. Leaving the
    // page then would cancel that request and keep the session valid there.
    this.signingOut = true;
    // supabase-js defaults to 'global', which would sign the phone out too.
    const { error } = await this.supabase.auth.signOut({ scope: 'local' });
    if (error) throw toAppError(error);
  }

  onUserChange(listener: (userId: string | null) => void): () => void {
    const { data } = this.supabase.auth.onAuthStateChange((event, session) => {
      // Read before the session is, so it may say null while someone is signed in.
      if (event !== 'INITIAL_SESSION' && !this.signingOut) listener(session?.user.id ?? null);
    });
    return () => data.subscription.unsubscribe();
  }
}

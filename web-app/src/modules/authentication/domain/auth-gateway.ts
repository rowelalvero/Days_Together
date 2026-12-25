export interface AuthUser {
  id: string;
  email: string | null;
}

export interface AuthGateway {
  /** Asks the server; a cookie alone proves nothing. Null when signed out. */
  currentUser(): Promise<AuthUser | null>;
  signIn(email: string, password: string): Promise<void>;
  /** Succeeds whether or not the account exists. The link opens `returnTo`, in this browser only. */
  sendPasswordReset(email: string, returnTo: string): Promise<void>;
  /** Signs in with the code a reset link brought back. */
  openPasswordReset(code: string): Promise<void>;
  /** Also ends the user's sessions on every other device. */
  setNewPassword(password: string): Promise<void>;
  /** Ends this browser's session only; the phone stays signed in. */
  signOut(): Promise<void>;
  /** Reports the user's id after each change, in any tab; null once signed out. Not this page's own signOut. Returns the way to stop. */
  onUserChange(listener: (userId: string | null) => void): () => void;
}

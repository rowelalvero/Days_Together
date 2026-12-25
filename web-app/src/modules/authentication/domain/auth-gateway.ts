export interface AuthUser {
  id: string;
  email: string | null;
}

export interface AuthGateway {
  /** Asks the server; a cookie alone proves nothing. Null when signed out. */
  currentUser(): Promise<AuthUser | null>;
  /** Ends this browser's session only; the phone stays signed in. */
  signOut(): Promise<void>;
}

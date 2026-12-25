/** Set by a reset link; keeps the user at /reset-password until they choose one. */
export const recoveryCookie = 'password-recovery';

/** Loads the page in full, so nothing of the last session stays in memory. */
export function startOver(path: string): void {
  document.cookie = `${recoveryCookie}=; path=/; max-age=0`;
  window.location.assign(path);
}

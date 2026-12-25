/** Set by a reset link; keeps the user at /reset-password until they choose one. */
export const recoveryCookie = 'password-recovery';

/** Everything a session keeps on this device, besides its cookies. */
export const deviceDatabase = 'days-together';

/** Loads the page in full, so nothing of the last session stays in memory. */
export function startOver(path: string): void {
  document.cookie = `${recoveryCookie}=; path=/; max-age=0`;
  window.indexedDB?.deleteDatabase(deviceDatabase);
  window.location.assign(path);
}

import { AppError, type AppErrorKind } from './app-error';

const messages: Record<AppErrorKind, string> = {
  offline: "Can't reach the server. Check your connection and try again.",
  'signed-out': 'Your session has ended. Sign in again to continue.',
  forbidden: "You can't change this.",
  'not-found': 'This is no longer here. It may have been deleted.',
  conflict: 'This changed on another device. Reload to see the latest version.',
  'rate-limited': "That's a lot in a short time. Wait a minute and try again.",
  invalid: "The server didn't accept that. Check what you entered.",
  unexpected: 'Something went wrong. Please try again.',
};

export function errorMessage(error: unknown): string {
  return messages[error instanceof AppError ? error.kind : 'unexpected'];
}

import { AppError } from '@/core/errors/app-error';

/** The phone's `authErrorMessage`, for what these screens can meet. */
export function authErrorMessage(error: unknown): string {
  if (error instanceof AppError) {
    switch (error.code) {
      case 'invalid_credentials':
        return "That email and password don't match. Please try again.";
      case 'email_not_confirmed':
        return 'Please confirm your email first. Check your inbox for the link.';
      case 'pwned_password':
        return 'That password has appeared in a data breach. Please choose a different one.';
      case 'weak_password':
        return 'Please choose a stronger password: at least 8 characters.';
      case 'same_password':
        return "That's your current password. Please choose a new one.";
    }
    switch (error.kind) {
      case 'offline':
        return "Can't reach the server. Check your connection and try again.";
      case 'rate-limited':
        return 'Too many attempts. Please wait a moment and try again.';
      case 'signed-out':
        return 'Your session has ended. Ask for a new link to continue.';
    }
  }
  return 'Something went wrong. Please try again.';
}

import { AppError } from './app-error';

/**
 * Gives up as `offline`. The Supabase client retries a session renewal for
 * 30 seconds, which is right in a tab and far too long for a page to wait.
 */
export async function withDeadline<T>(work: Promise<T>, ms = 5000): Promise<T> {
  let timer: ReturnType<typeof setTimeout> | undefined;
  const late = new Promise<never>((_, reject) => {
    timer = setTimeout(() => reject(new AppError('offline', 'deadline')), ms);
  });
  try {
    return await Promise.race([work, late]);
  } finally {
    clearTimeout(timer);
  }
}

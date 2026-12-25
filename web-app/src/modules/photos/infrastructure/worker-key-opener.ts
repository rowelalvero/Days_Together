import { AppError } from '@/core/errors/app-error';
import type { SealedKey } from '../domain/encryption';
import type { PhotoKeyOpener } from '../domain/photo';
import type { Answer } from './key-opener.worker';

/**
 * Opens the backup in a worker, for two reasons. Argon2id would freeze the
 * page. And it needs WebAssembly, which the page's own policy forbids: a
 * worker has a policy of its own, so the page's can stay as strict as it is.
 */
export class WorkerKeyOpener implements PhotoKeyOpener {
  async open(sealed: SealedKey): Promise<CryptoKey | null> {
    const worker = new Worker(new URL('./key-opener.worker.ts', import.meta.url), { type: 'module' });
    try {
      const answer = await new Promise<Answer>((resolve, reject) => {
        worker.onmessage = (event) => resolve(event.data);
        worker.onerror = (event) => reject(new AppError('unexpected', 'KEY_WORKER', { cause: event.message }));
        worker.postMessage(sealed);
      });
      if ('failure' in answer) throw new AppError('unexpected', 'KEY_WORKER', { cause: answer.failure });
      return answer.key;
    } finally {
      worker.terminate();
    }
  }
}

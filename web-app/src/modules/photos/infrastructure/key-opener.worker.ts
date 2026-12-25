import { argon2id } from 'hash-wasm';
import { argonCost, openKeyBackup, type SealedKey } from '../domain/encryption';

/** `key` is null when the code is wrong; no answer inside means it couldn't be tried. */
export type Answer = { key: CryptoKey | null } | { failure: string };

addEventListener('message', async ({ data }: MessageEvent<SealedKey>) => {
  let answer: Answer;
  try {
    answer = {
      key: await openKeyBackup(data, async (password, salt) => new Uint8Array(await argon2id({ password, salt, ...argonCost, outputType: 'binary' }))),
    };
  } catch (error) {
    answer = { failure: String(error) };
  }
  postMessage(answer);
});

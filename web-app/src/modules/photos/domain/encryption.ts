// The phone's formats: lib/core/security/photo_encryption_service.dart and
// couple_key_backup.dart. Checked against bytes those classes made.
const nonceLength = 12;
const tagLength = 16;

/** A photo is stored as nonce, ciphertext, tag. */
export async function encryptPhoto(key: CryptoKey, photo: Uint8Array<ArrayBuffer>): Promise<Uint8Array<ArrayBuffer>> {
  const iv = crypto.getRandomValues(new Uint8Array(nonceLength));
  const sealed = await crypto.subtle.encrypt({ name: 'AES-GCM', iv }, key, photo);
  const out = new Uint8Array(nonceLength + sealed.byteLength);
  out.set(iv);
  out.set(new Uint8Array(sealed), nonceLength);
  return out;
}

/** Rejects bytes that don't authenticate. Never show them: anyone who can write to storage could have put them there. */
export async function decryptPhoto(key: CryptoKey, stored: Uint8Array<ArrayBuffer>): Promise<Uint8Array<ArrayBuffer>> {
  const iv = stored.subarray(0, nonceLength);
  return new Uint8Array(await crypto.subtle.decrypt({ name: 'AES-GCM', iv }, key, stored.subarray(nonceLength)));
}

/** The secret half of `LOOKUP-XXXX-XXXX-XXXX-XXXX`, or null when it isn't shaped like one. */
export function secretOf(recoveryCode: string): string | null {
  const [lookup, ...groups] = recoveryCode.trim().toUpperCase().split('-');
  const secret = groups.join('');
  return /^[A-Z0-9]+$/.test(lookup!) && /^[A-Z0-9]{16}$/.test(secret) ? secret : null;
}

export interface SealedKey {
  backup: string;
  recoveryCode: string;
  coupleId: string;
}

/** Fixed for version 1: reading the cost from the backup would let whoever stored it choose one. */
export const argonCost = { memorySize: 19456, iterations: 2, parallelism: 1, hashLength: 32 } as const;
export type DeriveKey = (secret: string, salt: Uint8Array) => Promise<Uint8Array<ArrayBuffer>>;

const fromBase64 = (value: unknown) => Uint8Array.from(atob(String(value)), (c) => c.charCodeAt(0));

function read(backup: string) {
  try {
    const { v, kdf, m, t, p, salt, nonce, ct, mac } = JSON.parse(backup);
    if (v !== 1 || kdf !== 'argon2id' || m !== argonCost.memorySize || t !== argonCost.iterations || p !== argonCost.parallelism) return null;
    const box = { salt: fromBase64(salt), nonce: fromBase64(nonce), sealed: Uint8Array.from([...fromBase64(ct), ...fromBase64(mac)]) };
    return box.sealed.length === argonCost.hashLength + tagLength ? box : null;
  } catch {
    return null;
  }
}

/** Null for a wrong or outdated code, another couple's backup, or an altered one. */
export async function openKeyBackup({ backup, recoveryCode, coupleId }: SealedKey, derive: DeriveKey): Promise<CryptoKey | null> {
  const secret = secretOf(recoveryCode);
  const box = read(backup);
  if (!secret || !box) return null;
  const wrapping = await crypto.subtle.importKey('raw', await derive(secret, box.salt), 'AES-GCM', false, ['unwrapKey']);
  const additionalData = new TextEncoder().encode(`days-together/couple-key-backup/v1|${coupleId}`);
  try {
    // Not extractable: no script can read the key, only use it.
    return await crypto.subtle.unwrapKey('raw', box.sealed, wrapping, { name: 'AES-GCM', iv: box.nonce, additionalData }, 'AES-GCM', false, ['encrypt', 'decrypt']);
  } catch {
    return null;
  }
}

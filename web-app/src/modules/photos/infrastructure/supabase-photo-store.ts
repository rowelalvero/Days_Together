import type { SupabaseClient } from '@supabase/supabase-js';
import { toAppError } from '@/core/errors/app-error';
import { unwrap } from '@/core/supabase/result';
import { z } from '@/core/validation';
import type { PhotoBucket, PhotoKeyBackupSource, PhotoStore } from '../domain/photo';

export class SupabasePhotoStore implements PhotoStore, PhotoKeyBackupSource {
  constructor(private readonly supabase: SupabaseClient) {}

  async download(bucket: PhotoBucket, path: string): Promise<Uint8Array<ArrayBuffer>> {
    const { data, error } = await this.supabase.storage.from(bucket).download(path);
    if (error) throw toAppError(error);
    return new Uint8Array(await data.arrayBuffer());
  }

  async upload(bucket: PhotoBucket, path: string, encrypted: Uint8Array<ArrayBuffer>): Promise<void> {
    const { error } = await this.supabase.storage.from(bucket).upload(path, encrypted, { contentType: 'application/octet-stream' });
    if (error) throw toAppError(error);
  }

  async getSealedBackup(): Promise<string | null> {
    return z.string().nullable().parse(unwrap(await this.supabase.rpc('get_couple_key_backup')));
  }
}

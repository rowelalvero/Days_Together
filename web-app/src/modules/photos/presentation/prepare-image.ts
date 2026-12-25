import { AppError } from '@/core/errors/app-error';

/**
 * A JPEG no larger than `size` each way, as the phone's picker makes. Drawing
 * it anew also drops what cameras add, such as where it was taken.
 */
export async function prepareImage(file: Blob, size: number): Promise<Blob> {
  const image = await createImageBitmap(file).catch((cause) => {
    throw new AppError('invalid', 'NOT_AN_IMAGE', { cause });
  });
  const scale = Math.min(1, size / Math.max(image.width, image.height));
  const canvas = document.createElement('canvas');
  canvas.width = Math.max(1, Math.round(image.width * scale));
  canvas.height = Math.max(1, Math.round(image.height * scale));
  const context = canvas.getContext('2d')!;
  // JPEG has no transparency; without this it turns black.
  context.fillStyle = '#fff';
  context.fillRect(0, 0, canvas.width, canvas.height);
  context.imageSmoothingQuality = 'high';
  context.drawImage(image, 0, 0, canvas.width, canvas.height);
  image.close();
  const jpeg = await new Promise<Blob | null>((done) => canvas.toBlob(done, 'image/jpeg', 0.85));
  if (!jpeg) throw new AppError('invalid', 'NOT_AN_IMAGE');
  return jpeg;
}

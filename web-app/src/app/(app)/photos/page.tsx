import type { Metadata } from 'next';
import { requireStage } from '@/core/session/session';
import { PhotoGallery } from '@/modules/memories';
import { PageHeader } from '@/shared/components/page-header';

export const metadata: Metadata = { title: 'Photos' };

export default async function PhotosPage() {
  const { workspace } = await requireStage('ready');
  return (
    <>
      <PageHeader title="Photos" />
      <PhotoGallery coupleId={workspace.id} />
    </>
  );
}

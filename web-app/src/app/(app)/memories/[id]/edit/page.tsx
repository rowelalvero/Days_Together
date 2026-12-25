import type { Metadata } from 'next';
import { notFound } from 'next/navigation';
import { requireStage } from '@/core/session/session';
import { z } from '@/core/validation';
import { EditMemory } from '@/modules/memories';
import { PageHeader } from '@/shared/components/page-header';

export const metadata: Metadata = { title: 'Edit memory' };

export default async function EditMemoryPage({ params }: PageProps<'/memories/[id]/edit'>) {
  const { user } = await requireStage('ready');
  const { id } = await params;
  if (!z.guid().safeParse(id).success) notFound();
  return (
    <>
      <PageHeader title="Edit memory" />
      <EditMemory id={id} userId={user.id} />
    </>
  );
}

import type { Metadata } from 'next';
import { requireStage } from '@/core/session/session';
import { NewMemory } from '@/modules/memories';
import { PageHeader } from '@/shared/components/page-header';

export const metadata: Metadata = { title: 'New memory' };

export default async function NewMemoryPage() {
  const { workspace } = await requireStage('ready');
  return (
    <>
      <PageHeader title="New memory" />
      <NewMemory coupleId={workspace.id} />
    </>
  );
}

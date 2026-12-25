import type { Metadata } from 'next';
import Link from 'next/link';
import { requireStage } from '@/core/session/session';
import { MemoryList } from '@/modules/memories';
import { PageHeader } from '@/shared/components/page-header';
import { Button } from '@/shared/components/ui/button';

export const metadata: Metadata = { title: 'Memories' };

export default async function MemoriesPage() {
  const { workspace } = await requireStage('ready');
  return (
    <>
      <PageHeader
        title="Memories"
        action={
          <Button asChild>
            <Link href="/memories/new">Add memory</Link>
          </Button>
        }
      />
      <MemoryList coupleId={workspace.id} />
    </>
  );
}

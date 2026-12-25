import type { Metadata } from 'next';
import { notFound } from 'next/navigation';
import { requireStage } from '@/core/session/session';
import { z } from '@/core/validation';
import { MemoryDetail } from '@/modules/memories';

export const metadata: Metadata = { title: 'Memory' };

export default async function MemoryPage({ params }: PageProps<'/memories/[id]'>) {
  const { workspace } = await requireStage('ready');
  const { id } = await params;
  if (!z.guid().safeParse(id).success) notFound();
  return <MemoryDetail id={id} me={workspace.me} partner={workspace.partner} />;
}

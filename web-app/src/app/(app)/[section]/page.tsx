import type { Metadata } from 'next';
import { notFound } from 'next/navigation';
import { requireStage } from '@/core/session/session';
import { PageHeader } from '@/shared/components/page-header';

// Delete a line when its feature gets a folder of its own; the last one takes this file along.
const pending = new Map([
  ['memories', 'Memories'],
  ['activities', 'Activities'],
  ['photos', 'Photos'],
  ['chat', 'Chat'],
]);

export async function generateMetadata({ params }: PageProps<'/[section]'>): Promise<Metadata> {
  return { title: pending.get((await params).section) };
}

export default async function PendingPage({ params }: PageProps<'/[section]'>) {
  const title = pending.get((await params).section);
  if (!title) notFound();
  await requireStage('ready');
  return <PageHeader title={title} description="Not on the web yet. Use the app on your phone." />;
}

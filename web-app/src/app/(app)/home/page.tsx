import type { Metadata } from 'next';
import { requireStage } from '@/core/session/session';
import { PageHeader } from '@/shared/components/page-header';

export const metadata: Metadata = { title: 'Home' };

// The dashboard itself is Phase 5.
export default async function HomePage() {
  const { workspace } = await requireStage('ready');
  const { me, partner, title } = workspace;
  const names = [me.name || 'You', partner && (partner.name || 'your partner')].filter(Boolean).join(' and ');
  return (
    <>
      <PageHeader title={title || 'Our Story'} description={names} />
      <p className="max-w-prose border-t pt-6">
        You’re signed in to the space you share. Memories, activities, photos and chat aren’t on the web yet. They’re in
        the app on your phone.
      </p>
    </>
  );
}

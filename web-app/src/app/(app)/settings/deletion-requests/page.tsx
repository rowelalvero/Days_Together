import type { Metadata } from 'next';
import { requireStage } from '@/core/session/session';
import { DeletionRequests } from '@/modules/deletion-requests';
import { PageHeader } from '@/shared/components/page-header';

export const metadata: Metadata = { title: 'Deletion requests' };

export default async function DeletionRequestsPage() {
  const { workspace } = await requireStage('ready');
  return (
    <>
      <PageHeader title="Deletion requests" />
      <DeletionRequests coupleId={workspace.id} userId={workspace.me.id} partnerName={workspace.partner?.name || 'your partner'} />
    </>
  );
}

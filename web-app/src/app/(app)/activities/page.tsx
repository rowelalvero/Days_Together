import type { Metadata } from 'next';
import { requireStage } from '@/core/session/session';
import { ActivityTabs, BucketList } from '@/modules/activities';
import { PageHeader } from '@/shared/components/page-header';

export const metadata: Metadata = { title: 'Bucket list' };

export default async function BucketListPage() {
  const { workspace } = await requireStage('ready');
  return (
    <>
      <PageHeader title="Activities" />
      <ActivityTabs current="/activities" />
      <BucketList coupleId={workspace.id} me={workspace.me} partner={workspace.partner} />
    </>
  );
}

import type { Metadata } from 'next';
import { requireStage } from '@/core/session/session';
import { Anniversary } from '@/modules/anniversary';
import { PageHeader } from '@/shared/components/page-header';

export const metadata: Metadata = { title: 'Anniversary' };

export default async function AnniversaryPage() {
  const { workspace } = await requireStage('ready');
  return (
    <>
      <PageHeader title="Anniversary" />
      <Anniversary coupleId={workspace.id} start={workspace.startDate} />
    </>
  );
}

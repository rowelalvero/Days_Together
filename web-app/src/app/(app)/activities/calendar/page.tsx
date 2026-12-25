import type { Metadata } from 'next';
import { requireStage } from '@/core/session/session';
import { ActivityTabs, Calendar } from '@/modules/activities';
import { PageHeader } from '@/shared/components/page-header';

export const metadata: Metadata = { title: 'Calendar' };

export default async function CalendarPage() {
  const { workspace } = await requireStage('ready');
  return (
    <>
      <PageHeader title="Activities" />
      <ActivityTabs current="/activities/calendar" />
      <Calendar coupleId={workspace.id} startDate={workspace.startDate?.date ?? null} me={workspace.me} partner={workspace.partner} />
    </>
  );
}

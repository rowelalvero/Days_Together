import type { Metadata } from 'next';
import { requireStage } from '@/core/session/session';
import { NotificationSettings } from '@/modules/settings';
import { PageHeader } from '@/shared/components/page-header';

export const metadata: Metadata = { title: 'Notifications' };

export default async function NotificationsPage() {
  const { user } = await requireStage('ready');
  return (
    <>
      <PageHeader title="Notifications" description="What your phone tells you about. This website sends none of its own." />
      <NotificationSettings userId={user.id} />
    </>
  );
}

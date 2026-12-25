import type { Metadata } from 'next';
import type { ReactNode } from 'react';
import { Online } from '@/core/realtime/live-provider';
import { requireStage } from '@/core/session/session';
import { ComingUp } from '@/modules/activities';
import { DaysTogether } from '@/modules/anniversary';
import { DailyQuestionCard } from '@/modules/dashboard';
import { WaitingRequests } from '@/modules/deletion-requests';
import { RecentMemories } from '@/modules/memories';
import { Avatar } from '@/modules/photos';
import { PageHeader } from '@/shared/components/page-header';

export const metadata: Metadata = { title: 'Home' };

export default async function HomePage() {
  const { workspace } = await requireStage('ready');
  const { id: coupleId, me, partner, title, startDate } = workspace;
  const names = [me.name || 'You', partner && (partner.name || 'your partner')].filter(Boolean).join(' and ');
  return (
    <>
      <PageHeader
        title={title || 'Our Story'}
        description={
          <>
            {names} <Online userId={partner?.id} label={`${partner?.name || 'Your partner'} is online`} />
          </>
        }
        action={
          <div className="flex -space-x-2">
            <Avatar name={me.name} avatarRef={me.avatarRef} className="size-12 ring-2 ring-background" />
            {partner && <Avatar name={partner.name} avatarRef={partner.avatarRef} className="size-12 ring-2 ring-background" />}
          </div>
        }
      />
      <div className="grid gap-12">
        <WaitingRequests coupleId={coupleId} userId={me.id} partnerName={partner?.name || 'Your partner'} />
        <DaysTogether start={startDate} />
        <Section title="Today’s question">
          <DailyQuestionCard coupleId={coupleId} me={me} partner={partner} />
        </Section>
        <div className="grid gap-12 md:grid-cols-2">
          <Section title="Coming up">
            <ComingUp coupleId={coupleId} />
          </Section>
          <Section title="Recent memories">
            <RecentMemories coupleId={coupleId} />
          </Section>
        </div>
      </div>
    </>
  );
}

function Section({ title, children }: { title: string; children: ReactNode }) {
  return (
    <section aria-label={title} className="grid content-start gap-3">
      <h2 className="border-b pb-2 font-medium text-muted-foreground">{title}</h2>
      {children}
    </section>
  );
}

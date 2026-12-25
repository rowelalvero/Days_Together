import type { Metadata } from 'next';
import { requireStage } from '@/core/session/session';
import { SignOutButton } from '@/modules/authentication';
import { PageHeader } from '@/shared/components/page-header';
import { Button } from '@/shared/components/ui/button';

export const metadata: Metadata = { title: 'Finish on your phone' };

export default async function SetupPage() {
  const { user } = await requireStage('setup');
  return (
    <>
      <PageHeader
        title="Finish on your phone"
        description="Connect with your partner and finish setting up in the app. Then your shared space opens here too."
      />
      <div className="flex flex-wrap gap-3">
        {/* A form loads the page in full, which asks the server again. */}
        <form action="/home">
          <Button type="submit">Check again</Button>
        </form>
        <SignOutButton />
      </div>
      <p className="mt-6 text-caption text-muted-foreground">Signed in as {user.email ?? 'your account'}</p>
    </>
  );
}

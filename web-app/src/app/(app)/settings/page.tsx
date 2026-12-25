import type { Metadata } from 'next';
import { cookies } from 'next/headers';
import Link from 'next/link';
import type { ReactNode } from 'react';
import { requireStage } from '@/core/session/session';
import { SignOutButton } from '@/modules/authentication';
import { ProfileForm } from '@/modules/settings';
import { PageHeader } from '@/shared/components/page-header';
import { ThemePicker } from '@/shared/components/theme-picker';
import { parseTheme, themeCookie } from '@/shared/lib/theme';

export const metadata: Metadata = { title: 'Settings' };

export default async function SettingsPage() {
  const { user, workspace } = await requireStage('ready');
  const theme = parseTheme((await cookies()).get(themeCookie)?.value);
  return (
    <>
      <PageHeader title="Settings" />
      <div className="grid justify-items-start gap-10">
        <ProfileForm me={workspace.me} />
        <ThemePicker initial={theme} />
        <nav aria-label="More settings" className="w-full max-w-prose border-t">
          <Row href="/settings/notifications" title="Notifications">
            What your phone tells you about, and quiet hours
          </Row>
          <Row href="/settings/deletion-requests" title="Deletion requests">
            What either of you asked the other to delete
          </Row>
        </nav>
        <section className="grid justify-items-start gap-3">
          <div>
            <h2 className="font-medium">Account</h2>
            <p className="text-muted-foreground">
              {user.email ? `Signed in as ${user.email}. ` : ''}Signing out here leaves your phone signed in.
            </p>
          </div>
          <SignOutButton />
        </section>
      </div>
    </>
  );
}

function Row({ href, title, children }: { href: string; title: string; children: ReactNode }) {
  return (
    <Link href={href} className="block border-b py-3 transition-colors hover:bg-accent">
      <span className="block font-medium">{title}</span>
      <span className="block text-caption text-muted-foreground">{children}</span>
    </Link>
  );
}

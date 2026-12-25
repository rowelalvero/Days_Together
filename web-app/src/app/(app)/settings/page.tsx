import type { Metadata } from 'next';
import { cookies } from 'next/headers';
import { requireStage } from '@/core/session/session';
import { SignOutButton } from '@/modules/authentication';
import { PageHeader } from '@/shared/components/page-header';
import { ThemePicker } from '@/shared/components/theme-picker';
import { parseTheme, themeCookie } from '@/shared/lib/theme';

export const metadata: Metadata = { title: 'Settings' };

// Profile and notification settings are Phase 5.
export default async function SettingsPage() {
  const { user } = await requireStage('ready');
  const theme = parseTheme((await cookies()).get(themeCookie)?.value);
  return (
    <>
      <PageHeader title="Settings" />
      <div className="grid justify-items-start gap-8">
        <ThemePicker initial={theme} />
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

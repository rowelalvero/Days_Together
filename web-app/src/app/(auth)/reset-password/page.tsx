import type { Metadata } from 'next';
import { requireStage } from '@/core/session/session';
import { NewPasswordForm, SignOutButton } from '@/modules/authentication';
import { PageHeader } from '@/shared/components/page-header';

export const metadata: Metadata = { title: 'Choose a new password' };

export default async function ResetPasswordPage() {
  const { user } = await requireStage('new-password');
  return (
    <>
      <PageHeader
        title="Choose a new password"
        description={`For ${user.email ?? 'your account'}. Your other devices, including your phone, will need to sign in again.`}
      />
      <NewPasswordForm />
      <div className="mt-4 grid">
        <SignOutButton />
      </div>
    </>
  );
}

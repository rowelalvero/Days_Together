import type { Metadata } from 'next';
import Link from 'next/link';
import { requireStage } from '@/core/session/session';
import { ForgotPasswordForm } from '@/modules/authentication';
import { PageHeader } from '@/shared/components/page-header';

export const metadata: Metadata = { title: 'Reset your password' };

export default async function ForgotPasswordPage({ searchParams }: PageProps<'/forgot-password'>) {
  await requireStage('signed-out');
  const refused = (await searchParams).link === 'refused';
  return (
    <>
      <PageHeader title="Reset your password" description="We’ll email you a link to choose a new one." />
      {refused && (
        <p className="mb-6 text-destructive-text">
          That link is no longer valid, or was opened in a different browser. Ask for a new one here.
        </p>
      )}
      <ForgotPasswordForm />
      <p className="mt-6">
        <Link href="/sign-in" className="underline underline-offset-4">
          Back to sign in
        </Link>
      </p>
    </>
  );
}

import type { Metadata } from 'next';
import Link from 'next/link';
import { requireStage } from '@/core/session/session';
import { SignInForm } from '@/modules/authentication';
import { PageHeader } from '@/shared/components/page-header';

export const metadata: Metadata = { title: 'Sign in' };

export default async function SignInPage() {
  await requireStage('signed-out');
  return (
    <>
      <PageHeader title="Sign in" description="Use the same account as on your phone." />
      <SignInForm />
      <p className="mt-6 text-muted-foreground">
        <Link href="/forgot-password" className="text-foreground underline underline-offset-4">
          Forgot your password?
        </Link>{' '}
        If you use Google on your phone, this also gives you a password to use here.
      </p>
    </>
  );
}

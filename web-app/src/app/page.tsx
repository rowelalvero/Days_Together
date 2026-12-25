import { getServerContainer } from '@/core/di/server-container';

// Placeholder until sign-in (Phase 4).
export default async function Home() {
  const { auth } = await getServerContainer();
  const user = await auth.currentUser();
  return (
    <main className="mx-auto grid min-h-dvh max-w-4xl content-center px-4 md:px-10">
      <h1 className="font-serif text-display font-medium">Days Together</h1>
      <p className="mt-2 max-w-prose text-muted-foreground">
        {user ? 'You are signed in.' : 'Sign-in is not available on the web yet. Use the app on your phone.'}
      </p>
    </main>
  );
}

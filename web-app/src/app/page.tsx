import { getServerContainer } from '@/core/di/server-container';

// Placeholder until sign-in (Phase 4).
export default async function Home() {
  const { auth } = await getServerContainer();
  const user = await auth.currentUser();
  return (
    <main>
      <h1>Days Together</h1>
      <p>{user ? 'You are signed in.' : 'Sign-in is not available on the web yet. Use the app on your phone.'}</p>
    </main>
  );
}

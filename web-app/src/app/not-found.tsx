import Link from 'next/link';
import { Button } from '@/shared/components/ui/button';

export default function NotFound() {
  return (
    <main className="mx-auto grid min-h-dvh max-w-4xl content-center justify-items-start px-4 md:px-10">
      <h1 className="font-serif text-display font-medium">Page not found</h1>
      <p className="mt-2 mb-6 text-muted-foreground">The link may be old, or the item was deleted.</p>
      <Button asChild>
        <Link href="/">Go to the start</Link>
      </Button>
    </main>
  );
}

import Link from 'next/link';

const pages = [
  { href: '/activities', label: 'Bucket list' },
  { href: '/activities/calendar', label: 'Calendar' },
];

export function ActivityTabs({ current }: { current: '/activities' | '/activities/calendar' }) {
  return (
    <nav aria-label="Activities" className="mb-8 flex gap-6 border-b">
      {pages.map(({ href, label }) => (
        <Link
          key={href}
          href={href}
          aria-current={href === current ? 'page' : undefined}
          className="-mb-px border-b-2 border-transparent py-3 text-muted-foreground transition-colors hover:text-foreground aria-[current=page]:border-primary aria-[current=page]:font-medium aria-[current=page]:text-foreground"
        >
          {label}
        </Link>
      ))}
    </nav>
  );
}

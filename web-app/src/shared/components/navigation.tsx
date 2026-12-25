'use client';

import { BookHeart, House, Images, ListChecks, MessageCircle, Settings, type LucideIcon } from 'lucide-react';
import Link from 'next/link';
import { usePathname } from 'next/navigation';
import { cn } from '@/shared/lib/cn';

interface Destination {
  href: string;
  label: string;
  icon: LucideIcon;
}

// Five fit a phone's bottom bar. The anniversary opens from Home, and deletion
// requests from Home and Settings, so neither takes a place here.
const main: Destination[] = [
  { href: '/home', label: 'Home', icon: House },
  { href: '/memories', label: 'Memories', icon: BookHeart },
  { href: '/activities', label: 'Activities', icon: ListChecks },
  { href: '/photos', label: 'Photos', icon: Images },
  { href: '/chat', label: 'Chat', icon: MessageCircle },
];
const settings: Destination = { href: '/settings', label: 'Settings', icon: Settings };

function NavLink({ to, className, iconOnly }: { to: Destination; className: string; iconOnly?: boolean }) {
  const pathname = usePathname();
  const current = pathname === to.href || pathname.startsWith(`${to.href}/`);
  return (
    <Link
      href={to.href}
      aria-current={current ? 'page' : undefined}
      aria-label={iconOnly ? to.label : undefined}
      className={cn(
        'flex items-center rounded-sm transition-colors [&_svg]:size-5 [&_svg]:shrink-0',
        current ? 'font-medium text-primary-text' : 'text-muted-foreground hover:text-foreground',
        className,
      )}
    >
      <to.icon aria-hidden />
      {!iconOnly && to.label}
    </Link>
  );
}

const sidebarLink = 'h-10 gap-3 px-3 hover:bg-accent aria-[current=page]:bg-accent';

export function SidebarNavigation() {
  return (
    <nav aria-label="Main" className="flex grow flex-col gap-1">
      {main.map((to) => (
        <NavLink key={to.href} to={to} className={sidebarLink} />
      ))}
      <NavLink to={settings} className={cn(sidebarLink, 'mt-auto')} />
    </nav>
  );
}

export function BottomNavigation() {
  return (
    <nav aria-label="Main" className="grid grid-cols-5">
      {main.map((to) => (
        <NavLink key={to.href} to={to} className="h-14 flex-col justify-center gap-0.5 text-caption" />
      ))}
    </nav>
  );
}

export function SettingsLink() {
  return <NavLink to={settings} iconOnly className="size-11 justify-center" />;
}

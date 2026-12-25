import type { Metadata } from 'next';
import { cookies } from 'next/headers';
import { notFound } from 'next/navigation';
import { AppShell } from '@/shared/components/app-shell';
import { EmptyState } from '@/shared/components/empty-state';
import { PageHeader } from '@/shared/components/page-header';
import { ThemePicker } from '@/shared/components/theme-picker';
import { Button } from '@/shared/components/ui/button';
import { TextAreaField, TextField } from '@/shared/components/ui/field';
import { parseTheme, themeCookie } from '@/shared/lib/theme';
import { DialogExample, ToastExamples } from './examples';

export const metadata: Metadata = { title: 'Design system' };

const colours = [
  ['Background', 'bg-background'],
  ['Card', 'bg-card'],
  ['Raised', 'bg-popover'],
  ['Hover', 'bg-accent'],
  ['Rose', 'bg-primary'],
  ['Danger', 'bg-destructive'],
] as const;

/** Every shared component on one page, for review and the browser tests. Off unless asked for. */
export default async function DesignPage() {
  if (process.env.DESIGN_PREVIEW !== '1') notFound();
  const theme = parseTheme((await cookies()).get(themeCookie)?.value);

  return (
    <AppShell title="Ana & Ben">
      <PageHeader title="Design system" description="Sample content only." action={<Button>Add memory</Button>} />
      <div className="grid gap-12">
        <Section title="Type">
          <p className="font-serif text-display font-medium">1,045 days together</p>
          <p className="font-serif text-heading font-medium">A section heading</p>
          <p className="text-title font-medium">A row title</p>
          <p className="max-w-prose">Interface text is Instrument Sans, so labels and longer passages stay easy to read.</p>
          <p className="max-w-prose font-serif text-title">Words the two of you write are set in Spectral, like this note.</p>
          <p className="font-mono text-caption text-muted-foreground">14 Feb 2024, 18:30</p>
        </Section>

        <Section title="Colour">
          <ul className="grid grid-cols-3 gap-4 sm:grid-cols-6">
            {colours.map(([name, className]) => (
              <li key={name} className="text-caption">
                <span className={`mb-1.5 block h-14 rounded-sm border ${className}`} />
                {name}
              </li>
            ))}
          </ul>
          <p>
            <span className="text-muted-foreground">Secondary</span>, <span className="text-primary-text">rose</span>,{' '}
            <span className="text-success-text">saved</span> and <span className="text-destructive-text">failed</span> as text.
          </p>
          <ThemePicker initial={theme} />
        </Section>

        <Section title="Buttons">
          <div className="flex flex-wrap gap-3">
            <Button>Save</Button>
            <Button variant="outline">Cancel</Button>
            <Button variant="ghost">Show older</Button>
            <Button variant="destructive">Delete</Button>
            <Button disabled>Saving</Button>
          </div>
        </Section>

        <Section title="Fields">
          <form className="grid max-w-md gap-5">
            <TextField label="Title" placeholder="First trip to Baguio" />
            <TextField label="Email" type="email" defaultValue="ana@" error="Enter a full email address." />
            <TextAreaField label="What happened" hint="Your partner sees this too." />
          </form>
        </Section>

        <Section title="Dialog and messages">
          <div className="flex flex-wrap gap-3">
            <DialogExample />
            <ToastExamples />
          </div>
        </Section>

        <Section title="Empty state">
          <EmptyState title="No memories yet" action={<Button variant="outline">Add the first one</Button>}>
            Trips, small wins and ordinary days all belong here. You both see what you add.
          </EmptyState>
        </Section>
      </div>
    </AppShell>
  );
}

function Section({ title, children }: { title: string; children: React.ReactNode }) {
  return (
    <section aria-label={title} className="grid gap-4">
      <h2 className="text-caption font-medium text-muted-foreground">{title}</h2>
      {children}
    </section>
  );
}

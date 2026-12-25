import { errorMessage } from '@/core/errors/error-message';
import { Button } from './ui/button';

/** Stands where the content will be, until there is any. */
export function QueryStatus({ what, error, retry }: { what: string; error: unknown; retry: () => void }) {
  if (!error) {
    return (
      <p role="status" className="text-muted-foreground">
        Loading {what}…
      </p>
    );
  }
  return (
    <div role="alert" className="grid justify-items-start gap-4">
      <p>
        Couldn’t load {what}. {errorMessage(error)}
      </p>
      <Button variant="outline" onClick={retry}>
        Try again
      </Button>
    </div>
  );
}

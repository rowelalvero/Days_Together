'use client';

import { useState, type ReactElement, type ReactNode } from 'react';
import { Button } from './ui/button';
import { Dialog, DialogActions, DialogClose, DialogContent, DialogTrigger } from './ui/dialog';

/** A dialog around a short form. The form is new each time it opens. */
export function FormDialog({ trigger, title, description, children }: {
  trigger: ReactElement;
  title: string;
  description: string;
  children: (close: () => void) => ReactNode;
}) {
  const [open, setOpen] = useState(false);
  return (
    <Dialog open={open} onOpenChange={setOpen}>
      <DialogTrigger asChild>{trigger}</DialogTrigger>
      <DialogContent title={title} description={description}>
        {children(() => setOpen(false))}
      </DialogContent>
    </Dialog>
  );
}

/** The end of such a form: why it failed, and its two buttons. */
export function FormDialogActions({ failure, pending, action }: { failure?: string; pending: boolean; action: string }) {
  return (
    <>
      {failure && (
        <p role="alert" className="text-destructive-text">
          {failure}
        </p>
      )}
      <DialogActions>
        <DialogClose asChild>
          <Button variant="outline">Cancel</Button>
        </DialogClose>
        <Button type="submit" disabled={pending}>
          {pending ? 'Saving…' : action}
        </Button>
      </DialogActions>
    </>
  );
}

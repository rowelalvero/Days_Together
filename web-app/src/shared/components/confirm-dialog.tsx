'use client';

import { useState, type ReactElement, type ReactNode } from 'react';
import { errorMessage } from '@/core/errors/error-message';
import { Button } from './ui/button';
import { Dialog, DialogActions, DialogClose, DialogContent, DialogTrigger } from './ui/dialog';

/** Asks before something that can't be undone. Stays open and says why if it fails. */
export function ConfirmDialog({ trigger, title, description, action, destructive = true, onConfirm }: {
  trigger: ReactElement;
  title: string;
  description: ReactNode;
  action: { idle: string; pending: string };
  destructive?: boolean;
  onConfirm: () => Promise<void>;
}) {
  const [open, setOpen] = useState(false);
  const [pending, setPending] = useState(false);
  const [failure, setFailure] = useState<string>();

  const confirm = async () => {
    setPending(true);
    setFailure(undefined);
    try {
      await onConfirm();
      setOpen(false);
    } catch (error) {
      setFailure(errorMessage(error));
    } finally {
      setPending(false);
    }
  };

  return (
    <Dialog
      open={open}
      onOpenChange={(next) => {
        setOpen(next);
        setFailure(undefined);
      }}
    >
      <DialogTrigger asChild>{trigger}</DialogTrigger>
      <DialogContent title={title} description={description}>
        {failure && (
          <p role="alert" className="text-destructive-text">
            {failure}
          </p>
        )}
        <DialogActions>
          <DialogClose asChild>
            <Button variant="outline">Cancel</Button>
          </DialogClose>
          <Button variant={destructive ? 'destructive' : 'primary'} disabled={pending} onClick={confirm}>
            {pending ? action.pending : action.idle}
          </Button>
        </DialogActions>
      </DialogContent>
    </Dialog>
  );
}

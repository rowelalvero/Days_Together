'use client';

import { toast } from 'sonner';
import { Button } from '@/shared/components/ui/button';
import { Dialog, DialogActions, DialogClose, DialogContent, DialogTrigger } from '@/shared/components/ui/dialog';

export function DialogExample() {
  return (
    <Dialog>
      <DialogTrigger asChild>
        <Button variant="outline">Ask to delete</Button>
      </DialogTrigger>
      <DialogContent title="Ask Ben to delete this?" description="Ben added this memory, so it is deleted only if Ben agrees.">
        <DialogActions>
          <DialogClose asChild>
            <Button variant="outline">Cancel</Button>
          </DialogClose>
          <DialogClose asChild>
            <Button>Send request</Button>
          </DialogClose>
        </DialogActions>
      </DialogContent>
    </Dialog>
  );
}

export function ToastExamples() {
  return (
    <>
      <Button variant="outline" onClick={() => toast.success('Memory saved')}>
        Show saved
      </Button>
      <Button
        variant="outline"
        onClick={() => toast.error('Not saved. Check your connection.', { action: { label: 'Try again', onClick: () => {} } })}
      >
        Show failed
      </Button>
    </>
  );
}

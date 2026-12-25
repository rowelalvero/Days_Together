'use client';

import { useQueryClient } from '@tanstack/react-query';
import type { ReactElement } from 'react';
import { toast } from 'sonner';
import { useContainer } from '@/core/di/container-provider';
import { ConfirmDialog } from '@/shared/components/confirm-dialog';
import { Button } from '@/shared/components/ui/button';
import type { DeletionTarget } from '../domain/deletion-request';

/** On a partner's item: only its author can delete it, so this asks them. */
export function AskToDelete({ trigger, table, id, noun, authorName }: {
  trigger?: ReactElement;
  table: DeletionTarget;
  id: string;
  noun: string;
  authorName: string;
}) {
  const { deletionActions } = useContainer();
  const queries = useQueryClient();
  return (
    <ConfirmDialog
      trigger={trigger ?? <Button variant="outline">Ask to delete</Button>}
      title={`Ask ${authorName} to delete this?`}
      description={`This ${noun} is ${authorName}’s, so only they can delete it. They’ll get your request and decide.`}
      action={{ idle: 'Send request', pending: 'Sending…' }}
      destructive={false}
      onConfirm={async () => {
        const { alreadyPending } = await deletionActions.ask(table, id);
        void queries.invalidateQueries({ queryKey: ['deletion-requests'] });
        toast.success(alreadyPending ? `You’ve already asked ${authorName}` : `Request sent to ${authorName}`);
      }}
    />
  );
}

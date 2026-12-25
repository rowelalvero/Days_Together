'use client';

import { ArrowDown, ArrowUp, Check, Pencil, Trash2 } from 'lucide-react';
import { useState } from 'react';
import { toast } from 'sonner';
import { isPartners } from '@/core/authorship';
import { formatWallDate, formatWallTime, localToday, type WallClock } from '@/core/dates/wall-clock';
import { useContainer } from '@/core/di/container-provider';
import { errorMessage } from '@/core/errors/error-message';
import { AskToDelete } from '@/modules/deletion-requests';
import type { Member } from '@/modules/workspace';
import { ConfirmDialog } from '@/shared/components/confirm-dialog';
import { EmptyState } from '@/shared/components/empty-state';
import { FormDialog } from '@/shared/components/form-dialog';
import { QueryStatus } from '@/shared/components/query-status';
import { Button } from '@/shared/components/ui/button';
import { cn } from '@/shared/lib/cn';
import type { BucketItem } from '../domain/activity';
import { BucketItemForm } from './bucket-item-form';
import { useBucketList, useRefreshBucketList } from './use-activities';

export function BucketList({ coupleId, me, partner }: { coupleId: string; me: Member; partner: Member | null }) {
  const { bucketListActions } = useContainer();
  const { data: items, error, refetch } = useBucketList(coupleId);
  const refresh = useRefreshBucketList();
  const [reordering, setReordering] = useState(false);
  const [moving, setMoving] = useState(false);
  if (!items) return <QueryStatus what="your bucket list" error={error} retry={refetch} />;

  const add = <AddItem coupleId={coupleId} order={Math.max(-1, ...items.map((i) => i.order)) + 1} />;
  if (items.length === 0) {
    return (
      <EmptyState title="Dream big" action={add}>
        Places to go, things to try, dinners to cook. Add the first one and tick it off together.
      </EmptyState>
    );
  }

  const move = async (index: number, by: 1 | -1) => {
    const ordered = [...items];
    ordered.splice(index + by, 0, ...ordered.splice(index, 1));
    setMoving(true);
    try {
      await bucketListActions.reorder(ordered);
    } catch (error) {
      toast.error(errorMessage(error));
    }
    await refresh();
    setMoving(false);
  };

  return (
    <div className="grid gap-6">
      <div className="flex flex-wrap items-center justify-between gap-4">
        <p className="text-muted-foreground">
          {items.filter((i) => i.isCompleted).length} of {items.length} done
        </p>
        <div className="flex gap-2">
          {items.length > 1 && (
            <Button variant="ghost" aria-pressed={reordering} onClick={() => setReordering(!reordering)}>
              {reordering ? 'Done reordering' : 'Reorder'}
            </Button>
          )}
          {add}
        </div>
      </div>
      <ul className="border-t">
        {items.map((item, index) => (
          <li key={item.id} className="flex items-center gap-3 border-b py-2">
            <Tick item={item} />
            {reordering ? (
              <div className="flex">
                <Button variant="ghost" size="icon" aria-label={`Move ${item.title} up`} disabled={moving || index === 0} onClick={() => move(index, -1)}>
                  <ArrowUp aria-hidden />
                </Button>
                <Button
                  variant="ghost"
                  size="icon"
                  aria-label={`Move ${item.title} down`}
                  disabled={moving || index === items.length - 1}
                  onClick={() => move(index, 1)}
                >
                  <ArrowDown aria-hidden />
                </Button>
              </div>
            ) : (
              <ItemActions item={item} items={items} me={me} partner={partner} />
            )}
          </li>
        ))}
      </ul>
    </div>
  );
}

/** Midnight is how the phone stores a day with no time. */
const when = (at: WallClock) => formatWallDate(at.date) + (at.hour || at.minute ? ` at ${formatWallTime(at)}` : '');

function Tick({ item }: { item: BucketItem }) {
  const { bucketListActions } = useContainer();
  const refresh = useRefreshBucketList();
  const [pending, setPending] = useState(false);
  const toggle = async () => {
    setPending(true);
    try {
      const now = new Date();
      await bucketListActions.setCompleted(item.id, item.isCompleted ? null : { date: localToday(now), hour: now.getHours(), minute: now.getMinutes() });
    } catch (error) {
      toast.error(errorMessage(error));
    }
    await refresh();
    setPending(false);
  };
  const note = item.isCompleted && item.completedAt ? `Done ${formatWallDate(item.completedAt.date)}` : item.scheduledAt && when(item.scheduledAt);
  return (
    <label className="flex min-h-11 min-w-0 grow cursor-pointer items-center gap-3">
      <span className="relative grid size-6 shrink-0 place-items-center">
        <input
          type="checkbox"
          checked={item.isCompleted}
          disabled={pending}
          onChange={toggle}
          className="peer size-6 cursor-pointer appearance-none rounded-full border border-input transition-colors checked:border-primary checked:bg-primary"
        />
        <Check aria-hidden className="pointer-events-none absolute size-4 text-primary-foreground opacity-0 peer-checked:opacity-100" />
      </span>
      <span className="min-w-0">
        <span className={cn('block font-serif text-title wrap-anywhere', item.isCompleted && 'text-muted-foreground line-through')}>{item.title}</span>
        {note && <span className="block text-caption text-muted-foreground">{note}</span>}
      </span>
    </label>
  );
}

function AddItem({ coupleId, order }: { coupleId: string; order: number }) {
  const { bucketListActions } = useContainer();
  const refresh = useRefreshBucketList();
  // One id until it's saved, so trying again can't add it twice.
  const [id, setId] = useState(() => crypto.randomUUID());
  return (
    <FormDialog trigger={<Button>Add adventure</Button>} title="New adventure" description="It appears on both your phones too.">
      {(close) => (
        <BucketItemForm
          action="Add to list"
          onSave={async (content) => {
            await bucketListActions.add(coupleId, { id, order, ...content });
            setId(crypto.randomUUID());
            void refresh();
            close();
          }}
        />
      )}
    </FormDialog>
  );
}

function ItemActions({ item, items, me, partner }: { item: BucketItem; items: BucketItem[]; me: Member; partner: Member | null }) {
  const { bucketListActions } = useContainer();
  const refresh = useRefreshBucketList();
  const theirs = isPartners(item.createdBy, me.id);
  const removeButton = (
    <Button variant="ghost" size="icon" aria-label={`${theirs ? 'Ask to delete' : 'Delete'} ${item.title}`}>
      <Trash2 aria-hidden />
    </Button>
  );
  return (
    <div className="flex">
      <FormDialog
        trigger={
          <Button variant="ghost" size="icon" aria-label={`Edit ${item.title}`}>
            <Pencil aria-hidden />
          </Button>
        }
        title="Edit adventure"
        description="Changes appear on both your phones too."
      >
        {(close) => (
          <BucketItemForm
            item={item}
            titleLocked={theirs}
            action="Save changes"
            onSave={async ({ title, scheduledAt }) => {
              await bucketListActions.update(item.id, theirs ? { scheduledAt } : { title, scheduledAt });
              void refresh();
              close();
            }}
          />
        )}
      </FormDialog>
      {theirs ? (
        <AskToDelete trigger={removeButton} table="bucket_list" id={item.id} noun="adventure" authorName={partner?.name || 'your partner'} />
      ) : (
        <ConfirmDialog
          trigger={removeButton}
          title="Delete this adventure?"
          description={`“${item.title}” goes from both your lists. This can’t be undone.`}
          action={{ idle: 'Delete adventure', pending: 'Deleting…' }}
          onConfirm={async () => {
            await bucketListActions.delete(item.id, items);
            await refresh();
          }}
        />
      )}
    </div>
  );
}

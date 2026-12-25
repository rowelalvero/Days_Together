'use client';

import { Pin, PinOff, Trash2 } from 'lucide-react';
import { useForm } from 'react-hook-form';
import { toast } from 'sonner';
import { isPartners } from '@/core/authorship';
import { useContainer } from '@/core/di/container-provider';
import { formatDateTime } from '@/core/dates/instant';
import { errorMessage } from '@/core/errors/error-message';
import type { Member } from '@/modules/workspace';
import { ConfirmDialog } from '@/shared/components/confirm-dialog';
import { Button } from '@/shared/components/ui/button';
import { TextAreaField } from '@/shared/components/ui/field';
import type { Memory, MemoryComment } from '../domain/memory';
import { useRefreshMemories } from './use-memories';

export function MemoryNotes({ memory, me, partner }: { memory: Memory; me: Member; partner: Member | null }) {
  // As on the phone: pinned first, then newest.
  const notes = memory.comments.toSorted((a, b) => Number(b.isPinned) - Number(a.isPinned) || b.date.getTime() - a.date.getTime());
  const author = (note: MemoryComment) =>
    note.authorId === me.id ? 'You' : (note.authorId === partner?.id && partner?.name) || note.authorName;

  return (
    <section aria-labelledby="notes" className="grid max-w-prose gap-6 border-t pt-6">
      <h2 id="notes" className="font-serif text-heading font-medium">
        Notes
      </h2>
      <NoteForm memoryId={memory.id} authorName={me.name || 'Me'} />
      {notes.length > 0 && (
        <ul className="grid gap-6">
          {notes.map((note) => (
            <Note key={note.id} memoryId={memory.id} note={note} author={author(note)} mayDelete={!isPartners(note.authorId, me.id)} />
          ))}
        </ul>
      )}
    </section>
  );
}

function NoteForm({ memoryId, authorName }: { memoryId: string; authorName: string }) {
  const { memoryActions } = useContainer();
  const refresh = useRefreshMemories();
  const { register, handleSubmit, reset, setError, formState } = useForm<{ content: string }>({ defaultValues: { content: '' } });

  const submit = handleSubmit(async ({ content }) => {
    try {
      await memoryActions.addNote(memoryId, { id: crypto.randomUUID(), authorName, content: content.trim(), date: new Date() });
      reset();
    } catch (error) {
      setError('content', { message: errorMessage(error) });
    }
    // Also after a failure: if only the answer was lost, the note is there.
    await refresh();
  });

  return (
    <form method="post" noValidate onSubmit={submit} className="grid justify-items-start gap-3 [&>*]:w-full">
      <TextAreaField
        label="Add a note"
        error={formState.errors.content?.message}
        {...register('content', { validate: (v) => !!v.trim() || 'Write something first' })}
      />
      <Button type="submit" variant="outline" disabled={formState.isSubmitting} className="w-auto!">
        {formState.isSubmitting ? 'Adding…' : 'Add note'}
      </Button>
    </form>
  );
}

function Note({ memoryId, note, author, mayDelete }: { memoryId: string; note: MemoryComment; author: string; mayDelete: boolean }) {
  const { memories } = useContainer();
  const refresh = useRefreshMemories();
  const togglePin = async () => {
    try {
      await memories.toggleCommentPin(memoryId, note.id);
      await refresh();
    } catch (error) {
      toast.error(errorMessage(error));
    }
  };
  return (
    <li className="grid grid-cols-[minmax(0,1fr)_auto] gap-x-4">
      <div>
        <p className="text-caption text-muted-foreground">
          <span className="font-medium text-foreground">{author}</span> · {formatDateTime(note.date)}
          {note.isPinned && ' · Pinned'}
        </p>
        <p className="mt-1 font-serif whitespace-pre-line wrap-anywhere">{note.content}</p>
      </div>
      <div className="flex">
        <Button variant="ghost" size="icon" aria-label={note.isPinned ? 'Unpin note' : 'Pin note'} onClick={togglePin}>
          {note.isPinned ? <PinOff aria-hidden /> : <Pin aria-hidden />}
        </Button>
        {mayDelete && (
          <ConfirmDialog
            trigger={
              <Button variant="ghost" size="icon" aria-label="Delete note">
                <Trash2 aria-hidden />
              </Button>
            }
            title="Delete this note?"
            description="This can’t be undone."
            action={{ idle: 'Delete note', pending: 'Deleting…' }}
            onConfirm={async () => {
              await memories.deleteComment(memoryId, note.id);
              await refresh();
            }}
          />
        )}
      </div>
    </li>
  );
}

'use client';

import { SendHorizontal, Trash2 } from 'lucide-react';
import { useRef, useState, type FormEvent, type ReactNode } from 'react';
import { formatTime } from '@/core/dates/instant';
import { formatWallDate, localToday } from '@/core/dates/wall-clock';
import { errorMessage } from '@/core/errors/error-message';
import { Online } from '@/core/realtime/live-provider';
import type { Member } from '@/modules/workspace';
import { ConfirmDialog } from '@/shared/components/confirm-dialog';
import { QueryStatus } from '@/shared/components/query-status';
import { Button } from '@/shared/components/ui/button';
import { cn } from '@/shared/lib/cn';
import { useOlderPages } from '@/shared/hooks/use-older-pages';
import { isScrapbookNote, type ChatMessage } from '../domain/chat';
import { useChat } from './use-chat';

/** As on the phone: messages this close together read as one group. */
const groupGap = 5 * 60_000;
const together = (a: ChatMessage | undefined, b: ChatMessage | undefined) =>
  !!a && !!b && a.senderId === b.senderId && b.createdAt.getTime() - a.createdAt.getTime() < groupGap && localToday(a.createdAt) === localToday(b.createdAt);

export function Chat({ coupleId, me, partner }: { coupleId: string; me: Member; partner: Member | null }) {
  const { history, send, unsent, discard, retry, remove } = useChat(coupleId);
  const scroller = useRef<HTMLDivElement>(null);
  const { data, error, refetch, hasNextPage } = history;
  const { isLoadingOlder, showOlder } = useOlderPages(history);
  if (!data) return <QueryStatus what="your messages" error={error} retry={refetch} />;

  const messages = data.pages.flatMap((page) => page.messages).reverse();
  const known = new Set(messages.map((m) => m.id));
  // A send whose answer got lost did arrive.
  const waiting = unsent.filter(({ message }) => !known.has(message.id));
  const name = partner?.name || 'your partner';

  return (
    // Fills what the header and the bottom bar leave.
    <div className="flex h-[calc(100dvh-10.25rem-1px-env(safe-area-inset-bottom))] min-h-80 flex-col md:h-[calc(100dvh-5rem)]">
      <div className="flex items-baseline gap-2 border-b pb-3">
        <h1 className="font-serif text-heading font-medium">{partner?.name || 'Chat'}</h1>
        <Online userId={partner?.id} />
      </div>
      {/* Reversed, so it opens at the newest message and stays there; the inner list keeps the reading order. */}
      <div ref={scroller} role="log" aria-label={`Messages with ${name}`} tabIndex={0} className="flex grow flex-col-reverse overflow-y-auto">
        <div className="grid py-4">
          {hasNextPage && (
            <Button variant="ghost" className="justify-self-center" disabled={isLoadingOlder} onClick={showOlder}>
              {isLoadingOlder ? 'Loading…' : 'Show older messages'}
            </Button>
          )}
          {messages.length + waiting.length === 0 && (
            <p className="pb-6 text-center text-muted-foreground">No messages yet. Say hello to {name}.</p>
          )}
          {messages.map((m, i) => {
            const previous = messages[i - 1];
            const day = localToday(m.createdAt);
            const mine = m.senderId === me.id;
            return (
              <div key={m.id} className="grid">
                {(!previous || localToday(previous.createdAt) !== day) && (
                  <p className="py-4 text-center text-caption text-muted-foreground">{day === localToday() ? 'Today' : formatWallDate(day)}</p>
                )}
                <Bubble
                  mine={mine}
                  sender={mine ? 'You' : m.senderId ? name : 'Deleted account'}
                  content={m.content}
                  first={!together(previous, m)}
                  note={!together(m, messages[i + 1]) && <time dateTime={m.createdAt.toISOString()}>{formatTime(m.createdAt)}</time>}
                  action={mine && <Delete onConfirm={() => remove(m.id)} />}
                />
              </div>
            );
          })}
          {waiting.map(({ message, error }) => (
            <Bubble
              key={message.id}
              mine
              sender="You"
              content={message.content}
              first
              note={
                error ? (
                  <span role="alert" className="flex flex-wrap items-center justify-end">
                    <span className="text-destructive-text">Not sent. {errorMessage(error)}</span>
                    <Button variant="ghost" onClick={() => retry(message)}>
                      Send again
                    </Button>
                    <Button variant="ghost" onClick={() => discard(message.id)}>
                      Discard
                    </Button>
                  </span>
                ) : (
                  'Sending…'
                )
              }
            />
          ))}
        </div>
      </div>
      {error && (
        <p role="status" className="pb-2 text-caption text-destructive-text">
          New messages aren’t loading. {errorMessage(error)}
        </p>
      )}
      <Composer
        onSend={(content) => {
          send({ id: crypto.randomUUID(), senderId: me.id, content });
          scroller.current?.scrollTo({ top: 0 });
        }}
      />
    </div>
  );
}

function Bubble({ mine, sender, content, first, note, action }: {
  mine: boolean;
  sender: string;
  content: string;
  first: boolean;
  note?: ReactNode;
  action?: ReactNode;
}) {
  return (
    <div className={cn('group grid justify-items-start', mine && 'justify-items-end', first ? 'pt-3' : 'pt-1')}>
      <div className={cn('flex max-w-[85%] items-center gap-1 md:max-w-[70%]', mine && 'flex-row-reverse')}>
        <p
          className={cn(
            'min-w-0 rounded-md px-3 py-2 whitespace-pre-wrap wrap-anywhere',
            mine ? 'bg-primary text-primary-foreground' : 'bg-accent',
          )}
        >
          <span className="sr-only">{sender}: </span>
          {isScrapbookNote(content) ? <em>A scrapbook note. Open it in the app on your phone.</em> : content}
        </p>
        {action}
      </div>
      {note && <div className="px-1 pt-1 text-caption text-muted-foreground">{note}</div>}
    </div>
  );
}

function Delete({ onConfirm }: { onConfirm: () => Promise<void> }) {
  return (
    <ConfirmDialog
      trigger={
        <Button
          variant="ghost"
          size="icon"
          aria-label="Delete message"
          className="text-muted-foreground opacity-0 group-hover:opacity-100 focus-visible:opacity-100 pointer-coarse:opacity-100"
        >
          <Trash2 aria-hidden />
        </Button>
      }
      title="Delete this message?"
      description="It goes from both your chats. This can’t be undone."
      action={{ idle: 'Delete message', pending: 'Deleting…' }}
      onConfirm={onConfirm}
    />
  );
}

function Composer({ onSend }: { onSend: (content: string) => void }) {
  const [text, setText] = useState('');
  const field = useRef<HTMLTextAreaElement>(null);
  const submit = (event: FormEvent) => {
    event.preventDefault();
    field.current?.focus();
    if (!text.trim()) return;
    onSend(text.trim());
    setText('');
  };
  return (
    <form method="post" onSubmit={submit} className="flex items-end gap-2 border-t pt-3">
      <textarea
        ref={field}
        rows={1}
        aria-label="Message"
        placeholder="Write something sweet…"
        value={text}
        onChange={(e) => setText(e.target.value)}
        onKeyDown={(e) => {
          // Enter also picks a word in Japanese, Chinese and Korean input.
          if (e.key === 'Enter' && !e.shiftKey && !e.nativeEvent.isComposing) submit(e);
        }}
        className="field-sizing-content max-h-40 min-h-11 grow resize-none rounded-sm border border-input bg-card px-3 py-2.5 text-field placeholder:text-muted-foreground md:min-h-10 md:py-2"
      />
      <Button type="submit" size="icon" aria-label="Send message">
        <SendHorizontal aria-hidden />
      </Button>
    </form>
  );
}

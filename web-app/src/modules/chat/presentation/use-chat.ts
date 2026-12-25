'use client';

import { useInfiniteQuery, useMutation, useMutationState, useQueryClient, type InfiniteData } from '@tanstack/react-query';
import { useContainer } from '@/core/di/container-provider';
import { useIsLive } from '@/core/realtime/live-provider';
import type { ChatCursor, ChatPage, OutgoingMessage } from '../domain/chat';

const pageSize = 50;

export function useChat(coupleId: string) {
  const { chat, chatActions } = useContainer();
  const queries = useQueryClient();
  const isLive = useIsLive();
  const queryKey = ['chat', 'list', coupleId];
  const mutationKey = ['chat', 'send', coupleId];

  const history = useInfiniteQuery({
    queryKey,
    queryFn: ({ pageParam }) => chat.list(coupleId, { before: pageParam, limit: pageSize }),
    initialPageParam: undefined as ChatCursor | undefined,
    getNextPageParam: (page) => page.next ?? undefined,
    // Some networks block the live connection; then ask.
    refetchInterval: isLive ? false : 10_000,
  });

  const { mutate: send } = useMutation({
    mutationKey,
    mutationFn: (message: OutgoingMessage) => chatActions.send(coupleId, message),
    // One at a time, so they arrive in the order written.
    scope: { id: 'chat' },
    // What didn't arrive waits here, also while another page is open.
    gcTime: Infinity,
    onSuccess: (sent) => {
      queries.setQueryData<InfiniteData<ChatPage>>(queryKey, (data) => {
        const [first, ...older] = data?.pages ?? [];
        if (!first || first.messages.some((m) => m.id === sent.id)) return data;
        return { ...data!, pages: [{ ...first, messages: [sent, ...first.messages] }, ...older] };
      });
      void queries.invalidateQueries({ queryKey });
    },
  });

  const unsent = useMutationState({
    filters: { mutationKey, predicate: ({ state }) => state.status !== 'success' },
    select: ({ state }) => ({ message: state.variables as OutgoingMessage, error: state.error, at: state.submittedAt }),
  });

  const discard = (id: string) => {
    const cache = queries.getMutationCache();
    const found = cache.find({ mutationKey, predicate: (m) => (m.state.variables as OutgoingMessage).id === id });
    if (found) cache.remove(found);
  };

  return {
    history,
    send,
    unsent,
    discard,
    retry: (message: OutgoingMessage) => {
      discard(message.id);
      send(message);
    },
    remove: async (id: string) => {
      await chat.delete(id);
      await queries.invalidateQueries({ queryKey });
    },
  };
}

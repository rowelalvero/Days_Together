import type { Metadata } from 'next';
import { requireStage } from '@/core/session/session';
import { Chat } from '@/modules/chat';

export const metadata: Metadata = { title: 'Chat' };

export default async function ChatPage() {
  const { workspace } = await requireStage('ready');
  return <Chat coupleId={workspace.id} me={workspace.me} partner={workspace.partner} />;
}

import { requireStage } from '@/core/session/session';
import { redirect } from 'next/navigation';

export default async function Start() {
  await requireStage('ready');
  redirect('/home');
}

import type { PartnerNotice, PartnerNotifier } from './partner-notifier';

/** The browser's way to the push function, through this site. Never rejects. */
export class HttpPartnerNotifier implements PartnerNotifier {
  async notify(notice: PartnerNotice, itemId?: string): Promise<void> {
    try {
      await fetch('/api/partner-notice', {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify({ notice, itemId }),
        // The page usually moves on as soon as the write is saved.
        keepalive: true,
      });
    } catch {
      // The write is saved; the partner sees it without the push.
    }
  }
}

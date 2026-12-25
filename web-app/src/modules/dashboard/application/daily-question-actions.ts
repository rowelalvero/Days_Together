import type { PartnerNotifier } from '@/core/notifications/partner-notifier';
import type { DailyQuestionRepository } from '../domain/daily-question';

export class DailyQuestionActions {
  constructor(
    private readonly questions: DailyQuestionRepository,
    private readonly notices: PartnerNotifier,
  ) {}

  async answer(date: string, question: string, answer: string): Promise<void> {
    const answers = await this.questions.answer(date, question, answer);
    void this.notices.notify(Object.keys(answers).length > 1 ? 'promptCompleted' : 'promptAnswered');
  }
}

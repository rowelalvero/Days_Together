import type { SupabaseClient } from '@supabase/supabase-js';
import { unwrap } from '@/core/supabase/result';
import { z } from '@/core/validation';
import type { DailyQuestion, DailyQuestionRepository } from '../domain/daily-question';

const answers = z.record(z.string(), z.string());
const row = z.object({ question: z.string(), answers: answers.nullable().transform((a) => a ?? {}) });

export class SupabaseDailyQuestionRepository implements DailyQuestionRepository {
  constructor(private readonly supabase: SupabaseClient) {}

  async get(coupleId: string, date: string): Promise<DailyQuestion | null> {
    const result = await this.supabase.from('daily_questions').select('question, answers').eq('couple_id', coupleId).eq('date', date).maybeSingle();
    return row.nullable().parse(unwrap(result));
  }

  async answer(date: string, question: string, answer: string): Promise<DailyQuestion['answers']> {
    return answers.parse(unwrap(await this.supabase.rpc('answer_daily_question', { p_date: date, p_question: question, p_answer: answer })));
  }
}

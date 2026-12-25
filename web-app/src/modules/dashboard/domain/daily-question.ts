import { daysBetween } from '@/core/dates/wall-clock';

export interface DailyQuestion {
  question: string;
  /** By user id. */
  answers: Record<string, string>;
}

export interface DailyQuestionRepository {
  /** Null until one of the couple answers. */
  get(coupleId: string, date: string): Promise<DailyQuestion | null>;
  /** Writes only the caller's answer. The first answer of a day fixes its question. Gives all answers. */
  answer(date: string, question: string, answer: string): Promise<DailyQuestion['answers']>;
}

/** The server refuses more. */
export const maxAnswerLength = 500;

/** The phone's list, in its order: both must ask the same thing on the same day. */
export const dailyQuestions = [
  'What made you smile about your partner today?',
  "What's one thing you appreciate about your partner?",
  'If you could relive one moment together, what would it be?',
  "What's a small thing your partner does that makes you happy?",
  'What are you most looking forward to doing together?',
  'What song reminds you of your partner?',
  "What's the funniest thing your partner has ever done?",
  "What's the best advice your partner has given you?",
  "What's one thing you want to tell your partner right now?",
  'What does "home" feel like with your partner?',
];

/** `date` is `yyyy-MM-dd`; January 1 is day 0. */
export const questionFor = (date: string) => dailyQuestions[daysBetween(`${date.slice(0, 4)}-01-01`, date) % dailyQuestions.length]!;

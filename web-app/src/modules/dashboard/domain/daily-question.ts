export interface DailyQuestion {
  /** `yyyy-MM-dd` on the device. */
  date: string;
  question: string;
  /** By user id. */
  answers: Record<string, string>;
}

/** The dashboard's other cards read the modules that own their data. */
export interface DailyQuestionRepository {
  get(coupleId: string, date: string): Promise<DailyQuestion | null>;
  /** Writes only the caller's answer. The first answer of a day fixes its question. */
  answer(date: string, question: string, answer: string): Promise<void>;
}

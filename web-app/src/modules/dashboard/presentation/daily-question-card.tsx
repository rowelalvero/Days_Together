'use client';

import { useQuery } from '@tanstack/react-query';
import { useForm } from 'react-hook-form';
import { useContainer } from '@/core/di/container-provider';
import { errorMessage } from '@/core/errors/error-message';
import type { Member } from '@/modules/workspace';
import { QueryStatus } from '@/shared/components/query-status';
import { Button } from '@/shared/components/ui/button';
import { TextAreaField } from '@/shared/components/ui/field';
import { useToday } from '@/shared/hooks/use-today';
import { maxAnswerLength, questionFor } from '../domain/daily-question';

export function DailyQuestionCard({ coupleId, me, partner }: { coupleId: string; me: Member; partner: Member | null }) {
  const { dailyQuestions, dailyQuestionActions } = useContainer();
  const today = useToday();
  const { data, error, refetch } = useQuery({
    queryKey: ['daily-question', coupleId, today],
    queryFn: () => dailyQuestions.get(coupleId, today!),
    enabled: !!today,
  });
  const { register, handleSubmit, setError, formState } = useForm({ defaultValues: { answer: '' } });
  if (data === undefined || !today) {
    return (
      // About the card's height, so what is below doesn't jump.
      <div className="min-h-52">
        <QueryStatus what="today’s question" error={error} retry={refetch} />
      </div>
    );
  }

  const question = data?.question ?? questionFor(today);
  const mine = data?.answers[me.id];
  const theirs = partner && data?.answers[partner.id];
  const name = partner?.name || 'Your partner';
  const submit = handleSubmit(async ({ answer }) => {
    try {
      await dailyQuestionActions.answer(today, question, answer.trim());
      await refetch();
    } catch (error) {
      setError('answer', { message: errorMessage(error) });
    }
  });

  return (
    <div className="grid gap-4">
      <p className="font-serif text-heading font-medium">{question}</p>
      {mine ? (
        <dl className="grid gap-4">
          {[
            { who: 'You', text: mine },
            { who: name, text: theirs },
          ].map(({ who, text }) => (
            <div key={who}>
              <dt className="text-caption text-muted-foreground">{who}</dt>
              <dd className="whitespace-pre-line wrap-anywhere">{text || <span className="text-muted-foreground">No answer yet today.</span>}</dd>
            </div>
          ))}
        </dl>
      ) : (
        <form method="post" noValidate onSubmit={submit} className="grid gap-3">
          <TextAreaField
            label="Your answer"
            className="min-h-16"
            maxLength={maxAnswerLength}
            hint={theirs ? `${name} has answered. Answer to see what they wrote.` : `You’ll see each other’s answers once you’ve written yours.`}
            error={formState.errors.answer?.message}
            {...register('answer', { validate: (v) => !!v.trim() || 'Write something first' })}
          />
          <Button type="submit" variant="outline" disabled={formState.isSubmitting} className="justify-self-start">
            {formState.isSubmitting ? 'Sharing…' : 'Share answer'}
          </Button>
        </form>
      )}
    </div>
  );
}

import { clsx, type ClassValue } from 'clsx';
import { extendTailwindMerge } from 'tailwind-merge';

// Without this it takes `text-body` for a colour and drops it beside one.
const merge = extendTailwindMerge({
  extend: { theme: { text: ['caption', 'body', 'field', 'title', 'heading', 'display'] } },
});

/** Joins class names; a later one wins over an earlier one it conflicts with. */
export const cn = (...inputs: ClassValue[]) => merge(clsx(inputs));

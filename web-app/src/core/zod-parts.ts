import { config } from 'zod';

// Zod speeds itself up with eval, which the page's policy refuses.
config({ jitless: true });

// By name: all of Zod includes its messages in fifty languages.
export { array, boolean, enum, guid, looseObject, number, object, record, string, unknown, url, uuid } from 'zod';
export type { infer, ZodBoolean } from 'zod';

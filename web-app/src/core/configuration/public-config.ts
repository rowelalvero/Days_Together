import { z } from '@/core/validation';

/** The role inside a legacy JWT key, or null for any other kind of key. */
function jwtRole(key: string): unknown {
  try {
    const payload = key.split('.')[1] ?? '';
    return JSON.parse(atob(payload.replaceAll('-', '+').replaceAll('_', '/'))).role;
  } catch {
    return null;
  }
}

const schema = z.object({
  supabaseUrl: z.url({ protocol: /^https?$/ }),
  supabaseAnonKey: z
    .string()
    .min(1)
    .refine((key) => !key.startsWith('sb_secret_') && jwtRole(key) !== 'service_role', {
      error: 'is a secret key; use the public anon key',
    }),
});

/** Everything here is sent to the browser. */
export type PublicConfig = z.infer<typeof schema>;

/** Read at run time, so one build runs in every environment. */
export function loadPublicConfig(env: Record<string, string | undefined> = process.env): PublicConfig {
  const result = schema.safeParse({
    supabaseUrl: env.SUPABASE_URL,
    supabaseAnonKey: env.SUPABASE_ANON_KEY,
  });
  if (!result.success) {
    // Names the fields and never the values.
    throw new Error(`Invalid configuration: ${result.error.issues.map((i) => `${i.path.join('.')} ${i.message}`).join('; ')}`);
  }
  return result.data;
}

import { z } from 'zod';

// Zod speeds itself up with eval, which the page's policy refuses. Import `z`
// from here, so this is set before the first schema is built.
z.config({ jitless: true });

export { z };

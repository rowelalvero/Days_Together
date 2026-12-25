// Without Vitest's globals, Testing Library doesn't clean up by itself.
import { cleanup } from '@testing-library/react';
import { afterEach } from 'vitest';

afterEach(cleanup);

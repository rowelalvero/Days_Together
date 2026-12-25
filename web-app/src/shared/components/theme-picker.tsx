'use client';

import { useState } from 'react';
import { themeCookie, themes, type Theme } from '@/shared/lib/theme';

const labels: Record<Theme, string> = { system: 'Device', light: 'Light', dark: 'Dark' };

function apply(theme: Theme) {
  // The server reads the cookie, so the next page arrives in the right colours.
  const age = theme === 'system' ? 0 : 60 * 60 * 24 * 365;
  document.cookie = `${themeCookie}=${theme}; path=/; max-age=${age}; samesite=lax`;
  if (theme === 'system') delete document.documentElement.dataset.theme;
  else document.documentElement.dataset.theme = theme;
}

export function ThemePicker({ initial }: { initial: Theme }) {
  const [theme, setTheme] = useState(initial);
  return (
    <fieldset>
      <legend className="mb-1.5 font-medium">Appearance</legend>
      <div className="inline-flex rounded-sm border border-input">
        {themes.map((t) => (
          <label
            key={t}
            className="flex h-11 cursor-pointer items-center px-4 text-muted-foreground transition-colors first-of-type:rounded-l-[7px] last-of-type:rounded-r-[7px] not-first-of-type:border-l not-first-of-type:border-input has-checked:bg-accent has-checked:font-medium has-checked:text-foreground has-focus-visible:outline-2 has-focus-visible:outline-offset-2 has-focus-visible:outline-ring md:h-10"
          >
            <input
              type="radio"
              name="theme"
              value={t}
              checked={theme === t}
              onChange={() => {
                setTheme(t);
                apply(t);
              }}
              className="sr-only"
            />
            {labels[t]}
          </label>
        ))}
      </div>
    </fieldset>
  );
}

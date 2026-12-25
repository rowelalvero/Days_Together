export const themes = ['system', 'light', 'dark'] as const;
export type Theme = (typeof themes)[number];

export const themeCookie = 'theme';

/** A missing or unknown value follows the device. */
export const parseTheme = (value: string | undefined): Theme => themes.find((t) => t === value) ?? 'system';

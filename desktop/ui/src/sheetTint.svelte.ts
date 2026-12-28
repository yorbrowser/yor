/** [DialogTint] "Dialogs in the space’s color": the sheets' colours in the space's, from the shell; none while it is off. */
export const sheets = $state<{ tint?: Record<string, string> }>({ tint: undefined });
/** Those a sheet writes by their hex, as a style. */
export const shades = () => Object.entries(sheets.tint ?? {}).filter(([name]) => name.startsWith("sheet")).map(([name, value]) => `--${name}: ${value}`).join("; ") || undefined;

export function errorMessage(error: unknown): string {
  if (error instanceof Error && error.message) return error.message;
  return 'Une erreur inattendue est survenue.';
}

/** 1234 → « 1,2 k », used for favourite / comment counts. */
export function formatCount(value: number | undefined | null): string {
  if (typeof value !== 'number' || !Number.isFinite(value) || value <= 0) {
    return '0';
  }
  if (value < 1000) return String(value);

  const scaled = value < 10000 ? value / 1000 : Math.round(value / 1000);
  const rounded =
    value < 10000 ? Math.round((value / 1000) * 10) / 10 : scaled;

  return `${String(rounded).replace('.', ',')} k`;
}

/** « 2026-12-07T20:04:11.000Z » → « 7 décembre 2026 » */
export function formatPublishedTime(
  iso: string | undefined,
  locale = 'fr-FR',
): string {
  if (!iso) return '';
  const date = new Date(iso);
  if (Number.isNaN(date.getTime())) return '';
  return date.toLocaleDateString(locale, {
    day: 'numeric',
    month: 'long',
    year: 'numeric',
  });
}

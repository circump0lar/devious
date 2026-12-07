/**
 * Pure query-string helpers, separated from the network code so they can be
 * unit tested with the Node test runner.
 */

export type QueryParams = Record<string, string | number | boolean | undefined | null>;

/** Serialise params, skipping empty values. */
export function buildQueryString(params: QueryParams): string {
  const parts: string[] = [];
  for (const [key, value] of Object.entries(params)) {
    if (value === undefined || value === null || value === '') continue;
    parts.push(`${encodeURIComponent(key)}=${encodeURIComponent(String(value))}`);
  }
  return parts.join('&');
}

/**
 * Parse the query string (or fragment) of a redirect URL such as
 * `devious://oauth2redirect?code=abc&state=xyz`.
 */
export function parseUrlParams(url: string): Record<string, string> {
  const queryIndex = url.indexOf('?');
  const hashIndex = url.indexOf('#');

  let raw = '';
  if (queryIndex !== -1) {
    raw = url.slice(queryIndex + 1);
  } else if (hashIndex !== -1) {
    raw = url.slice(hashIndex + 1);
  }
  // A fragment can follow the query string; the OAuth response never needs it.
  raw = raw.split('#')[0];

  const result: Record<string, string> = {};
  for (const pair of raw.split('&')) {
    if (!pair) continue;
    const eq = pair.indexOf('=');
    const key = decodeURIComponent(eq === -1 ? pair : pair.slice(0, eq));
    const value =
      eq === -1 ? '' : decodeURIComponent(pair.slice(eq + 1).replace(/\+/g, ' '));
    result[key] = value;
  }
  return result;
}

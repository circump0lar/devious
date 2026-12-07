import { API_BASE, USER_AGENT } from './oauth';
import { buildQueryString, type QueryParams } from './query';
import type { Deviation, DeviationFeed, Whoami } from './types';

export type BrowseKind = 'home' | 'newest' | 'popular';

export class ApiError extends Error {
  readonly status: number;

  constructor(message: string, status = 0) {
    super(message);
    this.name = 'ApiError';
    this.status = status;
  }
}

async function apiGet<T>(
  path: string,
  params: QueryParams,
  token: string,
): Promise<T> {
  const query = buildQueryString(params);
  const url = `${API_BASE}${path}${query ? `?${query}` : ''}`;

  let response: Response;
  try {
    response = await fetch(url, {
      headers: {
        Accept: 'application/json',
        Authorization: `Bearer ${token}`,
        'User-Agent': USER_AGENT,
      },
    });
  } catch {
    throw new ApiError('Impossible de joindre DeviantArt. Vérifie ta connexion.');
  }

  if (response.status === 401) {
    throw new ApiError('Session expirée, reconnecte-toi.', 401);
  }
  if (!response.ok) {
    throw new ApiError(`DeviantArt a répondu ${response.status}.`, response.status);
  }

  const payload = (await response.json()) as Record<string, unknown> & T;

  const errorCode = payload.error_code;
  if (typeof errorCode === 'number' && errorCode !== 0) {
    const description =
      (payload.error_description as string | undefined) ??
      `Erreur API ${errorCode}.`;
    throw new ApiError(description, response.status);
  }

  return payload;
}

export function fetchBrowse(
  kind: BrowseKind,
  offset: number,
  limit: number,
  token: string,
): Promise<DeviationFeed> {
  return apiGet<DeviationFeed>(`/browse/${kind}`, { offset, limit }, token);
}

export function fetchTagFeed(
  tag: string,
  offset: number,
  limit: number,
  token: string,
): Promise<DeviationFeed> {
  return apiGet<DeviationFeed>(
    '/browse/tags',
    { tag, offset, limit },
    token,
  );
}

export function fetchDeviation(id: string, token: string): Promise<Deviation> {
  return apiGet<Deviation>(`/deviation/${encodeURIComponent(id)}`, {}, token);
}

export function fetchWhoami(token: string): Promise<Whoami> {
  return apiGet<Whoami>('/user/whoami', {}, token);
}

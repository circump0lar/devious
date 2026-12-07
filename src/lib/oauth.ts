import * as Crypto from 'expo-crypto';

import { base64ToBase64Url, bytesToBase64Url } from './base64';
import { buildQueryString, parseUrlParams } from './query';

export const AUTHORIZE_URL = 'https://www.deviantart.com/oauth2/authorize';
export const TOKEN_URL = 'https://www.deviantart.com/oauth2/token';
export const API_BASE = 'https://www.deviantart.com/api/v1/oauth2';

/** The API rejects clients that do not identify themselves. */
export const USER_AGENT = 'Devious/1.0 (Android; third-party DeviantArt client)';

export class OAuthError extends Error {
  constructor(message: string) {
    super(message);
    this.name = 'OAuthError';
  }
}

export type TokenSet = {
  access_token: string;
  refresh_token?: string;
  token_type?: string;
  expires_in?: number;
  scope?: string;
  status?: string;
};

export type RedirectResult = {
  code?: string;
  state?: string;
  error?: string;
  errorDescription?: string;
};

/** PKCE code verifier: 48 random bytes → 64 base64url chars (RFC 7636: 43–128). */
export function createCodeVerifier(): string {
  return bytesToBase64Url(Crypto.getRandomBytes(48));
}

export function createState(): string {
  return bytesToBase64Url(Crypto.getRandomBytes(16));
}

/** `BASE64URL(SHA256(verifier))`, the only method DeviantArt accepts. */
export async function createCodeChallenge(verifier: string): Promise<string> {
  const digest = await Crypto.digestStringAsync(
    Crypto.CryptoDigestAlgorithm.SHA256,
    verifier,
    { encoding: Crypto.CryptoEncoding.BASE64 },
  );
  return base64ToBase64Url(digest);
}

export function buildAuthorizeUrl(input: {
  clientId: string;
  redirectUri: string;
  codeChallenge: string;
  state: string;
  scopes: string[];
}): string {
  const query = buildQueryString({
    response_type: 'code',
    client_id: input.clientId,
    redirect_uri: input.redirectUri,
    scope: input.scopes.join(' '),
    state: input.state,
    code_challenge: input.codeChallenge,
    code_challenge_method: 'S256',
  });
  return `${AUTHORIZE_URL}?${query}`;
}

export function parseRedirectUrl(url: string): RedirectResult {
  const params = parseUrlParams(url);
  return {
    code: params.code,
    state: params.state,
    error: params.error,
    errorDescription: params.error_description,
  };
}

async function postTokenRequest(body: Record<string, string>): Promise<TokenSet> {
  let response: Response;
  try {
    response = await fetch(TOKEN_URL, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/x-www-form-urlencoded',
        Accept: 'application/json',
        'User-Agent': USER_AGENT,
      },
      body: buildQueryString(body),
    });
  } catch {
    throw new OAuthError('Impossible de joindre DeviantArt. Vérifie ta connexion.');
  }

  const text = await response.text();
  let payload: Record<string, unknown>;
  try {
    payload = JSON.parse(text) as Record<string, unknown>;
  } catch {
    throw new OAuthError(
      `Réponse illisible du serveur d'authentification (${response.status}).`,
    );
  }

  const errorDescription =
    (payload.error_description as string | undefined) ??
    (payload.error as string | undefined);

  if (!response.ok || payload.status === 'error' || !payload.access_token) {
    throw new OAuthError(
      errorDescription ?? `Échec de l'authentification (${response.status}).`,
    );
  }

  return payload as unknown as TokenSet;
}

export function exchangeCode(input: {
  clientId: string;
  code: string;
  codeVerifier: string;
  redirectUri: string;
}): Promise<TokenSet> {
  return postTokenRequest({
    grant_type: 'authorization_code',
    client_id: input.clientId,
    code: input.code,
    code_verifier: input.codeVerifier,
    redirect_uri: input.redirectUri,
  });
}

export function refreshAccessToken(input: {
  clientId: string;
  refreshToken: string;
}): Promise<TokenSet> {
  return postTokenRequest({
    grant_type: 'refresh_token',
    client_id: input.clientId,
    refresh_token: input.refreshToken,
  });
}

/** Access tokens live one hour; refresh tokens three months. */
export function expiresAtFrom(tokens: TokenSet): number {
  const lifetime = typeof tokens.expires_in === 'number' ? tokens.expires_in : 3600;
  return Date.now() + lifetime * 1000;
}

import * as Linking from 'expo-linking';
import * as WebBrowser from 'expo-web-browser';
import {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useMemo,
  useRef,
  useState,
  type ReactNode,
} from 'react';

import { fetchWhoami } from './api';
import { CLIENT_ID, REDIRECT_URI, SCOPES } from './config';
import * as oauth from './oauth';
import {
  clearSession,
  loadSession,
  saveSession,
  type StoredSession,
} from './storage';
import type { Whoami } from './types';

type AuthUser = Whoami['user'];

type AuthState =
  | { status: 'loading' }
  | { status: 'signed-out' }
  | { status: 'signed-in'; session: StoredSession; user: AuthUser };

type AuthContextValue = {
  state: AuthState;
  signIn: () => Promise<void>;
  signOut: () => Promise<void>;
  getAccessToken: () => Promise<string>;
};

const AuthContext = createContext<AuthContextValue | null>(null);

const REFRESH_MARGIN_MS = 60_000;

export function AuthProvider({ children }: { children: ReactNode }) {
  const [state, setState] = useState<AuthState>({ status: 'loading' });
  const sessionRef = useRef<StoredSession | null>(null);

  const applyTokens = useCallback((tokens: oauth.TokenSet) => {
    const session: StoredSession = {
      accessToken: tokens.access_token,
      refreshToken: tokens.refresh_token,
      expiresAt: oauth.expiresAtFrom(tokens),
    };
    sessionRef.current = session;
    return session;
  }, []);

  const refreshIfNeeded = useCallback(
    async (session: StoredSession): Promise<StoredSession> => {
      const stillFresh =
        session.expiresAt === null ||
        session.expiresAt - Date.now() > REFRESH_MARGIN_MS;
      if (stillFresh) return session;

      if (!session.refreshToken) {
        throw new oauth.OAuthError('Session expirée, reconnecte-toi.');
      }

      const tokens = await oauth.refreshAccessToken({
        clientId: CLIENT_ID,
        refreshToken: session.refreshToken,
      });
      const next = applyTokens(tokens);
      if (!next.refreshToken) next.refreshToken = session.refreshToken;
      await saveSession(next);
      return next;
    },
    [applyTokens],
  );

  const getAccessToken = useCallback(async (): Promise<string> => {
    const current = sessionRef.current;
    if (!current) throw new oauth.OAuthError('Connecte-toi pour continuer.');

    const refreshed = await refreshIfNeeded(current);
    if (refreshed !== current) {
      sessionRef.current = refreshed;
      setState((previous) =>
        previous.status === 'signed-in'
          ? { ...previous, session: refreshed }
          : previous,
      );
    }
    return refreshed.accessToken;
  }, [refreshIfNeeded]);

  // Restore a previous session, then confirm it is still valid.
  useEffect(() => {
    let cancelled = false;

    (async () => {
      const stored = await loadSession();
      if (cancelled) return;

      if (!stored) {
        setState({ status: 'signed-out' });
        return;
      }

      sessionRef.current = stored;
      try {
        const session = await refreshIfNeeded(stored);
        sessionRef.current = session;
        const whoami = await fetchWhoami(session.accessToken);
        if (cancelled) return;
        setState({ status: 'signed-in', session, user: whoami.user });
      } catch {
        sessionRef.current = null;
        await clearSession();
        if (!cancelled) setState({ status: 'signed-out' });
      }
    })();

    return () => {
      cancelled = true;
    };
  }, [refreshIfNeeded]);

  const signIn = useCallback(async () => {
    if (!CLIENT_ID) {
      throw new oauth.OAuthError(
        "Aucun client id configuré. Renseigne expo.extra.deviantartClientId dans app.json.",
      );
    }

    const codeVerifier = oauth.createCodeVerifier();
    const codeChallenge = await oauth.createCodeChallenge(codeVerifier);
    const requestState = oauth.createState();

    const authorizeUrl = oauth.buildAuthorizeUrl({
      clientId: CLIENT_ID,
      redirectUri: REDIRECT_URI,
      codeChallenge,
      state: requestState,
      scopes: SCOPES,
    });

    const result = await WebBrowser.openAuthSessionAsync(
      authorizeUrl,
      REDIRECT_URI,
    );

    if (result.type !== 'success') {
      throw new oauth.OAuthError('Connexion annulée.');
    }

    const redirect = oauth.parseRedirectUrl(result.url);

    if (redirect.error) {
      throw new oauth.OAuthError(
        redirect.errorDescription ?? `Autorisation refusée (${redirect.error}).`,
      );
    }
    if (redirect.state !== requestState) {
      throw new oauth.OAuthError('Réponse inattendue : état OAuth invalide.');
    }
    if (!redirect.code) {
      throw new oauth.OAuthError("DeviantArt n'a pas renvoyé de code d'autorisation.");
    }

    const tokens = await oauth.exchangeCode({
      clientId: CLIENT_ID,
      code: redirect.code,
      codeVerifier,
      redirectUri: REDIRECT_URI,
    });

    const session = applyTokens(tokens);
    const whoami = await fetchWhoami(session.accessToken);
    await saveSession(session);
    setState({ status: 'signed-in', session, user: whoami.user });
  }, [applyTokens]);

  const signOut = useCallback(async () => {
    sessionRef.current = null;
    await clearSession();
    setState({ status: 'signed-out' });
  }, []);

  const value = useMemo<AuthContextValue>(
    () => ({ state, signIn, signOut, getAccessToken }),
    [state, signIn, signOut, getAccessToken],
  );

  return <AuthContext.Provider value={value}>{children}</AuthContext.Provider>;
}

export function useAuth(): AuthContextValue {
  const context = useContext(AuthContext);
  if (!context) {
    throw new Error('useAuth doit être utilisé dans un AuthProvider.');
  }
  return context;
}

/** Opens the authorisation page in a browser tab and returns to the app. */
export async function openDeveloperPortal(): Promise<void> {
  await Linking.openURL('https://www.deviantart.com/studio/apps');
}

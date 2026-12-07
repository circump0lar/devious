import * as SecureStore from 'expo-secure-store';

const SESSION_KEY = 'devious.session.v1';

export type StoredSession = {
  accessToken: string;
  refreshToken?: string;
  /** Epoch milliseconds, or null when the server did not say. */
  expiresAt: number | null;
};

export async function loadSession(): Promise<StoredSession | null> {
  try {
    const raw = await SecureStore.getItemAsync(SESSION_KEY);
    if (!raw) return null;
    const parsed = JSON.parse(raw) as StoredSession;
    if (!parsed?.accessToken) return null;
    return parsed;
  } catch {
    // A corrupt or unreadable entry just means "not signed in".
    return null;
  }
}

export async function saveSession(session: StoredSession): Promise<void> {
  await SecureStore.setItemAsync(SESSION_KEY, JSON.stringify(session));
}

export async function clearSession(): Promise<void> {
  try {
    await SecureStore.deleteItemAsync(SESSION_KEY);
  } catch {
    // Nothing useful to do if the keychain refuses to delete.
  }
}

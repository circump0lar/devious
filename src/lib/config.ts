import Constants from 'expo-constants';
import * as Linking from 'expo-linking';

type Extra = { deviantartClientId?: string };

const extra = (Constants.expoConfig?.extra ?? {}) as Extra;

/**
 * The OAuth client id of the "public" application registered at
 * https://www.deviantart.com/studio/apps — public clients have no secret,
 * PKCE is what proves the token request comes from us.
 * Fill it in `app.json` → `expo.extra.deviantartClientId`.
 */
export const CLIENT_ID = (extra.deviantartClientId ?? '').trim();

export const IS_CONFIGURED = CLIENT_ID.length > 0;

/** Must be whitelisted verbatim in the DeviantArt app registration. */
export const REDIRECT_PATH = 'oauth2redirect';
export const REDIRECT_URI = Linking.createURL(REDIRECT_PATH);

export const SCOPES = ['basic', 'browse', 'user'];

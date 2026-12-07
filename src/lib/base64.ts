/**
 * Base64url helpers (RFC 4648 §5, unpadded) used by the PKCE dance.
 * Kept dependency-free so they can be unit tested outside React Native.
 */

const ALPHABET =
  'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_';

/** Encode raw bytes as an unpadded base64url string. */
export function bytesToBase64Url(bytes: Uint8Array): string {
  let out = '';

  for (let i = 0; i < bytes.length; i += 3) {
    const b0 = bytes[i];
    const b1 = i + 1 < bytes.length ? bytes[i + 1] : undefined;
    const b2 = i + 2 < bytes.length ? bytes[i + 2] : undefined;

    out += ALPHABET[b0 >> 2];
    out += ALPHABET[((b0 & 0x03) << 4) | ((b1 ?? 0) >> 4)];
    if (b1 === undefined) break;

    out += ALPHABET[((b1 & 0x0f) << 2) | ((b2 ?? 0) >> 6)];
    if (b2 === undefined) break;

    out += ALPHABET[b2 & 0x3f];
  }

  return out;
}

/**
 * Translate standard padded base64 (what `expo-crypto` returns) into the
 * unpadded base64url alphabet the PKCE spec requires.
 */
export function base64ToBase64Url(base64: string): string {
  return base64.replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

import type { Deviation, DeviationMedia } from './types';

/**
 * DeviantArt moved image delivery to a `media` object: a base URI, one entry
 * per available size, and signed tokens. The URL for a size is the base URI
 * plus that size's transformation suffix, plus a `token` query parameter that
 * only authorises the exact path it was minted for.
 *
 * Older deviations instead carry ready-made URLs in `content` / `preview` /
 * `thumbs`, and multi-image submissions sometimes omit `content` entirely, so
 * every lookup has a fallback chain.
 */
export function buildMediaUrl(
  media: DeviationMedia | undefined,
  preferredTypes: string[] = ['fullview', 'preview'],
): string | null {
  if (!media?.baseUri) return null;

  const types = media.types ?? [];
  const tokens = Array.isArray(media.token)
    ? media.token
    : media.token
      ? [media.token]
      : [];

  for (const name of preferredTypes) {
    const type = types.find((entry) => entry.t === name);
    if (!type) continue;

    let url = media.baseUri;
    if (type.c) {
      url += type.c.replace('<prettyName>', media.prettyName ?? '');
    }

    if (tokens.length > 0) {
      const index =
        typeof type.r === 'number' && type.r >= 0 && type.r < tokens.length
          ? type.r
          : 0;
      url += `${url.includes('?') ? '&' : '?'}token=${tokens[index]}`;
    }

    return url;
  }

  return null;
}

function largestThumb(deviation: Deviation): string | null {
  const thumbs = deviation.thumbs ?? [];
  if (thumbs.length === 0) return null;

  const best = thumbs.reduce((widest, thumb) =>
    thumb.width > widest.width ? thumb : widest,
  );
  return best.src || null;
}

/**
 * Best available image URL for a deviation.
 * `thumb` is for grids, `full` for the detail view.
 */
export function deviationImageUrl(
  deviation: Deviation,
  size: 'thumb' | 'full' = 'full',
): string | null {
  if (size === 'full') {
    const fullFromMedia = buildMediaUrl(deviation.media, [
      'fullview',
      'original',
    ]);
    if (fullFromMedia) return fullFromMedia;
    if (deviation.content?.src) return deviation.content.src;

    const previewFromMedia = buildMediaUrl(deviation.media, ['preview']);
    if (previewFromMedia) return previewFromMedia;
    if (deviation.preview?.src) return deviation.preview.src;
    if (deviation.social_preview?.src) return deviation.social_preview.src;
  }

  const thumb = largestThumb(deviation);
  if (thumb) return thumb;

  if (deviation.preview?.src) return deviation.preview.src;
  if (deviation.content?.src) return deviation.content.src;
  return buildMediaUrl(deviation.media, ['preview', 'fullview']);
}

/** Aspect ratio (width / height) for a grid tile, defaulting to square. */
export function deviationAspectRatio(deviation: Deviation): number {
  const source =
    deviation.thumbs?.[0] ?? deviation.preview ?? deviation.content;
  if (!source?.width || !source.height) return 1;
  return source.width / source.height;
}

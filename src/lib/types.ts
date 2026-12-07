/** Subset of the DeviantArt API v1 (20240701) objects this client consumes. */

export type DeviantArtUser = {
  userid: string;
  username: string;
  usericon: string;
  type?: string;
  is_watching?: boolean;
  /** Only present on /user/whoami. */
  mature_content?: boolean;
  email?: string;
};

export type DeviationImage = {
  src: string;
  width: number;
  height: number;
  transparency?: boolean;
  filesize?: number;
};

/** Entry of the newer `media` object; `c` is the CDN transformation suffix. */
export type DeviationMediaType = {
  t: string;
  c?: string;
  h?: number;
  w?: number;
  /** Index into `media.token` that signs this exact path. */
  r?: number;
};

export type DeviationMedia = {
  baseUri?: string;
  token?: string[] | string;
  prettyName?: string;
  types?: DeviationMediaType[];
};

export type Deviation = {
  deviationid: string;
  url?: string;
  title: string;
  category?: string;
  category_path?: string;
  author?: DeviantArtUser;
  stats?: { comments: number; favourites: number };
  published_time?: string;
  allows_comments?: boolean;
  is_deleted?: boolean;
  is_published?: boolean;
  is_blocked?: boolean;
  is_favourited?: boolean;
  is_mature?: boolean;
  is_downloadable?: boolean;
  download_filesize?: number;
  excerpt?: string;
  social_preview?: DeviationImage;
  preview?: DeviationImage;
  content?: DeviationImage;
  thumbs?: DeviationImage[];
  videos?: { src: string; quality: string; duration?: number }[];
  media?: DeviationMedia;
  daily_deviation?: { body: string; time: string; giver: DeviantArtUser };
};

export type DeviationFeed = {
  has_more: boolean | null;
  next_offset: number | null;
  results: Deviation[];
  error_code?: number;
};

export type ApiSession = {
  user: { userid: string; username: string; usericon: string };
  counts: { feedback: number; notes: number };
  chat_enabled?: boolean;
};

export type Whoami = ApiSession;

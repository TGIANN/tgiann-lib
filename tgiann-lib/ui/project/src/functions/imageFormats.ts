/** Still picture formats the image packs may hold (pictures taken in game are AVIF or WebP, a server owner's own ones
 * may be PNG). A picture is looked for in each of them, the likeliest first, and the format it loaded in is kept
 * (localStorage), so a pack costs one request per picture once it has been seen. */
export const IMAGE_FORMATS = ["webp", "avif", "png"] as const;
export type ImageFormat = (typeof IMAGE_FORMATS)[number];

const STORAGE_KEY = "imageFormats";
/** Pictures whose format differs from their folder's; past this the oldest are dropped */
const MAX_EXCEPTIONS = 2000;
/** folder/ + name, format, ?query */
const PICTURE = /^(.*\/)([^/?#]+)\.(webp|avif|png)(\?[^#]*)?$/i;
/** Image pack files served by the game (and the browser mock's relative folders); other hosts are left as they are */
const LOCAL = /^(https:\/\/cfx-nui-|nui:\/\/|\.{0,2}\/)/i;

export const isImageFormat = (value: unknown): value is ImageFormat => typeof value === "string" && (IMAGE_FORMATS as readonly string[]).includes(value);

interface Stored {
  folders: Record<string, ImageFormat>;
  pictures: Record<string, ImageFormat>;
}

function readStored(): Stored {
  const out: Stored = { folders: {}, pictures: {} };
  try {
    const parsed: unknown = JSON.parse(localStorage.getItem(STORAGE_KEY) ?? "{}");
    if (typeof parsed !== "object" || parsed === null) return out;
    const { folders, pictures } = parsed as Record<string, unknown>;
    for (const [key, target] of [[folders, out.folders], [pictures, out.pictures]] as const) {
      if (typeof key !== "object" || key === null) continue;
      for (const [name, format] of Object.entries(key)) if (isImageFormat(format)) target[name] = format;
    }
  } catch {
    // unreadable: start over
  }
  return out;
}

const stored = readStored();
/** picture (folder + name) -> format it loaded in; seeded with the stored exceptions */
const byPicture = new Map<string, ImageFormat>(Object.entries(stored.pictures));
const folderCounts = new Map<string, Record<ImageFormat, number>>();
/** URLs that loaded in no format this session: shown as missing at once */
const missing = new Set<string>();

/** "…/images/x" is in "…/images/", "…/images/craft/x" is not */
const inFolder = (picture: string, folder: string) => picture.startsWith(folder) && !picture.slice(folder.length).includes("/");

let saveTimer: ReturnType<typeof setTimeout> | undefined;
/** One write a second at most: a grid filling up changes the store many times in a row */
function save() {
  if (saveTimer !== undefined) return;
  saveTimer = setTimeout(() => {
    saveTimer = undefined;
    try {
      localStorage.setItem(STORAGE_KEY, JSON.stringify(stored));
    } catch {
      // storage full or blocked: kept for this session only
    }
  }, 1000);
}

/**
 * Every format of a picture URL ("…/x.webp?v=2"), the likeliest first.
 * - A real file name (an item's `image` field, a saved record path): the format it loaded in before, else its own
 *   extension. Only image pack files get the other formats; any other URL comes back alone.
 * - A guessed name (`guess`: names written `.webp` by convention, catalog and clothing pictures): the format it loaded
 *   in before, else the format this client saw most in the folder, else the given format (the server's count of the
 *   pack, used until the client has seen the folder), else WebP.
 * The URL's own extension keeps its case.
 */
export function imageCandidates(url: string, guess?: true | ImageFormat): string[] {
  const match = PICTURE.exec(url);
  if (!match || (!guess && !LOCAL.test(url))) return [url];
  const [, folder, name, ext, query = ""] = match;
  const own = ext.toLowerCase();
  let first = byPicture.get(folder + name);
  if (!first && !guess) first = isImageFormat(own) ? own : "webp";
  if (!first) first = stored.folders[folder] ?? (guess === true ? undefined : guess) ?? "webp";
  return [first, ...IMAGE_FORMATS.filter((format) => format !== first)].map(
    (format) => `${folder}${name}.${format === own ? ext : format}${query}`,
  );
}

/** A picture loaded (an img's onLoad): its format is tried first from now on, in this session and the next */
export function rememberImage(url: string) {
  const match = PICTURE.exec(url);
  if (!match) return;
  const [, folder, name, ext] = match;
  const format = ext.toLowerCase();
  const key = folder + name;
  if (!isImageFormat(format) || byPicture.get(key) === format) return;
  byPicture.set(key, format);

  // the stored format starts with one vote, so a session's first odd picture does not flip it
  const counts = folderCounts.get(folder) ?? { webp: 0, avif: 0, png: 0 };
  const current = stored.folders[folder];
  if (!folderCounts.has(folder) && current) counts[current] = 1;
  counts[format]++;
  folderCounts.set(folder, counts);
  // a tie keeps the folder's current format
  const most = IMAGE_FORMATS.reduce((best, f) => (counts[f] > counts[best] ? f : best), current ?? format);
  let changed = most !== current;
  stored.folders[folder] = most;
  // the folder's format changed: its pictures in the new format are no longer exceptions, the ones seen in the old
  // format this session are
  if (current && most !== current) {
    for (const [name, value] of Object.entries(stored.pictures)) if (value === most && inFolder(name, folder)) delete stored.pictures[name];
    for (const [name, value] of byPicture) if (value !== most && inFolder(name, folder) && name !== key) stored.pictures[name] = value;
  }

  if (key in stored.pictures) {
    delete stored.pictures[key]; // re-added last, so the cap drops the oldest
    changed = true;
  }
  if (format !== most) {
    stored.pictures[key] = format;
    changed = true;
    const names = Object.keys(stored.pictures);
    for (let i = 0; i < names.length - MAX_EXCEPTIONS; i++) delete stored.pictures[names[i]];
  }
  // a picture in its folder's format changes nothing stored
  if (changed) save();
}

/** onLoad of an img showing one of the candidates */
export const rememberLoaded = (event: { currentTarget: HTMLImageElement }) => rememberImage(event.currentTarget.currentSrc || event.currentTarget.src);

/** No candidate of this picture loaded: later views show it as missing without asking again (until the UI reloads) */
export const markImageMissing = (url: string) => missing.add(url);
export const isImageMissing = (url: string) => missing.has(url);

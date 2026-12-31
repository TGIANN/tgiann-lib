/** Admin lib: the schema a script sends (AdminPanel.Define) and the data around it. */

export type Rec = Record<string, unknown>;

/** Text shown in the panel: a template string ("{bench|ref:bench}") or a language key with arguments. */
export type Text = string | { lang: string; args?: Text[] };

export interface DataSpec {
  type: string;
  optional?: boolean;
  min?: number;
  max?: number;
  file?: string;
  fields?: Record<string, DataSpec>;
  of?: DataSpec;
  by?: string;
  variants?: Record<string, Record<string, DataSpec>>;
}

export interface FileSpec {
  path: string;
  /** records: keyed list; settings: one object stored as the record "main" */
  kind: "records" | "settings";
  sync: "all" | "admin";
  /** script: the script keeps the records (all sent with the snapshot); remote: rows of a big database table, asked
   *  for one page at a time (AdminPanel.OnQuery) and fetched fresh when opened (AdminPanel.OnFetch) */
  store?: "script" | "remote";
  keyMax: number;
  /** Lua pattern of a record key (default "^[a-z0-9_]+$") */
  keyPattern?: string;
  labelPath?: string;
  /** the record's label is the label of the item named at this path (list rows show its picture) */
  labelItem?: string;
  sections: Record<string, DataSpec>;
  usedBy?: { file: string; path: string; err?: string }[];
  /** records matching this belong to the script: shown read only (the tab's lockText says why), the server refuses
   *  every patch to them */
  readOnlyIf?: ShowIf;
}

export interface Option {
  value: string | number | boolean;
  /** icon name (icons.ts) shown before the label */
  icon?: string;
  /** language key */
  label?: string;
  /** shown as is (lists from the script config) */
  text?: string;
  /** picture name, put into the {image} of a toggleTree image url */
  image?: string;
  /** list.filter: the records this row shows, instead of the value at the filter path being this option ("has a section") */
  when?: ShowIf;
  /** options under this one (toggleTree: the slots of a part category) */
  children?: Option[];
}

export interface ShowIf {
  path: string;
  equals?: unknown;
  notEquals?: unknown;
  /** the value is one of these / none of these */
  in?: unknown[];
  notIn?: unknown[];
  /** true: shows while the value is not set (absent, null or ""), the opposite of the truthy check */
  empty?: boolean;
  /** a second condition that must hold too */
  and?: ShowIf;
}

/** A condition on a record: equals / notEquals / in / notIn / empty, or truthy when none is given. */
export function matches(cond: ShowIf, record: unknown, get: (path: string) => unknown = (p) => getPath(record, p)): boolean {
  if (cond.and && !matches(cond.and, record, get)) return false;
  const v = get(cond.path);
  if ("equals" in cond) return v === cond.equals;
  if ("notEquals" in cond) return v !== cond.notEquals;
  if (cond.in) return cond.in.includes(v);
  if (cond.notIn) return !cond.notIn.includes(v);
  if (cond.empty) return v === undefined || v === null || v === "";
  return !!v;
}

function getPath(obj: unknown, path: string): unknown {
  let v: unknown = obj;
  for (const part of path.split(".")) {
    if (v === null || typeof v !== "object") return undefined;
    v = (v as Rec)[part];
  }
  return v;
}

/** Items offered first in an item search: names found at these paths of the record ("[]" walks a list: "recipes[].item");
 *  counts: paths whose names are counted ("on {0}"); label: language key of the group header */
export interface ItemSuggest {
  paths?: string[];
  counts?: string[];
  label?: string;
  /** names in the records the record points at: every key at refs (of each via row) is a record of file, its names at
   *  paths are taken, minus the via row's exclude list (a station's global sets without its disabled items) */
  refs?: { via?: string; refs: string; file: string; paths: string[]; exclude?: string }[];
}

/** Item names above a list to add in one click (paths of the record, every record of files); title: language key
 *  of the block, {0} = count (without it only the item search offers them) */
export interface ListSuggest extends ItemSuggest {
  title?: string;
  desc?: string;
  files?: { file: string; paths: string[] }[];
  addAll?: boolean;
}

/** Rows a list takes over from referenced records (a preset's rows), shown read only with an Override button */
export interface ListInherited {
  /** list path of the record whose entries hold refs / exclude (else the record itself) */
  via?: string;
  /** path of the referenced keys (inside each via entry, or the record) */
  refs: string;
  /** names list (inside the via entry, or the record) of row keys not taken over */
  exclude?: string;
  file: string;
  /** list path inside the referenced record */
  rows: string;
  /** row field naming the row (an item) */
  key: string;
  /** language key of the lock badge, {0} = source labels */
  badge: string;
  /** language key of the badge on an own row that replaces an inherited one, {0} = source labels */
  overrides: string;
}

/** A kind of row a list adds (a class rule or a model rule): a click on Add asks which one; value is merged over newRow */
export interface ListAddChoice {
  /** language keys */
  label: string;
  desc?: string;
  icon?: string;
  value: Rec;
}

/** Where a toggle card's default comes from: a referenced record (file + keyPath), or without file a path of the same
 *  context; root: a path of the editor's record (a list row's sub editor copying a section of the record); pick: only
 *  these keys of an object value are copied */
export interface DefaultFrom {
  file?: string;
  keyPath?: string;
  path: string;
  root?: boolean;
  pick?: string[];
}

interface FieldBase {
  path: string;
  label?: string;
  hint?: string;
  hintArgs?: Text[];
  showIf?: ShowIf;
  /** shown under the card's "Advanced settings" disclosure */
  advanced?: boolean;
}

export type FieldSpec =
  /** link: a "Find" button next to the box opens this page in the player's browser (Font Awesome icon names) */
  | (FieldBase & { widget: "text"; max?: number; mono?: boolean; placeholder?: string; check?: "model" | "animDict"; link?: string; iconPreview?: boolean })
  /** a text per language of the script ({ tr, en }), one box per language; players see the server language */
  | (FieldBase & { widget: "langText"; max?: number; placeholder?: string })
  /** examples: the stored value times each base, shown next to the stepper (a share of the vehicle price as money) */
  /** zeroEmpty: 0 is stored as absent (absent shows 0); default: shown while absent (the runtime's own default) instead of min */
  | (FieldBase & { widget: "number"; min?: number; max?: number; step?: number; decimals?: number; unit?: string; scale?: number; integer?: boolean; examples?: { values: number[]; unit?: string }; zeroEmpty?: boolean; default?: number })
  /** teleport: a Teleport icon next to the switch, for a thing that stands somewhere (the script's OnTeleport answers the path) */
  | (FieldBase & { widget: "switch"; on?: unknown; off?: unknown; defaultOn?: boolean; clear?: boolean; teleport?: boolean })
  /** manage: a link under the open list to the tab (and card title) where its options are made ("Edit classes") */
  /** extra: fixed options shown before the source's list (an enum with file + values: "none" next to the records) */
  /** custom: a typed name the list lacks can be used (a gang on a framework that has no list); valuePath: with
   *  records:<file> the stored value is this path of the record instead of its key; fromRecord: options are the rows of
   *  a list of the editor's record (a shop's categories); gradesOf: path of the job in this context, options are its grades;
   *  uses: at the right of an option one icon for every one of these paths of the record that holds it now (where it is used); above five one icon and the number */
  | (FieldBase & { widget: "select"; options?: Option[]; source?: string; none?: string; where?: ShowIf; manage?: { tab: string; card?: string; label: string }; extra?: Option[]; custom?: boolean; valuePath?: string; fromRecord?: { path: string; value?: string; label?: string }; gradesOf?: string; uses?: { icon: string; paths: string[] } })
  /** filter: Lua pattern the lower cased item name must match to be listed ("^weapon_"); typed names are still allowed */
  /** clearable: a button removes the pick (an optional item) */
  | (FieldBase & { widget: "item"; suggest?: ItemSuggest; filter?: string; clearable?: boolean })
  /** one game model from a client lookup (model -> label), with its picture: image = url with {value}, icon = fallback */
  /** source "peds": the FiveM docs ped model list (peds.json) instead of a lookup, with the docs pictures */
  | (FieldBase & { widget: "model"; lookup?: string; source?: "peds"; image?: string; icon?: string })
  | (FieldBase & { widget: "chips"; source: "jobs" | "gangs" | "panels" | "items"; suggest?: ListSuggest })
  /** free names typed one by one (command names, vehicle models), stored as a name list */
  | (FieldBase & { widget: "tags"; max?: number; itemMax?: number; mono?: boolean; placeholder?: string })
  /** textPath: a short text per ticked name, kept in a map at that path (an account's symbol) */
  | (FieldBase & { widget: "checklist"; source: "accounts" | `options:${string}`; textPath?: string; textMax?: number; textPlaceholder?: string })
  /** several values picked from a searchable list (select sources), kept in the order picked */
  /** custom: a typed name the list lacks can be added; valuePath: as select */
  /** sortable: the picked rows are dragged into order (a short list, kept in the order shown) */
  | (FieldBase & { widget: "picks"; source: string; max?: number; numbered?: boolean; custom?: boolean; valuePath?: string; sortable?: boolean })
  /** numbered tiles like inventory slots, a click turns one on or off; stored as a list of numbers as text; icon: drawn on an on tile */
  | (FieldBase & { widget: "slots"; count?: number; icon?: string; onText?: string; offText?: string })
  /** what something costs, stored as text: "free", a money amount or an item name */
  | (FieldBase & { widget: "cost" })
  /** the grades of the job at the path `job` of this context as switches (none = every grade), typed when the framework has no list */
  | (FieldBase & { widget: "grades"; job: string; max?: number })
  /** switches over a tree of options (source "options:<key>", options with children) drawn as picture tiles; the names
   *  switched off are kept at path, a closed parent closes its children. image: url with {image} (option.image),
   *  imageFallback: picture name tried when one is missing. inherit: the starting state is the off names of the records
   *  referenced at refs (their names at path); a change is kept at path (off) or onPath (back on) and can be reset */
  /** a map cut into square tiles to pick from; lookup: script lookup "x_y" -> state; color: "#rrggbbaa", drawn over the map; seconds: what one tile takes, for
   *  the estimate; a button runs its action with values.tiles, the action may answer with the tiles that stay picked */
  | (FieldBase & {
      widget: "mapTiles";
      image: string;
      bounds: { minX: number; minY: number; maxX: number; maxY: number };
      tile: number;
      lookup: string;
      states: { value: string; label: string; color: string }[];
      seconds?: number;
      buttons: { action: string; button: string; icon?: string; hide?: boolean; confirm?: string; tone?: "primary" | "secondary" | "danger" }[];
    })
  /** a long list to pick from and run an action on (values.keys); rows: lookup key -> { label, sub? }, lookup: the keys that
   *  are done; seconds: what one takes, for the estimate; the action may answer with the keys that stay picked */
  | (FieldBase & {
      widget: "pickList";
      rows: string;
      lookup: string;
      doneLabel: string;
      openLabel: string;
      seconds?: number;
      buttons: { action: string; button: string; icon?: string; hide?: boolean; confirm?: string; tone?: "primary" | "secondary" | "danger" }[];
    })
  | (FieldBase & { widget: "toggleTree"; source: string; image?: string; imageFallback?: string; onPath?: string; inherit?: { refs: string; file: string; path: string } })
  | (FieldBase & { widget: "blip" })
  /** a ground marker { type, color { r g b a }, size, bob?, faceCamera? } picked from the FiveM marker pictures */
  | (FieldBase & { widget: "marker" })
  /** object: rows are objects whose point is row[coord] (inline fields and script actions per row, newRow starts a new one);
   *  heading false hides the w part (vec3 lists); clear: a "Clear all" button */
  /** points without a tool are placed with the freecam pick; prop: path of the model name (on the record) the pick
   *  ghost shows, so the admin places the very prop that will stand there */
  | (FieldBase & { widget: "points"; tool?: string; prop?: string; max?: number; heading?: boolean; clear?: boolean; object?: { coord: string; fields?: FieldSpec[]; actions?: { action: string; label: string; icon?: string; hide?: boolean }[]; newRow?: Rec } })
  /** one world point shown as text with Place (tool = the script's world editor, else the freecam pick) and Teleport */
  /** marker: path of the point's ground marker (a `marker` object beside the point, same parent): Place draws it live,
   *  R / F set its height (kept in the point z), the mouse wheel its size (saved with the point in one write) */
  /** ped: path of the ped object the point stands at ({ model, idle }, AdminPanel.Ped): Place shows that ped with its
   *  scenario / animation as the ghost, one metre above the stored ground point */
  /** player: a place the player is put (spawn, fitting room): Place shows the admin's own character as the ghost */
  | (FieldBase & { widget: "point"; mode?: "point" | "point4"; tool?: string; marker?: string; ped?: string; player?: boolean; prop?: string })
  /** number: the value is also typed next to the button (a distance set with a ring); clear: a bin button removes the value */
  | (FieldBase & { widget: "worldEdit"; tool: string; button: string; number?: { min?: number; max?: number; step?: number; decimals?: number; unit?: string }; clear?: boolean })
  /** a colour stored as { r, g, b } (0-255), picked on a square + hue bar or typed as hex; alpha adds an opacity (a, 0-255) */
  /** css: the value is a CSS colour string (typed, or picked on the square) */
  | (FieldBase & { widget: "color"; alpha?: boolean; css?: boolean })
  /** a CSS background string: one colour, a linear / radial gradient of two, an image url or raw CSS */
  | (FieldBase & { widget: "cssBackground" })
  /** a page of the script's own NUI (https://cfx-nui-<resource>/<page>), posted { type: "tgiAdminEmbed", value, row, root,
   *  key, records (of files), lookups } on load and on every change; height in vh */
  /** in a fill card the page takes the tab's height (added to the page as h=<vh>; the page leaves h out) */
  | (FieldBase & { widget: "embed"; page: string; height?: number; files?: string[]; viewport?: "screen" })
  /** crafting recipes: a list of { item, count?, inputs?: { item, count }[], extras?: { item, count }[] } */
  | (FieldBase & { widget: "recipes"; max?: number })
  /** a switch per record of file (keys kept at path) with the items found at items paths ("[]" walks lists); a click on
   *  an item toggles it in the exclude names list */
  | (FieldBase & { widget: "setItems"; file: string; exclude: string; items: string[] })
  /** Export / Import buttons: the value as JSON to copy, a pasted JSON object merged over it */
  /** list: the value is a list, an import is a JSON list that replaces it (otherwise a JSON object merged over the value) */
  | (FieldBase & { widget: "json"; title?: string; list?: boolean })
  /** Copy / Paste buttons for these keys of the object at path ("" = the list row of a sub editor): a tag's text and
   *  colours at once; one clipboard for every panel, a paste writes the keys both sides have */
  | (FieldBase & { widget: "clipboard"; keys: string[] })
  /** a character (online or offline) found by name, citizen id or server id; stores the citizen id, namePath the name */
  | (FieldBase & { widget: "player"; namePath?: string })
  /** runs a script action for the record (AdminPanel.OnAction); hide = the panel hides while it runs */
  /** confirm: a language key asked in a dialog before the action runs (what it changes, what is lost) */
  /** form: a dialog of local fields asked first (a ban: days, reason); its values go to the action as values.form.
   *  Every form field must be filled unless it is listed in `optional`; value = the starting values. */
  | (FieldBase & { widget: "action"; action: string; button: string; icon?: string; hide?: boolean; confirm?: string; tone?: "danger"; form?: { title: string; desc?: string; fields: FieldSpec[]; value?: Rec; optional?: string[] } })
  /** several script actions on one row (label + hint above); a button with whenLookup / whenNoLookup shows only while the
   *  script lookup has / has no entry for the record; off: a language key, the button stays and is disabled then with this
   *  as its tooltip; tone: primary (default) | secondary | danger. number: a stepper before the buttons that shows a script
   *  lookup and runs its action with values.value */
  | (FieldBase & {
      widget: "actions";
      buttons: { action: string; button: string; icon?: string; hide?: boolean; confirm?: string; tone?: "primary" | "secondary" | "danger"; whenLookup?: string; whenNoLookup?: string; off?: string }[];
      number?: { action: string; lookup: string; min?: number; max?: number; step?: number; decimals?: number; unit?: string };
    })
  /** a button to another tab (and card title) of the panel; gridList: that grid tab opens with this record as its price list */
  | (FieldBase & { widget: "link"; tab: string; button: string; icon?: string; card?: string; gridList?: boolean })
  /** two numbers of one object on one row ({ [minKey]: n, [maxKey]: n }, default min / max): a lowest and highest value;
   *  the other end follows so the lowest never passes the highest */
  | (FieldBase & { widget: "range"; min?: number; max?: number; step?: number; decimals?: number; integer?: boolean; unit?: string; minKey?: string; maxKey?: string; minLabel?: string; maxLabel?: string })
  /** a status line from a script lookup: lookups.custom[lookup][key ?? record key] = { text, args?, tone?: ok | warn | info } */
  | (FieldBase & { widget: "notice"; lookup: string; key?: string })
  /** facts of the record shown, never edited: label + value per row (format date: a database time stamp) */
  | (FieldBase & { widget: "facts"; rows: { label: string; path: string; mono?: boolean; format?: "date" }[] })
  /** clothes per gender ({ male?, female? } of AdminPanel.Outfit): "Take what I wear" (slots), "Try" on two peds, clear */
  | (FieldBase & { widget: "outfit"; slots?: { components?: number[]; props?: number[] } })
  /** a picture from a script lookup (lookups.custom[lookup][record key]); empty = shown when there is none */
  | (FieldBase & { widget: "image"; lookup: string; empty?: string })
  | (FieldBase & { widget: "coords"; mode?: "point" | "point4"; place?: boolean; moveHere?: boolean })
  | (FieldBase & { widget: "vec"; axes: { key: string; label: string }[]; step?: number; decimals?: number; unit?: string; limit?: number })
  | (FieldBase & { widget: "screen"; ratio?: number })
  | (FieldBase & { widget: "refs"; file: string })
  | (FieldBase & { widget: "backrefs"; file: string; refPath: string })
  | (FieldBase & { widget: "usedBy"; file: string; refPath: string; teleportPath?: string })
  /** unique: a row field no two rows share (its select hides taken values, Add stops when all are taken);
   *  rowLabel: a language key shown at the start of each row, {0} = the row number ("Level {0}") */
  /** detail: rows are summary rows (rowTitle / rowSub templates over the row, rowChips on the row) opening a sub editor;
   *  duplicate: a copy button per row; confirmRemove: a remove asks first; clearAll: a "Clear all" button; search: a search
   *  box over the rows; virtual: rows scroll in a virtual list; suggest: items offered first / to add in one click;
   *  inherited: rows taken over from referenced records */
  | (FieldBase & {
      widget: "list";
      rows: FieldSpec[];
      /** rows the script keeps (database rows shown with their actions): no Add, no remove */
      fixed?: boolean;
      addLabel: string;
      newRow: Rec;
      firstItem?: string;
      /** path of a text row typed before the row exists (Enter adds it, an empty text adds nothing) */
      firstText?: string;
      /** path of a select row asked for before the row exists (a job: a row without one is refused by the server);
       *  a value already in the list is not offered unless firstSelectRepeat */
      firstSelect?: string;
      /** Add opens a character search first: the picked citizen id goes to path, the name to namePath (a row of
       *  people, which the server refuses without one) */
      firstPlayer?: { path: string; namePath?: string };
      firstSelectRepeat?: boolean;
      /** Add runs this world tool first; its value at path starts the new row (cancel = no row) */
      firstTool?: { tool: string; path: string };
      max?: number;
      /** fewest rows the list keeps: at this count the rows lose their remove button (the schema's list min) */
      min?: number;
      empty?: string;
      unique?: string;
      rowLabel?: string;
      detail?: { title: Text; cards: CardSpec[] };
      rowTitle?: Text;
      rowSub?: Text;
      rowChips?: ChipSpec[];
      duplicate?: boolean;
      confirmRemove?: boolean;
      clearAll?: boolean;
      search?: boolean;
      virtual?: boolean;
      suggest?: ListSuggest;
      inherited?: ListInherited;
      /** rows at another path of the same context shown read only above the own rows (the script fills them, e.g.
       *  from another resource); badge: language key of their lock badge */
      locked?: { path: string; badge: string };
      /** Add asks which kind of row first (a popup of these), with detail the new row's sub editor opens at once */
      addChoices?: ListAddChoice[];
    })
  | (FieldBase & { widget: "amount"; min?: number; max?: number })
  | (FieldBase & { widget: "flag"; tip?: string })
  | (FieldBase & { widget: "variant"; by?: string; none?: { label: string; hint?: string }; choices: { value: string; label: string; hint?: string; fields: FieldSpec[] }[] });

export interface CardSpec {
  icon: string;
  /** the card is shown only when the record matches (a category) */
  showIf?: ShowIf;
  /** the card is shown only while this resource is started (an integration: the tgiann-shop listing) */
  ifResource?: string;
  title: string;
  titleArgs?: Text[];
  desc?: string;
  descArgs?: Text[];
  /** header switch of an optional section: on = default value (draft: fields open, saved on the first pick), off = removed */
  /** defaultFrom: one source or a list (the first with a value wins) */
  toggle?: { section: string; default?: unknown; draft?: boolean; defaultFrom?: DefaultFrom | DefaultFrom[]; descOn?: string; descOff?: string };
  fields: FieldSpec[];
  /** shown under the fields while the toggle is off */
  offText?: string;
  /** shown instead of the fields when a list is empty */
  warnWhenEmpty?: { path: string; text: string };
  /** tab with groups: the group (TabSpec.groups id) the card is shown under (on a records tab a card without one shows in every group) */
  group?: string;
  /** the card starts closed; its header opens it */
  collapsed?: boolean;
  /** stays above the scrolling cards (a live preview seen while every card below is edited) */
  pinned?: boolean;
  /** a live preview in its own window over the panel: dragged by its header, resized from its corner, opened / closed
   *  from the editor header; place, size and open are kept per card title */
  float?: boolean;
  /** a page of the script (one embed field): shown alone in its tab or group, it fills the tab without a card frame */
  fill?: boolean;
  /** while lookups.custom[lookup][key] is true the fields are read only and text (language key) says why */
  lock?: { lookup: string; key: string; text: string };
  /** a preset: while the record's value at keyPath names a record of file, the card shows that record's section read only
   *  until the header switch (label, default "Override preset") copies it in; off removes the own section */
  inherit?: { keyPath: string; file: string; section: string; label?: string };
}

export interface ChipSpec {
  when?: string;
  /** shown when the record's value at the path equals this */
  equals?: unknown;
  /** shown when the script lookup has (whenLookup) / has no (whenNoLookup) entry for the record */
  whenLookup?: string;
  whenNoLookup?: string;
  whenNotUsed?: { file: string; path: string };
  text: Text;
  tone?: "neutral" | "accent" | "bad";
}

/** A slot of a clothes grid: value "<kind>_<id>" (the catalog key; kind is components | props or a kind of the script),
 *  label a language key */
export interface GridSlot {
  value: string;
  label: string;
  /** price mode: its items join price lists without a price of their own (listed only while a list is picked, a tile
   *  is an add / remove switch) */
  priceless?: boolean;
  /** language key shown instead of the grid hint while the slot is picked */
  hint?: string;
}

/** A tab that is a grid of every drawable of a ped catalog (clothes): a slot list left, the collections of the picked
 *  slot as headers with tiles under them. Records of the tab file are keyed by drawable ("key" template); a tile writes
 *  one section of its record (created when missing, deleted when its last section goes). */
export interface GridSpec {
  /** lookups.custom[catalog] = { image: url template, images?: { [slot]: url template }, male | female: { [slot]:
   *  { c: collection, l: local indexes }[] } } (a client lookup of the script); image template: {gender} {kind1}
   *  (component | prop) {id} {collection} {index}; images = the template of a slot whose pictures are named otherwise */
  catalog: string;
  /** the record key of a tile: {model} {kind} (components | props) {id} {collection} {index} */
  key: string;
  models: { male: string; female: string };
  slots: GridSlot[];
  /** flag: a switch per tile (bool section at path); price: a price per tile (number section at path); select: a pick
   *  per tile from `select.source` (string section at path, e.g. an animation per clothe) */
  mode: "flag" | "price" | "select";
  path: string;
  /** flag mode chip texts (language keys): on = marked, off = not marked; bulk = header buttons */
  flag?: { on: string; off: string; bulkOn: string; bulkOff: string };
  /** price mode: default = the settings value an empty tile costs; lists = a records file of price lists, each list a
   *  key of the map section listPath (a source picker: default prices or one list) */
  price?: { default?: string; lists?: string; listPath?: string };
  /** select mode: the options (a select source, "records:<file>"), the empty option's language key and a link to the tab
   *  where the options are made */
  /** play: a set tile gets a play button, and picking a value plays it too (the preview action gets values.play) */
  select?: { source: string; none: string; manage?: { tab: string; label: string }; play?: boolean };
  /** settings file of the tab cards (shown above the grid), activeIf and pick */
  settings?: string;
  /** a bool path of the settings record: while it is off the grid is dimmed */
  activeIf?: string;
  /** a star per tile writes { collection, index, texture: 0 } of the tile to this settings path ({gender} filled) */
  pick?: { path: string; label: string };
  /** script action run on a tile click and a gender switch (preview ped): values { gender, kind?, id?, collection?, index? } */
  preview?: string;
  /** language key under the grid header */
  hint?: string;
}

export interface TabSpec {
  id: string;
  file: string;
  icon: string;
  label: string;
  desc: string;
  /** tabs with the same folder id are one sidebar button (the folder's icon and label) whose sub rows are the tabs */
  folder?: { id: string; icon?: string; label: string };
  /** records tabs only */
  emptyText?: string;
  list?: {
    sub?: Text[];
    chips?: ChipSpec[];
    itemIcon?: string;
    search?: string[];
    /** only records matching every condition are listed */
    where?: ShowIf[];
    /** sub lists of the tab in the sidebar (opened under the tab while it is shown): records whose value at path is the picked option */
    filter?: { path: string; options?: Option[]; source?: string };
    /** picture of each row from a script lookup (lookups.custom[lookup][record key]) */
    image?: { lookup: string; icon?: string };
    /** tick records and run a script action on them (AdminPanel.OnAction, data.keys) */
    bulk?: { action: string; button: string; icon?: string; hide?: boolean; hint?: string };
    /** records are listed by the number at path (a top level section), set by dragging them in a "Sort" popup */
    order?: { path: string; hint?: string };
    /** nearest first: the records are sorted by how far the point at this path ("ped.coord") is from the admin and
     *  every row shows that distance; the position is read again every time the panel comes back from the world.
     *  Several paths and "[]" (every point of a list: "blips[]", "duty.points[]") count the record's nearest point. */
    nearest?: string | string[];
    /** store = "remote": the server is asked only once the search has this many characters (a people search) */
    minSearch?: number;
  };
  /** a count pill on the sidebar button: lookups.custom[lookup][key ?? tab id] (open reports, waiting requests) */
  badge?: { lookup: string; key?: string };
  /** no create = the tab only edits records made elsewhere */
  /** key: the record key from the dialog's values ("{kind}|{citizenId}"); the name and key inputs are hidden and the
   *  name is the value at labelPath (set by a field, e.g. a player picker's namePath) */
  /** item: the dialog picks an item instead of name and key; the key is the item name, also stored at this path */
  create?: { title: string; desc: string; value: Rec; fields?: FieldSpec[]; playerPos?: string; namePlaceholder?: string; key?: string; item?: string; itemFilter?: string };
  /** paste text the script turns into records (AdminPanel.OnAction(action), data.values = { text, ...fields }) */
  /** textIf: the text box only shows (and is required) while the dialog's values match (paste vs read from a resource) */
  import?: { action: string; button: string; title: string; desc: string; placeholder?: string; fields?: FieldSpec[]; value?: Rec; textIf?: ShowIf };
  /** the editor has no delete button */
  noDelete?: boolean;
  /** records matching this are kept by the script (another resource's data): no delete, no rename, lockText (language
   *  key) shown under the editor title */
  lockIf?: ShowIf;
  lockText?: string;
  /** the editor has an Export button: the record as JSON ({ key: record }) to copy, for the script's import */
  export?: boolean;
  /** the editor has an Import button: the import action runs with values.into = the record key (the pasted record replaces it) */
  importInto?: boolean;
  /** the list has an Export button: every listed record as { key: record } */
  exportAll?: boolean;
  /** the editor has a Rename button (the record moves to a new key, references follow); hint: language key shown in the dialog */
  rename?: { hint?: string };
  deleteConfirm?: string;
  /** label of the confirm button of a delete ("Delete station") */
  deleteButton?: string;
  teleport?: string;
  /** a drawable grid instead of a record list (clothes prices, hidden clothes) */
  grid?: GridSpec;
  /** the panel leaves the right side of the screen free: the script stands a preview ped there (AdminPanel.OnTab) */
  sidePreview?: boolean;
  /** with sidePreview: drag, wheel and buttons under the ped turn, zoom and move it (AdminPanel.OnPreviewView) */
  previewControls?: boolean;
  /** editor sections, top to bottom, most used first */
  cards: CardSpec[];
  /** settings tabs: sub lists in the sidebar (like list.filter); records tabs: a button row in the editor header; the
   *  editor shows only the picked group's cards. Settings tabs only: parent = the id of the group it sits under (any
   *  depth); its rows open under the parent while the parent or one of them is picked */
  groups?: TabGroup[];
}

export interface TabGroup {
  id: string;
  icon?: string;
  label: string;
  parent?: string;
}

/** The groups above a group, nearest first. */
export function groupParents(tab: TabSpec, id: string): TabGroup[] {
  const out: TabGroup[] = [];
  let g = tab.groups?.find((x) => x.id === id);
  while (g?.parent && out.length < 10) {
    const up = tab.groups?.find((x) => x.id === g!.parent);
    if (!up) break;
    out.push(up);
    g = up;
  }
  return out;
}

/** The group a settings tab shows: the picked one, else its first. */
export function groupOf(tab: TabSpec, picked: string | undefined): string | undefined {
  if (!tab.groups?.length) return undefined;
  return tab.groups.some((g) => g.id === picked) ? picked : tab.groups[0].id;
}

export interface Schema {
  version?: number;
  title: string;
  /** icon name of the script (icons.ts), shown next to the title */
  icon?: string;
  command?: string;
  /** this script's tabs show inside the panel of that resource (one panel for a family of resources); a member has no command */
  host?: string;
  files: Record<string, FileSpec>;
  tabs: TabSpec[];
  options?: Record<string, Option[]>;
  /** item picture url ({item} = item name); default: tgiann-lib config.itemImages */
  images?: string;
}

export interface Lookups {
  items: { name: string; label: string; image?: string }[];
  jobs: { name: string; label: string; grades?: { value: string; label: string }[] }[];
  /** gangs of the framework, empty when it has none */
  gangs: { name: string; label: string }[];
  panels: { name: string; label: string; resource: string }[];
  accounts: { name: string; label: string }[];
  imagePresets: { name: string; url: string; started: boolean }[];
  /** tgiann-lib config.itemImages, resolved ("auto" = the installed inventory) */
  itemImages: string;
  /** lists of the script (AdminPanel.Lookup): name -> key -> value */
  custom: Record<string, Record<string, unknown>>;
  /** the script's language codes (langText fields) and the server language */
  languages: string[];
  language: string;
  /** resources named by a card's ifResource -> started when the panel opened */
  started: Record<string, boolean>;
}

export interface Snapshot {
  resource: string;
  schema: Schema;
  records: Record<string, Record<string, Rec>>;
  lookups: Lookups;
  lang: Record<string, string>;
  images?: string;
  /** open on this tab / record (AdminPanel.OnOpen) */
  select?: { tab: string; key?: string };
}

export type Patch =
  | { file: string; action: "create"; key: string; value: Rec }
  /** the record moves to the key in value; references to it follow on the server */
  | { file: string; action: "rename"; key: string; value: string }
  | { file: string; action: "set"; key: string; section: string; value: unknown }
  | { file: string; action: "remove"; key: string; section: string }
  | { file: string; action: "delete"; key: string };

/** An imported record whose key already exists (an import action answers with these before it writes anything). */
export interface ImportConflict {
  key: string;
  /** label of the imported record */
  label: string;
  /** label of the record that is there now */
  current: string;
}

/** The side preview as the admin left it (AdminPanelPreviewView in the lib). */
export interface PreviewView {
  /** degrees turned by hand */
  yaw: number;
  /** how much of the ped's height fills the screen height: 1.3 whole ped, 0.2 an ear */
  span: number;
  /** the point of the ped at the screen middle: 0 feet, 1 top of the head */
  height: number;
  auto: boolean;
  /** -1 / 0 / 1 while a turn button is held */
  turn: number;
  /** reset pressed: the script drops the turn it added on its own */
  reset: boolean;
}

export interface CallResult {
  ok: boolean;
  conflicts?: ImportConflict[];
  errKey?: string;
  /** message of a script action: language key and its arguments */
  msgKey?: string;
  msgArgs?: (string | number)[];
  /** a script action asks the admin first: the picked option's value comes back as values.choice */
  choose?: { text: string; args?: (string | number)[]; options: { value: string; label: string; icon?: string; tone?: "primary" | "secondary" | "danger" }[] };
  value?: { x: number; y: number; z: number; w?: number };
  /** mapTiles: the tiles that stay picked after the action */
  tiles?: string[];
  /** pickList: the keys that stay picked after the action */
  keys?: string[];
}

/** "{item}" in the url is the item name; an url without it is a folder of .webp files. */
export function itemImageUrl(base: string, item: string): string {
  return base.includes("{item}") ? base.split("{item}").join(item) : `${base}${item}.webp`;
}

/** A Lua pattern of a record key as a RegExp (the classes keys use: %w %a %d %l %u and escaped punctuation). */
export function luaPatternToRegExp(pattern: string): RegExp {
  const classes: Record<string, string> = { w: "A-Za-z0-9", a: "A-Za-z", d: "0-9", l: "a-z", u: "A-Z" };
  let src = "";
  let inSet = false;
  for (let i = 0; i < pattern.length; i++) {
    const c = pattern[i];
    if (c === "%" && i + 1 < pattern.length) {
      const n = pattern[++i];
      const cls = classes[n];
      // outside a [set] a class needs its own brackets: "%d+" is "[0-9]+", not "0-9+"
      src += cls ? (inSet ? cls : `[${cls}]`) : `\\${n}`;
      continue;
    }
    if (c === "[" && !inSet) inSet = true;
    else if (c === "]" && inSet) inSet = false;
    src += c;
  }
  return new RegExp(src);
}

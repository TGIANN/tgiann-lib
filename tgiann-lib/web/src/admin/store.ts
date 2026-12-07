import { configureStore, createSlice, type PayloadAction } from "@reduxjs/toolkit";
import { useDispatch, useSelector } from "react-redux";
import { useCallback } from "react";
import type { DataSpec, Lookups, Patch, Rec, Schema, Snapshot } from "./types";

interface Toast {
  id: number;
  text: string;
  tone: "error" | "info";
}

export type SaveState = "saving" | "saved" | "error";

/** "<file>:<key>:<section>" -> state of the last write */
export interface SaveStatus {
  state: SaveState;
  errKey?: string;
  at: number;
}

export const statusKey = (file: string, key: string, section: string) => `${file}:${key}:${section}`;

/** Everything of one resource of the panel. A panel of several resources (schema.host members) keeps the one on screen
 *  in the flat fields of the state (every component reads those) and the others here until the admin opens them. */
export interface Slot {
  schema: Schema;
  records: Record<string, Record<string, Rec>>;
  lookups: Lookups;
  scriptLang: Record<string, string>;
  tab: string;
  selected: Record<string, string | null>;
  filter: Record<string, string>;
  group: Record<string, string>;
  gridList: Record<string, string>;
  status: Record<string, SaveStatus>;
}

interface AdminState {
  open: boolean;
  /** the resource on screen (the host or one of its members) */
  resource: string;
  /** the resource whose command opened the panel */
  host: string;
  /** resources of the panel that are not on screen (members, or the host while a member is) */
  members: Record<string, Slot>;
  /** member resources in the order they joined (the host leads the sidebar) */
  order: string[];
  /** hidden while a world pick runs; the tree stays mounted */
  minimized: boolean;
  schema: Schema | null;
  records: Record<string, Record<string, Rec>>;
  lookups: Lookups;
  /** script language merged over the core one */
  lang: Record<string, string>;
  coreLang: Record<string, string>;
  scriptLang: Record<string, string>;
  tab: string;
  selected: Record<string, string | null>;
  /** tab id -> the sub list picked in the sidebar ("" = all) */
  filter: Record<string, string>;
  /** records tab id -> the editor group shown (tab.groups on a records tab) */
  group: Record<string, string>;
  toasts: Toast[];
  status: Record<string, SaveStatus>;
  /** a card the editor of that tab scrolls to once (goTo) */
  focus: { tab: string; card: string; field?: string } | null;
  /** grid tab id -> the price list shown ("" = default prices); set from the grid and from links into it */
  gridList: Record<string, string>;
}

const emptyLookups = (): Lookups => ({ items: [], jobs: [], gangs: [], panels: [], accounts: [], imagePresets: [], itemImages: "", custom: {}, languages: ["en"], language: "en", started: {} });

const initialState: AdminState = {
  open: false,
  resource: "",
  host: "",
  members: {},
  order: [],
  minimized: false,
  schema: null,
  records: {},
  lookups: emptyLookups(),
  lang: {},
  coreLang: {},
  scriptLang: {},
  tab: "",
  selected: {},
  filter: {},
  group: {},
  toasts: [],
  status: {},
  focus: null,
  gridList: {},
};

// Lua sends an empty table as {} or [], and an emptied list as {}
export function asArray<T>(v: unknown): T[] {
  return Array.isArray(v) ? (v as T[]) : [];
}

export function asRecord<T>(v: unknown): Record<string, T> {
  return v && typeof v === "object" && !Array.isArray(v) ? (v as Record<string, T>) : {};
}

const LISTS = new Set(["list", "refs", "names"]);

/** Lists of the data spec that Lua sent as {} become [] (also inside objects, variants and rows). */
function normalize(spec: DataSpec | undefined, v: unknown): unknown {
  if (!spec || v === undefined || v === null) return v;
  if (LISTS.has(spec.type)) {
    const list = Array.isArray(v) ? v : [];
    return spec.type === "list" ? list.map((x) => normalize(spec.of, x)) : list;
  }
  if (typeof v !== "object" || Array.isArray(v)) return v;
  const fields = spec.type === "object" ? spec.fields : spec.type === "variant" ? spec.variants?.[String((v as Rec)[spec.by ?? "type"])] : undefined;
  if (!fields) return v;
  const out: Rec = { ...(v as Rec) };
  for (const [k, f] of Object.entries(fields)) if (k in out) out[k] = normalize(f, out[k]);
  return out;
}

export function normalizeRecord(schema: Schema | null, file: string, record: Rec): Rec {
  const sections = schema?.files[file]?.sections;
  if (!sections) return record;
  const out: Rec = { ...record };
  for (const [k, spec] of Object.entries(sections)) if (k in out) out[k] = normalize(spec, out[k]);
  return out;
}

function lookupsOf(l: Snapshot["lookups"] | undefined): Lookups {
  const out: Lookups = {
    items: asArray(l?.items),
    jobs: asArray(l?.jobs),
    gangs: asArray(l?.gangs),
    panels: asArray(l?.panels),
    accounts: asArray(l?.accounts),
    imagePresets: asArray(l?.imagePresets),
    itemImages: typeof l?.itemImages === "string" ? l.itemImages : "",
    custom: Object.fromEntries(Object.entries(asRecord(l?.custom)).map(([k, v]) => [k, asRecord<unknown>(v)])),
    languages: asArray<unknown>(l?.languages).filter((x): x is string => typeof x === "string"),
    language: typeof l?.language === "string" ? l.language : "en",
    started: asRecord<boolean>(l?.started),
  };
  if (out.languages.length === 0) out.languages = ["en"];
  return out;
}

/** A slot from a snapshot; old = the same resource's slot before (a reload keeps the tab, picks and remote rows). */
function slotFrom(d: Snapshot, old: Slot | undefined): Slot {
  const records: Slot["records"] = {};
  for (const [file, spec] of Object.entries(asRecord<Schema["files"][string]>(d.schema.files))) {
    // the rows of a remote file never come with a snapshot: keep the ones the panel already read
    if (spec.store === "remote") {
      records[file] = old?.records[file] ?? {};
      continue;
    }
    const list = asRecord<Rec>(asRecord(d.records)[file]);
    records[file] = Object.fromEntries(Object.entries(list).map(([k, r]) => [k, normalizeRecord(d.schema, file, r)]));
  }
  const tabs = asArray<Schema["tabs"][number]>(d.schema.tabs);
  let tab = old?.tab ?? "";
  let selected = { ...(old?.selected ?? {}) };
  if (!old || !tabs.some((x) => x.id === tab)) {
    tab = tabs[0]?.id ?? "";
    selected = {};
  }
  // a selection whose record is gone falls back to the list
  for (const x of tabs) {
    const key = selected[x.id];
    if (key && !records[x.file]?.[key]) selected[x.id] = null;
  }
  // the script asked to open on a record (AdminPanel.OnOpen: the location the admin stands in)
  const pick = d.select;
  const pickTab = pick ? tabs.find((x) => x.id === pick.tab) : undefined;
  if (pick && pickTab && (!pick.key || records[pickTab.file]?.[pick.key])) {
    tab = pickTab.id;
    if (pick.key) selected[pickTab.id] = pick.key;
  }
  return {
    schema: d.schema,
    records,
    lookups: lookupsOf(d.lookups),
    scriptLang: asRecord<string>(d.lang),
    tab,
    selected,
    filter: old?.filter ?? {},
    group: old?.group ?? {},
    gridList: old?.gridList ?? {},
    status: old?.status ?? {},
  };
}

/** The slot of the resource on screen, taken out of the flat fields. */
function takeSlot(state: AdminState): Slot {
  return {
    schema: state.schema!,
    records: state.records,
    lookups: state.lookups,
    scriptLang: state.scriptLang,
    tab: state.tab,
    selected: state.selected,
    filter: state.filter,
    group: state.group,
    gridList: state.gridList,
    status: state.status,
  };
}

/** Puts a slot on screen. */
function putSlot(state: AdminState, resource: string, slot: Slot) {
  state.resource = resource;
  state.schema = slot.schema;
  state.records = slot.records;
  state.lookups = slot.lookups;
  state.scriptLang = slot.scriptLang;
  state.lang = { ...state.coreLang, ...slot.scriptLang };
  state.tab = slot.tab;
  state.selected = slot.selected;
  state.filter = slot.filter;
  state.group = slot.group;
  state.gridList = slot.gridList;
  state.status = slot.status;
  state.focus = null;
}

/** Where a patch or lookup of a resource lands: the flat fields when it is on screen, else its slot. */
function targetOf(state: AdminState, resource: string | undefined): Pick<Slot, "schema" | "records" | "selected" | "lookups"> | null {
  if (!resource || resource === state.resource) return state.schema ? (state as unknown as Slot) : null;
  return state.members[resource] ?? null;
}

function patchInto(target: Pick<Slot, "schema" | "records" | "selected">, p: Patch) {
  const records = target.records[p.file];
  if (!records) return;
  if (p.action === "rename") {
    // the record moves to its new key; a tab that had it open keeps it open (the server sends the re-pointed references)
    const record = records[p.key];
    if (!record || records[p.value]) return;
    delete records[p.key];
    records[p.value] = record;
    for (const tab of target.schema?.tabs ?? []) {
      if (tab.file === p.file && target.selected[tab.id] === p.key) target.selected[tab.id] = p.value;
    }
  } else if (p.action === "create") {
    records[p.key] = normalizeRecord(target.schema, p.file, p.value);
  } else if (p.action === "delete") {
    delete records[p.key];
    for (const tab of target.schema?.tabs ?? []) {
      if (tab.file === p.file && target.selected[tab.id] === p.key) target.selected[tab.id] = null;
    }
  } else {
    const record = records[p.key];
    if (!record) return;
    if (p.action === "set") record[p.section] = normalize(target.schema?.files[p.file]?.sections[p.section], p.value) as never;
    else delete record[p.section];
  }
}

let toastId = 0;

const slice = createSlice({
  name: "admin",
  initialState,
  reducers: {
    /** The host opened its panel, or one of the panel's resources sent its data again (a reload after a refused write). */
    setSnapshot(state, action: PayloadAction<Snapshot>) {
      const d = action.payload;
      // the host reloaded while a member is on screen: only its slot changes
      if (state.open && state.host === d.resource && state.resource !== d.resource) {
        if (state.members[d.resource]) state.members[d.resource] = slotFrom(d, state.members[d.resource]);
        return;
      }
      if (!state.open || state.host !== d.resource) {
        state.members = {};
        state.order = [];
        state.host = d.resource;
      }
      const old = state.resource === d.resource && state.schema ? takeSlot(state) : undefined;
      state.open = true;
      state.minimized = false;
      putSlot(state, d.resource, slotFrom(d, old));
    },
    /** A member resource sent its data: its tabs join the open panel (or its slot is refreshed). */
    setMember(state, action: PayloadAction<Snapshot>) {
      const d = action.payload;
      if (!state.open || !d.resource || d.resource === state.host) return;
      if (!state.order.includes(d.resource)) state.order.push(d.resource);
      if (state.resource === d.resource) putSlot(state, d.resource, slotFrom(d, takeSlot(state)));
      else state.members[d.resource] = slotFrom(d, state.members[d.resource]);
    },
    /** The admin opened a tab of another resource of the panel. */
    switchResource(state, action: PayloadAction<string>) {
      const r = action.payload;
      const target = state.members[r];
      if (r === state.resource || !target || !state.schema) return;
      state.members[state.resource] = takeSlot(state);
      delete state.members[r];
      putSlot(state, r, target);
    },
    /** A member resource stopped: its tabs leave the panel. */
    memberGone(state, action: PayloadAction<string>) {
      const r = action.payload;
      state.order = state.order.filter((x) => x !== r);
      if (state.resource === r) {
        const host = state.members[state.host];
        if (host) {
          delete state.members[state.host];
          putSlot(state, state.host, host);
        }
      }
      delete state.members[r];
    },
    /** Optimistic local edits and broadcast patches (other admins) both run through here; idempotent. */
    applyPatch(state, action: PayloadAction<Patch>) {
      const target = targetOf(state, undefined);
      if (target) patchInto(target, action.payload);
    },
    /** A patch of one resource of the panel (it may be off screen). */
    applyPatchFrom(state, action: PayloadAction<{ resource?: string; patch: Patch }>) {
      const target = targetOf(state, action.payload.resource);
      if (target && action.payload.patch) patchInto(target, action.payload.patch);
    },
    /** one entry of a script lookup (AdminPanel.SetLookup); null / undefined removes it */
    setLookup(state, action: PayloadAction<{ resource?: string; name: string; key: string; value?: unknown }>) {
      const { resource, name, key, value } = action.payload;
      const target = targetOf(state, resource);
      if (!target) return;
      const list = (target.lookups.custom[name] ??= {});
      if (value === undefined || value === null) delete list[key];
      else list[key] = value;
    },
    /** rows of a remote file the server sent (a page of its list, a fresh record) */
    putRecords(state, action: PayloadAction<{ resource?: string; file: string; rows: { key: string; record: Rec }[] }>) {
      // resource = the one that asked: an answer that lands after a switch goes to its own slot
      const target = targetOf(state, action.payload.resource);
      const records = target?.records[action.payload.file];
      if (!target || !records) return;
      for (const row of action.payload.rows) records[row.key] = normalizeRecord(target.schema, action.payload.file, row.record);
    },
    /** a remote record that is gone (deleted meanwhile) */
    dropRecord(state, action: PayloadAction<{ resource?: string; file: string; key: string }>) {
      const { file, key } = action.payload;
      const target = targetOf(state, action.payload.resource);
      if (!target) return;
      delete target.records[file]?.[key];
      for (const tab of target.schema?.tabs ?? []) {
        if (tab.file === file && target.selected[tab.id] === key) target.selected[tab.id] = null;
      }
    },
    setCoreLang(state, action: PayloadAction<Record<string, string>>) {
      state.coreLang = asRecord<string>(action.payload);
      state.lang = { ...state.coreLang, ...state.scriptLang };
    },
    close(state) {
      state.open = false;
      state.minimized = false;
    },
    setMinimized(state, action: PayloadAction<boolean>) {
      state.minimized = action.payload;
    },
    setTab(state, action: PayloadAction<string>) {
      state.tab = action.payload;
    },
    /** a sub list of a tab, picked in the sidebar; opens that tab */
    setFilter(state, action: PayloadAction<{ tab: string; value: string }>) {
      state.filter[action.payload.tab] = action.payload.value;
      state.tab = action.payload.tab;
    },
    /** the editor group of a records tab (kept while other records are opened) */
    setGroup(state, action: PayloadAction<{ tab: string; value: string }>) {
      state.group[action.payload.tab] = action.payload.value;
    },
    /** opens a tab from a link in another tab (a select's manage link); card = a card title: its group opens and the
     *  editor scrolls to it; key = the record opened in it; gridList = the price list a grid tab shows */
    goTo(state, action: PayloadAction<{ tab: string; card?: string; field?: string; key?: string; gridList?: string }>) {
      const { tab, card, field, key, gridList } = action.payload;
      const spec = state.schema?.tabs.find((x) => x.id === tab);
      if (!spec) return;
      state.tab = tab;
      if (key !== undefined && state.records[spec.file]?.[key]) state.selected[tab] = key;
      if (gridList !== undefined) state.gridList[tab] = gridList;
      const c = card ? spec.cards.find((x) => x.title === card) : undefined;
      if (c?.group) {
        if (state.schema?.files[spec.file]?.kind === "settings") state.filter[tab] = c.group;
        else state.group[tab] = c.group;
      }
      state.focus = c ? { tab, card: c.title, field } : null;
    },
    setGridList(state, action: PayloadAction<{ tab: string; value: string }>) {
      state.gridList[action.payload.tab] = action.payload.value;
    },
    clearFocus(state) {
      state.focus = null;
    },
    select(state, action: PayloadAction<{ tab: string; key: string | null }>) {
      state.selected[action.payload.tab] = action.payload.key;
      state.tab = action.payload.tab;
    },
    pushToast: {
      reducer(state, action: PayloadAction<Toast>) {
        state.toasts.push(action.payload);
      },
      prepare(text: string, tone: Toast["tone"] = "error") {
        toastId += 1;
        return { payload: { id: toastId, text, tone } };
      },
    },
    setStatus(state, action: PayloadAction<{ id: string; state: SaveState; errKey?: string }>) {
      state.status[action.payload.id] = { state: action.payload.state, errKey: action.payload.errKey, at: Date.now() };
    },
    dropToast(state, action: PayloadAction<number>) {
      state.toasts = state.toasts.filter((x) => x.id !== action.payload);
    },
  },
});

export const {
  setSnapshot,
  setMember,
  switchResource,
  memberGone,
  applyPatch,
  applyPatchFrom,
  setLookup,
  putRecords,
  dropRecord,
  setCoreLang,
  close,
  setMinimized,
  setTab,
  setFilter,
  setGroup,
  goTo,
  setGridList,
  clearFocus,
  select,
  pushToast,
  dropToast,
  setStatus,
} = slice.actions;

export const adminStore = configureStore({ reducer: { admin: slice.reducer } });

export type AdminRootState = ReturnType<typeof adminStore.getState>;
export type AdminDispatch = typeof adminStore.dispatch;

export const useAdminDispatch = useDispatch.withTypes<AdminDispatch>();
export const useAdminSelector = useSelector.withTypes<AdminRootState>();

export type TArg = string | number;
export type TFunc = (key: string, ...args: TArg[]) => string;

/** {0}, {1}... are replaced by args; a missing key shows the key. */
export function tFrom(lang: Record<string, string>, key: string, ...args: TArg[]): string {
  const text = lang[key];
  if (text === undefined) return key;
  if (args.length === 0) return text;
  return text.replace(/\{(\d+)\}/g, (match, idx: string) => {
    const value = args[Number(idx)];
    return value === undefined ? match : String(value);
  });
}

export function useT(): TFunc {
  const lang = useAdminSelector((s) => s.admin.lang);
  return useCallback<TFunc>((key, ...args) => tFrom(lang, key, ...args), [lang]);
}

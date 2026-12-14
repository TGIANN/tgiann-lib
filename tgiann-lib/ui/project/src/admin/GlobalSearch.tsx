import { memo, useDeferredValue, useEffect, useMemo, useRef, useState, type KeyboardEvent } from "react";
import { Modal } from "./fields/Dialogs";
import { FaMagnifyingGlass, iconOf } from "./icons";
import { goTo, select, setFilter, setGroup, setTab, useAdminDispatch, useAdminSelector, useT } from "./store";
import { useText } from "./text";
import { groupParents, matches, type CardSpec, type FieldSpec, type Rec, type TabSpec } from "./types";
import { cn, getAt } from "./utils";

type Action = { type: "tab"; tab: string } | { type: "group"; tab: string; group: string; settings: boolean } | { type: "card"; tab: string; card: string; field?: string } | { type: "record"; tab: string; key: string };

interface Entry {
  id: string;
  title: string;
  path: string;
  /** what the search reads */
  text: string;
  icon?: string;
  action: Action;
}

type Row = Entry | { id: string; head: string };

/** Lower case, Turkish letters and accents folded: "cikis" finds "Çıkış". */
const fold = (s: string) =>
  s
    .toLocaleLowerCase("tr")
    .replace(/ı/g, "i")
    .normalize("NFD")
    .replace(/[̀-ͯ]/g, "");

const has = (text: string, words: string[]) => words.every((w) => text.includes(w));

/** The whole record as searchable text, kept until the record object changes. */
const recordText = new WeakMap<object, string>();

function deepText(record: Rec): string {
  let text = recordText.get(record);
  if (text === undefined) {
    text = fold(JSON.stringify(record));
    recordText.set(record, text);
  }
  return text;
}

/** Labels of a field and of the row and sub editor fields under it, all found through its card. */
function fieldEntries(field: FieldSpec, t: (key: string) => string): string[] {
  const out: string[] = [];
  if (field.label) out.push(t(field.label));
  if (field.hint) out.push(t(field.hint));
  if (field.widget === "list") {
    for (const row of field.rows) out.push(...fieldEntries(row, t));
    for (const card of field.detail?.cards ?? []) for (const f of card.fields) out.push(...fieldEntries(f, t));
  }
  return out;
}

function tabEntries(tab: TabSpec, folder: string, settings: boolean, t: (key: string) => string, known: (key: string | undefined) => boolean): Entry[] {
  const title = t(tab.label);
  const place = folder ? `${folder} / ${title}` : title;
  const out: Entry[] = [{ id: `tab:${tab.id}`, title, path: folder || t("ADMIN_GS_TAB"), text: fold(`${title} ${t(tab.desc)} ${folder}`), icon: tab.icon, action: { type: "tab", tab: tab.id } }];
  const groupLabels = new Map<string, string>();
  for (const group of tab.groups ?? []) {
    const label = t(group.label);
    // a nested group: the groups above it in front ("Search / Body search")
    groupLabels.set(group.id, [...groupParents(tab, group.id).reverse().map((g) => t(g.label)), label].join(" / "));
    out.push({ id: `group:${tab.id}:${group.id}`, title: label, path: place, text: fold(`${label} ${title}`), icon: group.icon, action: { type: "group", tab: tab.id, group: group.id, settings } });
  }
  tab.cards.forEach((card: CardSpec, c) => {
    const cardTitle = t(card.title).replace(/\s*\(\{0\}\)/, "");
    const where = card.group && groupLabels.get(card.group) ? `${place} / ${groupLabels.get(card.group)}` : place;
    out.push({ id: `card:${tab.id}:${c}`, title: cardTitle, path: where, text: fold(`${cardTitle} ${known(card.desc) ? t(card.desc!) : ""}`), icon: card.icon, action: { type: "card", tab: tab.id, card: card.title } });
    card.fields.forEach((field, f) => {
      if (!known(field.label)) return;
      const label = t(field.label!);
      out.push({ id: `field:${tab.id}:${c}:${f}`, title: label, path: `${where} / ${cardTitle}`, text: fold(fieldEntries(field, t).join(" ")), icon: card.icon, action: { type: "card", tab: tab.id, card: card.title, field: field.path } });
    });
  });
  return out;
}

const LIMITS = { places: 8, settings: 24, records: 30, content: 20 };

/** The search box of the panel and its results: tabs, settings, records and what is inside the records. */
function GlobalSearch({ disabled }: { disabled: boolean }) {
  const t = useT();
  const [open, setOpen] = useState(false);

  useEffect(() => {
    if (disabled) return;
    const onKey = (e: globalThis.KeyboardEvent) => {
      if (!e.ctrlKey && !e.metaKey) return;
      const key = e.key.toLowerCase();
      if (key !== "k" && key !== "f") return;
      e.preventDefault();
      setOpen(true);
    };
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, [disabled]);

  return (
    <div className="shrink-0 px-[1.4vh] pb-[0.6vh] pt-[1.4vh]">
      <button
        type="button"
        onClick={() => setOpen(true)}
        className="flex h-[4vh] w-full cursor-pointer items-center gap-[0.9vh] rounded-[0.8vh] bg-[#FFFFFF0D] px-[1.1vh] text-[#FFFFFF80] transition-[background-color,color] duration-150 ease-out hover:bg-[#FFFFFF14] hover:text-white"
      >
        <FaMagnifyingGlass className="h-[1.3vh] w-[1.3vh] shrink-0" aria-hidden="true" />
        <span className="min-w-0 flex-1 truncate text-left text-[1.35vh]">{t("ADMIN_GS_BUTTON")}</span>
        <span className="rounded-[0.4vh] bg-[#FFFFFF14] px-[0.6vh] py-[0.2vh] font-mono text-[1.05vh]">Ctrl K</span>
      </button>
      <Modal open={open} onClose={() => setOpen(false)} width="84vh">
        <SearchBody onDone={() => setOpen(false)} />
      </Modal>
    </div>
  );
}

function SearchBody({ onDone }: { onDone: () => void }) {
  const t = useT();
  const dispatch = useAdminDispatch();
  const { labelOf } = useText();
  const schema = useAdminSelector((s) => s.admin.schema);
  const records = useAdminSelector((s) => s.admin.records);
  const lang = useAdminSelector((s) => s.admin.lang);
  const [query, setQuery] = useState("");
  const [active, setActive] = useState(0);
  const deferred = useDeferredValue(query);
  const list = useRef<HTMLDivElement>(null);

  // the settings and tabs only change with the schema
  const staticEntries = useMemo(() => {
    const known = (key: string | undefined) => !!key && lang[key] !== undefined;
    const tr = (key: string) => lang[key] ?? "";
    return (schema?.tabs ?? []).flatMap((tab) => tabEntries(tab, tab.folder ? tr(tab.folder.label) : "", schema?.files[tab.file]?.kind === "settings", tr, known));
  }, [schema, lang]);

  const rows = useMemo<Row[]>(() => {
    const words = fold(deferred).split(/\s+/).filter(Boolean);
    if (words.length === 0 || !schema) return [];
    const places: Entry[] = [];
    const settings: Entry[] = [];
    for (const e of staticEntries) {
      if (!has(e.text, words)) continue;
      if (e.action.type === "card") {
        if (settings.length < LIMITS.settings) settings.push(e);
      } else if (places.length < LIMITS.places) places.push(e);
    }
    const found: Entry[] = [];
    const content: Entry[] = [];
    const seen = new Set<string>();
    const deep = deferred.trim().length >= 3;
    for (const tab of schema.tabs) {
      if (schema.files[tab.file]?.kind === "settings") continue;
      const where = tab.list?.where ?? [];
      const inFile = records[tab.file] ?? {};
      for (const key of Object.keys(inFile)) {
        const record = inFile[key];
        if (!where.every((w) => matches(w, record))) continue;
        const id = `${tab.id}:${key}`;
        if (seen.has(id)) continue;
        const label = labelOf(tab.file, key);
        const extra = (tab.list?.search ?? []).map((p) => (p === "$key" ? key : String(getAt(record, p) ?? ""))).join(" ");
        const entry: Entry = { id: `record:${id}`, title: label, path: `${t(tab.label)} / ${key}`, text: "", icon: tab.icon, action: { type: "record", tab: tab.id, key } };
        if (found.length < LIMITS.records && has(fold(`${label} ${key} ${extra}`), words)) {
          seen.add(id);
          found.push(entry);
        } else if (deep && content.length < LIMITS.content && has(deepText(record), words)) {
          seen.add(id);
          content.push(entry);
        }
      }
    }
    const section = (head: string, entries: Entry[]): Row[] => (entries.length > 0 ? [{ id: `head:${head}`, head: t(head) }, ...entries] : []);
    return [...section("ADMIN_GS_TABS", places), ...section("ADMIN_GS_SETTINGS", settings), ...section("ADMIN_GS_RECORDS", found), ...section("ADMIN_GS_CONTENT", content)];
  }, [deferred, schema, staticEntries, records, labelOf, t]);

  const entries = useMemo(() => rows.filter((r): r is Entry => !("head" in r)), [rows]);

  useEffect(() => setActive(0), [deferred]);
  useEffect(() => {
    list.current?.querySelector('[data-active="true"]')?.scrollIntoView({ block: "nearest" });
  }, [active, rows]);

  const run = (e: Entry) => {
    const a = e.action;
    if (a.type === "tab") dispatch(setTab(a.tab));
    else if (a.type === "group") {
      if (a.settings) dispatch(setFilter({ tab: a.tab, value: a.group }));
      else {
        dispatch(setGroup({ tab: a.tab, value: a.group }));
        dispatch(setTab(a.tab));
      }
    } else if (a.type === "card") dispatch(goTo({ tab: a.tab, card: a.card, field: a.field }));
    else dispatch(select({ tab: a.tab, key: a.key }));
    onDone();
  };

  const onKey = (e: KeyboardEvent) => {
    if (e.key === "ArrowDown" || e.key === "ArrowUp") {
      e.preventDefault();
      if (entries.length > 0) setActive((i) => (i + (e.key === "ArrowDown" ? 1 : -1) + entries.length) % entries.length);
    } else if (e.key === "Enter" && entries[active]) {
      e.preventDefault();
      run(entries[active]);
    }
  };

  const activeId = entries[active]?.id;
  return (
    <div className="flex flex-col gap-[1.2vh]" onKeyDown={onKey}>
      <div className="flex h-[5vh] items-center gap-[1.1vh] rounded-[0.8vh] bg-[#FFFFFF0D] px-[1.4vh]">
        <FaMagnifyingGlass className="h-[1.6vh] w-[1.6vh] shrink-0 text-[#FFFFFF80]" aria-hidden="true" />
        <input
          autoFocus
          value={query}
          placeholder={t("ADMIN_GS_PLACEHOLDER")}
          onChange={(e) => setQuery(e.target.value)}
          className="w-full min-w-0 text-[1.6vh] text-white placeholder:text-[#FFFFFF4D]"
        />
      </div>
      <div ref={list} className="flex h-[56vh] flex-col gap-[0.2vh] overflow-y-auto pr-[0.6vh]">
        {query.trim() === "" && <p className="m-auto max-w-[56vh] text-center text-[1.4vh] leading-[1.5] text-[#FFFFFF80]">{t("ADMIN_GS_HINT")}</p>}
        {query.trim() !== "" && rows.length === 0 && <p className="m-auto text-[1.4vh] text-[#FFFFFF80]">{t("ADMIN_GS_EMPTY")}</p>}
        {rows.map((row) => {
          if ("head" in row) {
            return (
              <div key={row.id} className="shrink-0 px-[1vh] pb-[0.4vh] pt-[1vh] text-[1.15vh] font-semibold uppercase tracking-wide text-[#FFFFFF66]">
                {row.head}
              </div>
            );
          }
          const Icon = row.icon ? iconOf(row.icon) : null;
          const on = row.id === activeId;
          return (
            <button
              key={row.id}
              type="button"
              data-active={on}
              onClick={() => run(row)}
              onMouseEnter={() => setActive(entries.indexOf(row))}
              className={cn("flex min-h-[4.8vh] w-full shrink-0 cursor-pointer items-center gap-[1.1vh] rounded-[0.7vh] px-[1vh] text-left transition-[background-color] duration-100", on ? "bg-[#FFFFFF14]" : "bg-transparent")}
            >
              {Icon && <Icon className={cn("h-[1.5vh] w-[1.5vh] shrink-0", on ? "text-accent" : "text-[#FFFFFF80]")} aria-hidden="true" />}
              <span className="flex min-w-0 flex-col gap-[0.25vh]">
                <span className="truncate text-[1.45vh] font-medium leading-[1.2] text-white">{row.title}</span>
                <span className="truncate text-[1.2vh] leading-[1.2] text-[#FFFFFF80]">{row.path}</span>
              </span>
            </button>
          );
        })}
      </div>
    </div>
  );
}

export default memo(GlobalSearch);

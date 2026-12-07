import { useCallback, useContext, useEffect, useMemo, useRef, useState } from "react";
import { adminApi } from "../api";
import { DetailContext } from "../detail";
import { absPath, type FieldCtx } from "../fieldCtx";
import Button from "../fields/Button";
import { ConfirmDialog } from "../fields/Dialogs";
import FieldRow from "../fields/FieldRow";
import { ItemPicker } from "../fields/Pickers";
import { ModelSearch, sourceImage } from "../fields/ModelPicker";
import SearchDropdown from "../fields/SearchDropdown";
import TextField from "../fields/TextField";
import VirtualList, { revealElement } from "../fields/VirtualList";
import { FaPlus, FaTrash } from "../icons";
import { useT } from "../store";
import { useText } from "../text";
import { type FieldSpec, type ListAddChoice, type Option, type Rec } from "../types";
import { compareTr, getAt, setAt } from "../utils";
import { InheritedRowView, useInherited } from "./list/inherited";
import AddChoice from "./list/AddChoice";
import FirstText from "./list/FirstText";
import ListRow from "./list/ListRow";
import ListSuggest from "./list/ListSuggest";
import { useOptions } from "./options";
import { useItemSuggest, useSuggestNames } from "./suggest";
import { PlayerSearch } from "./PlayerW";

const NO_OPTIONS = {};

/** badge: a locked row (spec.locked), read only without Override */
type Entry = { own: true; index: number; row: Rec; sort: string } | { own: false; key: string; row: Rec; sources: string[]; sort: string; badge?: string };

const clone = (v: Rec) => JSON.parse(JSON.stringify(v)) as Rec;

/** List of rows (recipe materials). The first item field of a new row is picked before the row exists; rows without
 *  one are a single line (row label, controls, remove); with detail the rows open a sub editor. */
export function ListW({ spec, ctx }: { spec: Extract<FieldSpec, { widget: "list" }>; ctx: FieldCtx }) {
  const t = useT();
  const { text, itemLabel } = useText();
  const openDetail = useContext(DetailContext);
  const [adding, setAdding] = useState(false);
  const [busy, setBusy] = useState(false);
  const [query, setQuery] = useState("");
  const [removing, setRemoving] = useState<number | null>(null);
  const [clearing, setClearing] = useState(false);
  const [choosing, setChoosing] = useState(false);
  // values of the picked add choice, waiting until the row is named (model / item / text)
  const [pending, setPending] = useState<Rec | null>(null);
  // a row this list just added is scrolled into view with its first box focused (a long list keeps the scroll at the top)
  const [reveal, setReveal] = useState<{ key: string } | null>(null);
  const revealNext = useRef(false);
  const rowsRef = useRef<HTMLDivElement>(null);
  const list = (ctx.get(spec.path) as Rec[] | undefined) ?? [];
  const max = spec.max ?? 20;
  const removable = !spec.fixed && list.length > (spec.min ?? 0);
  const root = ctx.root ?? ctx.record;
  const base = absPath(ctx, spec.path);
  // rows keep stable callbacks (memoised rows): they read the latest list and context from here
  const latest = useRef({ list, ctx });
  latest.current = { list, ctx };
  const setList = useCallback((next: Rec[]) => latest.current.ctx.set(spec.path, next), [spec.path]);
  const appendRows = useCallback(
    (rows: Rec[]) => {
      revealNext.current = true;
      // a search would hide the new (still empty) row
      setQuery("");
      setList([...latest.current.list, ...rows]);
    },
    [setList],
  );
  const setRow = useCallback((i: number, row: Rec) => setList(latest.current.list.map((x, j) => (j === i ? row : x))), [setList]);
  const removeRow = useCallback((i: number) => setList(latest.current.list.filter((_, j) => j !== i)), [setList]);
  const askRemove = useCallback((i: number) => (spec.confirmRemove ? setRemoving(i) : removeRow(i)), [spec.confirmRemove, removeRow]);
  const duplicate = useCallback((i: number) => appendRows([clone(latest.current.list[i])]), [appendRows]);
  const open = useCallback((i: number) => openDetail?.({ path: base, index: i, spec }), [openDetail, base, spec]);

  // unique: the select of that field only offers values no other row has taken, Add goes away when none is left
  const uniqueSpec = spec.unique ? spec.rows.find((r) => r.path === spec.unique && r.widget === "select") : undefined;
  const uniqueOptions = useOptions(uniqueSpec?.widget === "select" ? uniqueSpec : NO_OPTIONS);
  const taken = new Set(uniqueSpec ? list.map((r) => String(getAt(r, uniqueSpec.path) ?? "")) : []);
  const free = uniqueSpec ? uniqueOptions.filter((o) => !taken.has(o.value)) : [];
  const rowSpecs = (row: Rec): FieldSpec[] => {
    if (!uniqueSpec) return spec.rows;
    const own = String(getAt(row, uniqueSpec.path) ?? "");
    const options: Option[] = uniqueOptions
      .filter((o) => o.value === own || !taken.has(o.value))
      .map((o) => ({ value: (o.raw ?? o.value) as Option["value"], text: o.label, icon: o.icon }));
    return spec.rows.map((r): FieldSpec => (r === uniqueSpec && r.widget === "select" ? { ...r, source: undefined, options } : r));
  };
  const newRow = () => {
    if (!uniqueSpec || !free[0] || !taken.has(String(getAt(spec.newRow, uniqueSpec.path) ?? ""))) return spec.newRow;
    return setAt(spec.newRow, uniqueSpec.path, free[0].raw ?? free[0].value);
  };

  // a row named by a select (a job) starts from that pick: a row without one would be refused by the server
  const selectFirst = spec.firstSelect ? spec.rows.find((r) => r.path === spec.firstSelect && r.widget === "select") : undefined;
  const selectFirstSpec = selectFirst?.widget === "select" ? selectFirst : undefined;
  const selectFirstOptions = useOptions(selectFirstSpec ?? NO_OPTIONS);
  const selectFirstTaken = selectFirstSpec && !spec.firstSelectRepeat ? list.map((r) => String(getAt(r, selectFirstSpec.path) ?? "")) : undefined;

  const first = spec.rows.find((r) => r.widget === "item");
  const itemPath = spec.firstItem ?? first?.path;
  const titleOf = (row: Rec, i: number) => {
    if (spec.rowTitle) return text(spec.rowTitle, row, ctx.key);
    const item = itemPath ? getAt(row, itemPath) : undefined;
    if (typeof item === "string" && item) return itemLabel(item);
    return t(spec.rowLabel ?? "ADMIN_ROW_N", String(i + 1));
  };

  // inherited rows (from referenced records) and own rows in one list, by the key's item label
  const inherited = useInherited(spec.inherited, root);
  const inheritKey = spec.inherited?.key;
  const locked = spec.locked;
  const lockedRows = locked ? ctx.get(locked.path) : undefined;
  const entries = useMemo(() => {
    const ownKeys = new Set(inheritKey ? list.map((r) => String(getAt(r, inheritKey) ?? "")) : []);
    const out: Entry[] = list.map((row, index) => ({ own: true as const, index, row, sort: inheritKey ? itemLabel(String(getAt(row, inheritKey) ?? "")) : "" }));
    for (const [key, x] of inherited) if (!ownKeys.has(key)) out.push({ own: false, key, row: x.row, sources: x.sources, sort: itemLabel(key) });
    // rows the script keeps lead the list (a vehicle shop's vehicles above the own ones)
    if (locked && Array.isArray(lockedRows)) out.unshift(...(lockedRows as Rec[]).map((row, i) => ({ own: false as const, key: `l${i}`, row, sources: [], sort: "", badge: locked.badge })));
    const q = query.trim().toLocaleLowerCase("tr");
    const shown = !q
      ? out
      : out.filter((e) => {
          const words = spec.rows.map((r) => {
            const v = getAt(e.row, r.path);
            if (typeof v !== "string") return "";
            return r.widget === "item" ? `${itemLabel(v)} ${v}` : r.widget === "text" || r.widget === "model" ? v : "";
          });
          return words.join(" ").toLocaleLowerCase("tr").includes(q);
        });
    return inheritKey ? shown.sort((a, b) => compareTr(a.sort, b.sort)) : shown;
  }, [list, inherited, lockedRows, locked, query, spec.rows, inheritKey, itemLabel]);

  // suggestions: items used elsewhere that this list does not have yet
  const suggestNames = useSuggestNames(spec.suggest, ctx);
  const have = new Set(itemPath ? list.map((r) => String(getAt(r, itemPath) ?? "")) : []);
  const missing = itemPath ? suggestNames.filter((n) => !have.has(n)) : [];
  const lead = useItemSuggest(spec.suggest, ctx);
  const pickerLead = lead && { ...lead, options: lead.options.filter((o) => !have.has(o.value)) };
  const addItems = (items: string[]) => appendRows(items.slice(0, Math.max(0, max - list.length)).map((item) => setAt(spec.newRow, itemPath as string, item)));

  // a picked kind of row: added, and its sub editor opened so its values are set right away.
  // A list that names its rows first (model / item / text) asks for that name before the row exists;
  // the choice's values wait here and ride along with it (an empty model is refused by the server).
  const addChoice = (choice: ListAddChoice) => {
    setChoosing(false);
    if (spec.firstItem || pickModel || firstText || spec.firstPlayer) {
      setPending(choice.value ?? {});
      setAdding(true);
      return;
    }
    const index = latest.current.list.length;
    appendRows([{ ...spec.newRow, ...choice.value }]);
    if (spec.detail && openDetail && !ctx.row) openDetail({ path: base, index, spec });
  };

  /** Appends a row that was just named, with the waiting choice merged in, and opens its sub editor. */
  const appendNamed = (row: Rec) => {
    const index = latest.current.list.length;
    appendRows([pending ? { ...row, ...pending } : row]);
    if (pending && spec.detail && openDetail && !ctx.row) openDetail({ path: base, index, spec });
    setPending(null);
  };

  // a row with a game model starts from the model pick: an empty model would be refused by the server
  const modelSpec = spec.rows.find((r) => r.widget === "model");
  const pickModel = !spec.firstItem && modelSpec?.widget === "model" ? modelSpec : undefined;

  // a row named by a text (a Discord role id) starts from that text: an empty one would be refused by the server
  const textSpec = spec.firstText ? spec.rows.find((r) => r.path === spec.firstText) : undefined;
  const firstText = textSpec?.widget === "text" ? textSpec : undefined;

  const add = async () => {
    if (spec.addChoices?.length) return setChoosing(true);
    if (spec.firstItem || pickModel || firstText || selectFirstSpec || spec.firstPlayer) return setAdding(true);
    // a row named by a unique choice (a station type) asks which one first, unless one is left
    if (uniqueSpec && !spec.firstTool && free.length > 1) return setAdding(true);
    if (!spec.firstTool) return appendRows([newRow()]);
    // the new row starts in the world: no row when the tool is cancelled
    setBusy(true);
    const value = await adminApi.worldEdit({ file: ctx.file, key: ctx.key, path: `${base}.${list.length + 1}.${spec.firstTool.path}`, tool: spec.firstTool.tool });
    setBusy(false);
    if (value !== null) appendRows([setAt(newRow(), spec.firstTool.path, value)]);
  };

  const summary = !!spec.detail && !!openDetail && !ctx.row;
  const renderEntry = (e: Entry) => {
    if (!e.own) {
      if (e.badge) return <InheritedRowView row={e.row} sources={e.sources} rows={spec.rows} badge={e.badge} />;
      return <InheritedRowView row={e.row} sources={e.sources} rows={spec.rows} badge={spec.inherited!.badge} onOverride={(row) => appendRows([row])} />;
    }
    const key = inheritKey ? String(getAt(e.row, inheritKey) ?? "") : "";
    const from = key ? inherited.get(key) : undefined;
    return (
      <ListRow
        row={e.row}
        index={e.index}
        rows={rowSpecs(e.row)}
        file={ctx.file}
        recordKey={ctx.key}
        root={root}
        base={base}
        rowLabel={summary ? undefined : spec.rowLabel}
        title={titleOf(e.row, e.index)}
        rowSub={spec.rowSub}
        rowChips={spec.rowChips}
        overrides={from ? t(spec.inherited!.overrides, from.sources.join(", ")) : undefined}
        setRow={setRow}
        onRemove={removable ? askRemove : undefined}
        onDuplicate={spec.duplicate && !spec.unique && list.length < max ? duplicate : undefined}
        onOpen={summary ? open : undefined}
      />
    );
  };
  const entryKey = (e: Entry) => (e.own ? `o${e.index}` : `i${e.key}`);

  // the store has the new row once the list grew: ask for the last own row
  useEffect(() => {
    if (!revealNext.current || list.length === 0) return;
    revealNext.current = false;
    setReveal({ key: `o${list.length - 1}` });
  }, [list.length]);
  useEffect(() => {
    if (!reveal || spec.virtual) return;
    const frame = requestAnimationFrame(() => revealElement(rowsRef.current?.querySelector(`[data-entry="${reveal.key}"]`)));
    return () => cancelAnimationFrame(frame);
  }, [reveal, spec.virtual]);

  return (
    <div className="flex flex-col gap-[0.8vh] pb-[1vh]">
      {spec.suggest && <ListSuggest spec={spec.suggest} names={missing} onAdd={addItems} />}
      {spec.search && list.length + inherited.size + (Array.isArray(lockedRows) ? lockedRows.length : 0) > 0 && <TextField className="w-full" search live value={query} placeholder={t("ADMIN_LIST_SEARCH")} onCommit={setQuery} />}
      {list.length === 0 && !adding && spec.empty && <p className="text-[1.3vh] leading-[1.4] text-[#FBBF24]">{t(spec.empty)}</p>}
      {spec.virtual ? (
        <VirtualList className="max-h-[50vh] pr-[0.6vh]" items={entries} estimateSize={first && !summary ? 11 : 5.6} gap={0.8} getItemKey={entryKey} renderItem={renderEntry} reveal={reveal} />
      ) : (
        entries.length > 0 && (
          <div ref={rowsRef} className="flex flex-col gap-[0.8vh]">
            {entries.map((e) => (
              <div key={entryKey(e)} data-entry={entryKey(e)}>
                {renderEntry(e)}
              </div>
            ))}
          </div>
        )
      )}
      {adding && spec.firstItem && (
        <FieldRow className="py-[0.6vh]" label={t("ADMIN_LIST_NEW")} hint={t("ADMIN_LIST_NEW_HINT")}>
          <ItemPicker
            value=""
            lead={pickerLead}
            onChange={(item) => {
              setAdding(false);
              appendNamed(setAt(spec.newRow, spec.firstItem as string, item));
            }}
          />
        </FieldRow>
      )}
      {pickModel && (
        <ModelSearch
          open={adding}
          onClose={() => {
            setAdding(false);
            setPending(null);
          }}
          lookup={pickModel.lookup}
          source={pickModel.source}
          image={pickModel.image ?? sourceImage(pickModel.source)}
          icon={pickModel.icon}
          onPick={(model) => {
            setAdding(false);
            appendNamed(setAt(newRow(), pickModel.path, model));
          }}
        />
      )}
      {adding && firstText && (
        <FieldRow className="py-[0.6vh]" label={t("ADMIN_LIST_NEW")} hint={t("ADMIN_LIST_NEW_TEXT_HINT")}>
          <FirstText
            placeholder={firstText.placeholder ? t(firstText.placeholder) : undefined}
            maxLength={firstText.max}
            mono={firstText.mono}
            onDone={(value) => {
              setAdding(false);
              if (value) appendNamed(setAt(newRow(), firstText.path, value));
              else setPending(null);
            }}
          />
        </FieldRow>
      )}
      {adding && spec.firstPlayer && (
        <FieldRow className="py-[0.6vh]" label={t("ADMIN_LIST_NEW")} hint={t("ADMIN_LIST_NEW_PLAYER_HINT")}>
          <PlayerSearch
            autoFocus
            exclude={list.map((r) => String(getAt(r, spec.firstPlayer!.path) ?? ""))}
            onPick={(player) => {
              setAdding(false);
              const fp = spec.firstPlayer!;
              let row = setAt(newRow(), fp.path, player.value);
              if (fp.namePath) row = setAt(row, fp.namePath, player.name || player.value);
              appendNamed(row);
            }}
          />
        </FieldRow>
      )}
      {adding && selectFirstSpec && (
        <FieldRow className="py-[0.6vh]" label={t("ADMIN_LIST_PICK")} hint={t("ADMIN_LIST_PICK_ANY_HINT")}>
          <SearchDropdown
            autoFocus
            options={selectFirstOptions.map((o) => ({ value: o.value, label: o.label }))}
            exclude={selectFirstTaken}
            placeholder={t("ADMIN_SEARCH")}
            emptyText={t("ADMIN_PICK_EMPTY")}
            allowCustom={selectFirstSpec.custom ? (typed) => typed.replace(/[^\w.:-]/g, "") || null : undefined}
            customLabel={selectFirstSpec.custom ? (v) => t("ADMIN_PICK_CUSTOM", v) : undefined}
            onClose={() => setAdding(false)}
            onSelect={(value) => {
              setAdding(false);
              const option = selectFirstOptions.find((o) => o.value === value);
              appendNamed(setAt(newRow(), selectFirstSpec.path, option?.raw ?? value));
            }}
          />
        </FieldRow>
      )}
      {adding && uniqueSpec && !spec.firstItem && !pickModel && !firstText && !selectFirstSpec && !spec.firstPlayer && (
        <FieldRow className="py-[0.6vh]" label={t("ADMIN_LIST_PICK")} hint={t("ADMIN_LIST_PICK_HINT")}>
          <SearchDropdown
            autoFocus
            options={free.map((o) => ({ value: o.value, label: o.label }))}
            placeholder={t("ADMIN_SEARCH")}
            emptyText={t("ADMIN_PICK_EMPTY")}
            onClose={() => setAdding(false)}
            onSelect={(value) => {
              setAdding(false);
              const option = free.find((o) => o.value === value);
              appendRows([setAt(spec.newRow, uniqueSpec.path, option?.raw ?? value)]);
            }}
          />
        </FieldRow>
      )}
      <div className="flex gap-[0.8vh]">
        {!spec.fixed && (!uniqueSpec || free.length > 0) && (
          <Button variant="ghost" icon={FaPlus} disabled={list.length >= max || adding || busy} onClick={() => void add()}>
            {t(spec.addLabel)}
          </Button>
        )}
        {spec.clearAll && !spec.fixed && !spec.min && list.length > 0 && (
          <Button variant="ghost" icon={FaTrash} onClick={() => setClearing(true)}>
            {t("ADMIN_CLEAR_ALL")}
          </Button>
        )}
      </div>
      <ConfirmDialog
        open={removing !== null}
        message={removing !== null && list[removing] ? t("ADMIN_REMOVE_CONFIRM", titleOf(list[removing], removing)) : ""}
        confirmLabel={t("ADMIN_REMOVE")}
        onCancel={() => setRemoving(null)}
        onConfirm={() => {
          if (removing !== null) removeRow(removing);
          setRemoving(null);
        }}
      />
      {spec.addChoices && <AddChoice open={choosing} choices={spec.addChoices} onPick={addChoice} onClose={() => setChoosing(false)} />}
      <ConfirmDialog
        open={clearing}
        message={t("ADMIN_CLEAR_ALL_CONFIRM", list.length)}
        confirmLabel={t("ADMIN_CLEAR_ALL")}
        onCancel={() => setClearing(false)}
        onConfirm={() => {
          setClearing(false);
          setList([]);
        }}
      />
    </div>
  );
}

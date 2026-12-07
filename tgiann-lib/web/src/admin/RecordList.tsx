import { memo, useEffect, useMemo, useState } from "react";
import { adminApi } from "./api";
import { FaArrowsRotate, FaCheck, FaChevronRight, FaFileExport, FaFileImport, FaGripVertical, FaPlus, iconOf } from "./icons";
import { useRemoteRows } from "./remote";
import { select, useAdminDispatch, useAdminSelector, useT } from "./store";
import { useText } from "./text";
import { matches, type ChipSpec, type Rec, type TabSpec } from "./types";
import { cn, getAt, valuesAt, compareTr } from "./utils";
import Badge from "./fields/Badge";
import Button from "./fields/Button";
import TextField from "./fields/TextField";
import VirtualList from "./fields/VirtualList";
import LookupImage from "./fields/LookupImage";
import { ItemImg } from "./fields/Pickers";
import BulkBar from "./BulkBar";
import { Modal } from "./fields/Dialogs";
import ExportBody from "./ExportDialog";
import ReorderBody, { orderedKeys } from "./ReorderDialog";
import SelectField from "./fields/SelectField";

interface Row {
  key: string;
  label: string;
  sub: string;
  /** metres to the admin, with list.nearest */
  dist?: number | null;
}

type Pos = { x: number; y: number; z: number };

/** Metres from the admin to the point at a record path, nil when the record has no point there yet. */
function distanceOf(value: unknown, pos: Pos) {
  const p = value as { x?: number; y?: number; z?: number } | undefined;
  if (!p || typeof p.x !== "number" || typeof p.y !== "number") return null;
  return Math.hypot(p.x - pos.x, p.y - pos.y, (p.z ?? pos.z) - pos.z);
}

/** Metres to the nearest point at any of the paths ("[]" walks a list: "blips[]", "duty.points[]"), nil when none is set. */
function nearestOf(r: unknown, paths: string[], pos: Pos) {
  let best: number | null = null;
  for (const path of paths) {
    for (const v of valuesAt(r, path)) {
      const d = distanceOf(v, pos);
      if (d !== null && (best === null || d < best)) best = d;
    }
  }
  return best;
}

const distText = (m: number) => (m < 1000 ? `${Math.round(m)} m` : `${(m / 1000).toFixed(1)} km`);

type SortBy = "nearest" | "label" | "key";
/** the sort picked per tab, kept while the panel is open */
const sortOf: Record<string, SortBy> = {};

export function chipShown(c: ChipSpec, r: Rec, key: string, usedBy: (f: string, p: string, k: string) => number, custom: Record<string, Record<string, unknown>>) {
  if (c.when && ("equals" in c ? getAt(r, c.when) !== c.equals : !getAt(r, c.when))) return false;
  if (c.whenNotUsed && usedBy(c.whenNotUsed.file, c.whenNotUsed.path, key) > 0) return false;
  if (c.whenLookup && custom[c.whenLookup]?.[key] === undefined) return false;
  if (c.whenNoLookup && custom[c.whenNoLookup]?.[key] !== undefined) return false;
  return true;
}

/** Records of a tab: search, filter chips, optional pictures and ticks for a bulk action. */
function RecordList({ tab, selected, onCreate, onImport }: { tab: TabSpec; selected: string | null; onCreate: () => void; onImport: () => void }) {
  const t = useT();
  const dispatch = useAdminDispatch();
  const records = useAdminSelector((s) => s.admin.records[tab.file]) ?? {};
  const custom = useAdminSelector((s) => s.admin.lookups.custom);
  const labelItem = useAdminSelector((s) => s.admin.schema?.files[tab.file]?.labelItem);
  const [exporting, setExporting] = useState(false);
  const [sorting, setSorting] = useState(false);
  const order = tab.list?.order;
  const nearest = tab.list?.nearest;
  // a tab with a world point sorts by distance, name or key; the pick stays for this tab
  const [sortBy, setSortByState] = useState<SortBy>(() => sortOf[tab.id] ?? "nearest");
  useEffect(() => setSortByState(sortOf[tab.id] ?? "nearest"), [tab.id]);
  const setSortBy = (value: string) => {
    const next = value === "label" || value === "key" ? value : "nearest";
    sortOf[tab.id] = next;
    setSortByState(next);
  };
  const byDistance = !!nearest && sortBy === "nearest";
  // the panel hides while a world tool runs: when it comes back the admin may stand somewhere else
  const minimized = useAdminSelector((s) => s.admin.minimized);
  const [pos, setPos] = useState<Pos | null>(null);
  useEffect(() => {
    if (!byDistance || minimized) return;
    let alive = true;
    void adminApi.playerPos().then((p) => {
      if (alive && p) setPos({ x: p.x, y: p.y, z: p.z });
    });
    return () => {
      alive = false;
    };
  }, [byDistance, minimized, tab.id]);
  const { text, labelOf, usedBy } = useText();
  const [query, setQuery] = useState("");
  // picked in the sidebar under the tab (SidebarFilters)
  const filter = useAdminSelector((s) => s.admin.filter[tab.id] ?? "");
  const [ticked, setTicked] = useState<Set<string>>(() => new Set());
  const bulk = tab.list?.bulk;
  const image = tab.list?.image;
  // store = "remote": the server searches and filters, one page at a time, in its own order
  const remote = useRemoteRows(tab, query, filter);

  const rows = useMemo<Row[]>(() => {
    if (remote.on) {
      return remote.keys
        .filter((key) => records[key])
        .map((key) => {
          const r = records[key];
          return { key, label: labelOf(tab.file, key), sub: (tab.list?.sub ?? []).map((s) => text(s, r, key)).filter(Boolean).join(" | ") };
        });
    }
    const q = query.trim().toLocaleLowerCase("tr");
    const filterPath = tab.list?.filter?.path;
    const where = tab.list?.where ?? [];
    const list = Object.keys(records)
      .filter((key) => where.every((w) => matches(w, records[key])))
      .filter((key) => {
        if (!filter || !filterPath) return true;
        const when = tab.list?.filter?.options?.find((option) => String(option.value) === filter)?.when;
        return when ? matches(when, records[key]) : String(getAt(records[key], filterPath) ?? "") === filter;
      })
      .map((key) => {
        const r = records[key];
        const label = labelOf(tab.file, key);
        const sub = (tab.list?.sub ?? []).map((s) => text(s, r, key)).filter(Boolean).join(" | ");
        const extra = (tab.list?.search ?? []).map((p) => String(getAt(r, p) ?? "")).join(" ");
        const dist = byDistance && nearest && pos ? nearestOf(r, typeof nearest === "string" ? [nearest] : nearest, pos) : null;
        return { key, label, sub, dist, search: `${label} ${key} ${sub} ${extra}`.toLocaleLowerCase("tr") };
      })
      .filter((x) => !q || x.search.includes(q));
    // nearest first: what the admin is standing at is the row they came to edit
    if (byDistance && pos) return list.sort((a, b) => (a.dist ?? Infinity) - (b.dist ?? Infinity) || compareTr(a.label, b.label));
    if (nearest && sortBy === "key") return list.sort((a, b) => a.key.localeCompare(b.key, "tr", { numeric: true }));
    // a tab with an order lists records the way the game shows them
    if (!order || (nearest && sortBy === "label")) return list.sort((a, b) => compareTr(a.label, b.label) || a.key.localeCompare(b.key));
    const rank = new Map(orderedKeys(records, order.path, (k) => labelOf(tab.file, k)).map((k, i) => [k, i]));
    return list.sort((a, b) => (rank.get(a.key) ?? 0) - (rank.get(b.key) ?? 0));
  }, [records, query, filter, tab, text, labelOf, order, nearest, byDistance, sortBy, pos, remote.on, remote.keys]);

  const toggle = (key: string) =>
    setTicked((old) => {
      const next = new Set(old);
      if (next.has(key)) next.delete(key);
      else next.add(key);
      return next;
    });

  return (
    <div className="flex h-full min-h-0 flex-col gap-[1.2vh]">
      <div className="flex items-center gap-[1vh]">
        <TextField className="w-auto flex-1" search live value={query} placeholder={t("ADMIN_SEARCH")} onCommit={setQuery} />
        {nearest && (
          <SelectField
            className="w-[19vh] shrink-0"
            value={sortBy}
            onChange={setSortBy}
            options={[
              { value: "nearest", label: t("ADMIN_SORT_NEAREST"), icon: "location-crosshairs" },
              { value: "label", label: t("ADMIN_SORT_NAME"), icon: "font" },
              { value: "key", label: t("ADMIN_SORT_KEY"), icon: "hashtag" },
            ]}
          />
        )}
        {remote.on && (
          <Button variant="ghost" icon={FaArrowsRotate} busy={remote.loading} onClick={remote.reload}>
            {t("ADMIN_REMOTE_RELOAD")}
          </Button>
        )}
        {tab.exportAll && (
          <Button variant="ghost" icon={FaFileExport} disabled={rows.length === 0} onClick={() => setExporting(true)}>
            {t("ADMIN_EXPORT")}
          </Button>
        )}
        {tab.import && (
          <Button variant="ghost" icon={FaFileImport} onClick={onImport}>
            {t(tab.import.button)}
          </Button>
        )}
        {order && (
          <Button variant="ghost" icon={FaGripVertical} disabled={Object.keys(records).length < 2} onClick={() => setSorting(true)}>
            {t("ADMIN_ORDER_BUTTON")}
          </Button>
        )}
        {tab.create && (
          <Button variant="primary" icon={FaPlus} onClick={onCreate}>
            {t("ADMIN_NEW")}
          </Button>
        )}
      </div>
      {bulk ? (
        <BulkBar tab={tab} keys={rows.map((r) => r.key)} ticked={ticked} setTicked={setTicked} />
      ) : (
        <span className="text-[1.2vh] font-semibold uppercase tracking-[0.08em] text-[#FFFFFF59]">{t("ADMIN_LIST_COUNT", rows.length)}</span>
      )}
      <VirtualList
        className="min-h-0 flex-1 pr-[0.6vh]"
        items={rows}
        estimateSize={image ? 7.6 : 6.4}
        gap={0.6}
        getItemKey={(r) => r.key}
        empty={
          <p className="px-[0.4vh] py-[1.4vh] text-[1.4vh] text-[#FFFFFF80]">
            {remote.tooShort ? t("ADMIN_REMOTE_TYPE", tab.list?.minSearch ?? 0) : remote.loading ? t("ADMIN_REMOTE_LOADING") : t("ADMIN_LIST_EMPTY")}
          </p>
        }
        renderItem={(row) => {
          const r = records[row.key];
          const itemPath = tab.list?.itemIcon ?? labelItem;
          const item = itemPath ? getAt(r, itemPath) : undefined;
          const active = row.key === selected;
          const on = ticked.has(row.key);
          return (
            <div
              className={cn(
                "flex min-h-[6.4vh] w-full items-center gap-[1.2vh] rounded-[0.9vh] px-[1.4vh] py-[1vh] transition-[background-color,box-shadow] duration-150 ease-out",
                active ? "bg-accent-soft" : "bg-[#181818] shadow-[0_0_0_0.1vh_rgba(255,255,255,0.06)] hover:bg-[#202020]",
              )}
            >
              {bulk && (
                <button
                  type="button"
                  role="checkbox"
                  aria-checked={on}
                  aria-label={row.label}
                  onClick={() => toggle(row.key)}
                  className={cn(
                    "flex size-[2.4vh] shrink-0 cursor-pointer items-center justify-center rounded-[0.5vh] transition-[background-color] duration-150",
                    on ? "bg-accent text-accent-text" : "bg-[#FFFFFF14] hover:bg-[#FFFFFF29]",
                  )}
                >
                  {on && <FaCheck className="h-[1.2vh] w-[1.2vh]" aria-hidden="true" />}
                </button>
              )}
              <button type="button" onClick={() => dispatch(select({ tab: tab.id, key: row.key }))} className="flex min-w-0 flex-1 cursor-pointer items-center gap-[1.2vh] text-left">
                {image && <LookupImage lookup={image.lookup} recordKey={row.key} icon={iconOf(image.icon ?? "image")} className="size-[5.4vh]" />}
                {typeof item === "string" && <ItemImg item={item} className="size-[3.6vh]" />}
                <span className="flex min-w-[12vh] flex-1 flex-col gap-[0.4vh]">
                  <span className="truncate text-[1.5vh] font-semibold leading-[1.2] text-white">{row.label}</span>
                  <span className="truncate text-[1.25vh] leading-[1.2] text-[#FFFFFF80]">{row.sub || row.key}</span>
                </span>
                {typeof row.dist === "number" && <span className="shrink-0 font-mono text-[1.2vh] leading-[1.2] text-[#FFFFFF73]">{distText(row.dist)}</span>}
                {/* many chips wrap onto more lines instead of squeezing the name */}
                <span className="flex min-w-0 flex-wrap items-center justify-end gap-[0.5vh]">
                  {(tab.list?.chips ?? [])
                    .filter((c) => chipShown(c, r, row.key, usedBy, custom))
                    .map((c, i) => (
                      <Badge key={i} tone={c.tone}>
                        {text(c.text, r, row.key)}
                      </Badge>
                    ))}
                </span>
                <FaChevronRight className="h-[1.2vh] w-[1.2vh] text-[#FFFFFF4D]" aria-hidden="true" />
              </button>
            </div>
          );
        }}
      />
      {remote.more && (
        <Button variant="ghost" busy={remote.loading} onClick={remote.loadMore}>
          {t("ADMIN_REMOTE_MORE")}
        </Button>
      )}
      {order && (
        <Modal open={sorting} onClose={() => setSorting(false)} width="56vh">
          <ReorderBody tab={tab} onDone={() => setSorting(false)} />
        </Modal>
      )}
      {tab.exportAll && (
        <Modal open={exporting} onClose={() => setExporting(false)} width="76vh">
          <ExportBody label={t(tab.label)} records={Object.fromEntries(rows.map((x) => [x.key, records[x.key]]))} onDone={() => setExporting(false)} />
        </Modal>
      )}
    </div>
  );
}

export default memo(RecordList);

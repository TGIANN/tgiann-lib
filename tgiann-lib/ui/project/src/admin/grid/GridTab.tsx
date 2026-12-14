import { memo, useCallback, useEffect, useMemo, useRef, useState } from "react";
import { adminApi } from "../api";
import Card from "../Card";
import { useRecordCtx } from "../fieldCtx";
import Button from "../fields/Button";
import { ConfirmDialog, Modal } from "../fields/Dialogs";
import NumberField from "../fields/NumberField";
import VirtualList from "../fields/VirtualList";
import { FaPen, FaPlus, FaTrash } from "../icons";
import { asRecord, clearFocus, goTo, setGridList, setTab, useAdminDispatch, useAdminSelector, useT } from "../store";
import { useText } from "../text";
import type { GridSpec, Patch, Rec, TabSpec } from "../types";
import { usePatch } from "../usePatch";
import { cn, getAt, vhPx } from "../utils";
import { useOptions } from "../widgets/options";
import GridTile from "./GridTile";
import { catalogOf, fill, GENDERS, isSet, sameCollection, sectionPatch, slotParts, tilesOf, withListPrice, type Gender, type GridCollection, type Tile } from "./gridData";

/** a tile is about this wide; the grid fits as many as the width takes, at least 3 */
const TILE_VH = 16;
const BATCH = 2000;

/** "all": the head of every collection of the slot at once, above the first one */
type Row = { type: "all" } | { type: "head"; coll: GridCollection } | { type: "tiles"; id: string; tiles: Tile[] };

function useColumns(ref: React.RefObject<HTMLDivElement | null>) {
  const [cols, setCols] = useState(4);
  useEffect(() => {
    const el = ref.current;
    if (!el) return;
    const measure = () => setCols(Math.max(3, Math.floor(el.clientWidth / (TILE_VH * vhPx()))));
    measure();
    const ro = new ResizeObserver(measure);
    ro.observe(el);
    return () => ro.disconnect();
  }, [ref]);
  return cols;
}

/** every: the price goes to every collection of the slot */
function SetPriceBody({ every, onSet, onDone }: { every: boolean; onSet: (price: number) => void; onDone: () => void }) {
  const t = useT();
  const [price, setPrice] = useState(100);
  return (
    <>
      <span className="text-[1.9vh] font-semibold leading-[1.2] text-white">{t(every ? "ADMIN_GRID_SET_PRICE_ALL_TITLE" : "ADMIN_GRID_SET_PRICE_TITLE")}</span>
      <p className="text-[1.35vh] leading-[1.5] text-[#FFFFFF99]">{t(every ? "ADMIN_GRID_SET_PRICE_ALL_DESC" : "ADMIN_GRID_SET_PRICE_DESC")}</p>
      <NumberField value={price} onCommit={setPrice} min={0} max={1000000000} step={10} decimals={0} unit="$" />
      <div className="flex justify-end gap-[0.8vh]">
        <Button variant="ghost" onClick={onDone}>
          {t("ADMIN_CANCEL")}
        </Button>
        <Button
          variant="primary"
          onClick={() => {
            onSet(price);
            onDone();
          }}
        >
          {t("ADMIN_GRID_SET_PRICE")}
        </Button>
      </div>
    </>
  );
}

/** Every drawable of the admin's game for one slot, grouped by collection; a tile writes one section of its record. */
function GridTab({ tab }: { tab: TabSpec }) {
  const grid = tab.grid as GridSpec;
  const t = useT();
  const dispatch = useAdminDispatch();
  const { labelOf } = useText();
  const { send, sendMany } = usePatch();
  const file = tab.file;
  const rawCatalog = useAdminSelector((s) => s.admin.lookups.custom[grid.catalog]);
  const records = useAdminSelector((s) => s.admin.records[file]);
  const settingsMain = useAdminSelector((s) => (grid.settings ? s.admin.records[grid.settings]?.main : undefined));
  // the tab where the price lists are made (New list / delete), opened from the source row
  const manageLists = useAdminSelector((s) => (grid.price?.lists ? s.admin.schema?.tabs.find((x) => x.file === grid.price?.lists && !x.grid)?.id : undefined));
  const listRecords = useAdminSelector((s) => (grid.price?.lists ? s.admin.records[grid.price.lists] : undefined));
  const [gender, setGender] = useState<Gender>("male");
  const [pickedSlot, setSlot] = useState(grid.slots[0]?.value ?? "");
  // the price list shown is kept in the store: a link from a list record opens this tab on that list
  const list = useAdminSelector((s) => s.admin.gridList[tab.id] ?? "");
  const setList = (value: string) => dispatch(setGridList({ tab: tab.id, value }));
  const [setPriceFor, setSetPriceFor] = useState<GridCollection[] | null>(null);
  const [confirm, setConfirm] = useState<{ message: string; label: string; run: () => void } | null>(null);
  // a few set tiles among thousands are found again by hiding the rest
  const [onlySet, setOnlySet] = useState(false);
  const box = useRef<HTMLDivElement>(null);
  const cols = useColumns(box);
  const listPath = grid.price?.listPath ?? "lists";

  const catalog = useMemo(() => catalogOf(rawCatalog, gender), [rawCatalog, gender]);
  const settingsCtx = useRecordCtx(grid.settings ?? "", "main", settingsMain ?? {});
  const active = !grid.activeIf || getAt(settingsMain, grid.activeIf) === true;
  const defaultPrice = Number(grid.price?.default ? getAt(settingsMain, grid.price.default) : 0) || 0;
  const lists = useMemo(() => Object.keys(listRecords ?? {}).sort(), [listRecords]);
  const listShown = grid.mode === "price" && list !== "" && lists.includes(list) ? list : "";
  // a priceless slot has nothing to set among the default prices: it is listed while a list is picked
  const slots = useMemo(() => grid.slots.filter((s) => !(grid.mode === "price" && s.priceless && !listShown)), [grid, listShown]);
  const slotSpec = slots.find((s) => s.value === pickedSlot) ?? slots[0];
  const slot = slotSpec?.value ?? "";
  const priceless = grid.mode === "price" && !!slotSpec?.priceless;
  // the card of the tab that holds the default price: the hint of the default prices opens it
  const defaultCard = grid.price?.default ? tab.cards.find((c) => c.fields.some((f) => f.path === grid.price?.default)) : undefined;

  // the preview ped follows the gender picked here
  useEffect(() => {
    if (grid.preview) void adminApi.action({ action: grid.preview, file, values: { gender } });
  }, [grid.preview, file, gender]);

  // select mode: the options are made once here, not by every tile
  const selectSpec = grid.mode === "select" ? grid.select : undefined;
  const selectOptions = useOptions({ source: selectSpec?.source, none: selectSpec?.none });
  const select = useMemo(
    () =>
      selectSpec && {
        options: selectOptions,
        searchPlaceholder: t("ADMIN_SELECT_SEARCH"),
        moreLabel: (count: number) => t("ADMIN_SELECT_MORE", count),
        footer: selectSpec.manage && { label: t(selectSpec.manage.label), onClick: () => dispatch(goTo({ tab: selectSpec.manage?.tab ?? "" })) },
        play: selectSpec.play ? t("ADMIN_GRID_PLAY") : undefined,
      },
    [selectSpec, selectOptions, t, dispatch],
  );

  const setIn = useCallback((record: Rec | undefined) => isSet(grid, record, listShown, listPath), [grid, listShown, listPath]);

  const colls = catalog.slots[slot] ?? [];
  // the tiles depend on the records only while "only set ones" filters them
  const shownRecords = onlySet ? records : undefined;
  const rows = useMemo(() => {
    const out: Row[] = colls.length > 1 ? [{ type: "all" }] : [];
    for (const coll of colls) {
      let tiles = tilesOf(grid, catalog, gender, slot, coll);
      if (onlySet) tiles = tiles.filter((tile) => setIn(shownRecords?.[tile.key]));
      if (onlySet && tiles.length === 0) continue;
      out.push({ type: "head", coll });
      for (let i = 0; i < tiles.length; i += cols) out.push({ type: "tiles", id: `${coll.c}:${i}`, tiles: tiles.slice(i, i + cols) });
    }
    return out;
  }, [colls, grid, catalog, gender, slot, cols, onlySet, setIn, shownRecords]);

  /** the value of the tab's section a tile write leaves (price mode with a list: the whole lists map) */
  const sectionValue = useCallback(
    (record: Rec | undefined, value: unknown): [string, unknown] =>
      listShown ? [listPath, withListPrice(record, listPath, listShown, value as number | undefined)] : [grid.path, value],
    [listShown, listPath, grid.path],
  );

  const onWrite = useCallback(
    (tile: Tile, record: Rec | undefined, value: unknown) => {
      const [section, v] = sectionValue(record, value);
      const patch = sectionPatch(file, tile.key, record, section, v);
      if (patch) void send(patch);
    },
    [file, send, sectionValue],
  );

  /** every tile of these collections (one collection's head, or all of the slot's) */
  const tilesIn = (cs: GridCollection[]) => cs.flatMap((coll) => tilesOf(grid, catalog, gender, slot, coll));

  const writeAll = (cs: GridCollection[], value: (record: Rec | undefined) => unknown) => {
    const patches: Patch[] = [];
    for (const tile of tilesIn(cs)) {
      const record = records?.[tile.key];
      const [section, v] = sectionValue(record, value(record));
      const patch = sectionPatch(file, tile.key, record, section, v);
      if (patch) patches.push(patch);
    }
    for (let i = 0; i < patches.length; i += BATCH) void sendMany(file, patches.slice(i, i + BATCH));
  };

  const onPreview = useCallback(
    (tile: Tile, play?: string) => {
      if (!grid.preview) return;
      const [kind, id] = [slot.slice(0, slot.lastIndexOf("_")), slot.slice(slot.lastIndexOf("_") + 1)];
      void adminApi.action({ action: grid.preview, file, values: { gender, kind, id: Number(id), collection: tile.collection, index: tile.index, play } });
    },
    [grid.preview, file, gender, slot],
  );

  const pickPath = grid.pick ? fill(grid.pick.path, { gender }) : "";
  const pickedValue = asRecord<unknown>(pickPath ? getAt(settingsMain, pickPath) : undefined);
  const onPick = useCallback(
    (tile: Tile) => settingsCtx.set(pickPath, { collection: tile.collection === "" ? "base" : tile.collection, index: tile.index, texture: Number(pickedValue.texture) || 0 }),
    [settingsCtx, pickPath, pickedValue.texture],
  );

  const marked = (cs: GridCollection[]) => tilesIn(cs).filter((tile) => setIn(records?.[tile.key])).length;

  /** the head of one collection, or of all of them (title "All collections"): the same bulk actions on its tiles */
  const header = (cs: GridCollection[], title: string) => {
    const total = cs.reduce((n, coll) => n + coll.l.length, 0);
    const on = marked(cs);
    const every = cs.length > 1;
    let actions = null;
    if (grid.mode === "flag") {
      const all = on === total;
      const label = t(all ? (grid.flag?.bulkOff ?? "ADMIN_GRID_ALL_OFF") : (grid.flag?.bulkOn ?? "ADMIN_GRID_ALL_ON"));
      const run = () => writeAll(cs, () => !all);
      actions = (
        <Button variant={all ? "ghost" : "secondary"} onClick={() => (every ? setConfirm({ message: t("ADMIN_GRID_ALL_CONFIRM"), label, run }) : run())}>
          {label}
        </Button>
      );
    } else if (grid.mode === "select") {
      actions = on > 0 && (
        <Button
          variant="ghost"
          icon={FaTrash}
          onClick={() =>
            setConfirm({ message: every ? t("ADMIN_GRID_CLEAR_ALL_CONFIRM") : t("ADMIN_GRID_CLEAR_CONFIRM", title), label: t("ADMIN_GRID_CLEAR"), run: () => writeAll(cs, () => undefined) })
          }
        >
          {t("ADMIN_GRID_CLEAR")}
        </Button>
      );
    } else if (listShown) {
      actions = (
        <div className="flex gap-[0.6vh]">
          {on < total && (
            <Button icon={FaPlus} onClick={() => writeAll(cs, (r) => asRecord<number>(r?.[listPath])[listShown] ?? (priceless ? 0 : defaultPrice))}>
              {t("ADMIN_GRID_LIST_ADD_ALL")}
            </Button>
          )}
          {on > 0 && (
            <Button
              variant="ghost"
              icon={FaTrash}
              onClick={() =>
                every
                  ? setConfirm({ message: t("ADMIN_GRID_LIST_REMOVE_ALL_CONFIRM", labelOf(grid.price?.lists ?? "", listShown)), label: t("ADMIN_GRID_LIST_REMOVE_ALL"), run: () => writeAll(cs, () => undefined) })
                  : writeAll(cs, () => undefined)
              }
            >
              {t("ADMIN_GRID_LIST_REMOVE_ALL")}
            </Button>
          )}
        </div>
      );
    } else {
      actions = (
        <div className="flex gap-[0.6vh]">
          <Button onClick={() => setSetPriceFor(cs)}>{t("ADMIN_GRID_SET_PRICE")}</Button>
          {on > 0 && (
            <Button
              variant="ghost"
              icon={FaTrash}
              onClick={() => setConfirm({ message: every ? t("ADMIN_GRID_CLEAR_PRICES_ALL_CONFIRM") : t("ADMIN_GRID_CLEAR_PRICES_CONFIRM", title), label: t("ADMIN_GRID_CLEAR_PRICES"), run: () => writeAll(cs, () => undefined) })}
            >
              {t("ADMIN_GRID_CLEAR_PRICES")}
            </Button>
          )}
        </div>
      );
    }
    return (
      <div className={cn("flex items-center gap-[1.2vh] pb-[1vh] pt-[1.6vh]", every && "border-b border-[#FFFFFF14]")}>
        <span className="flex min-w-0 flex-col gap-[0.2vh]">
          <span className="truncate text-[1.55vh] font-semibold text-white">{title}</span>
          <span className="text-[1.2vh] text-[#FFFFFF73]">{t("ADMIN_GRID_COUNT", on, total)}</span>
        </span>
        <div className="ml-auto">{actions}</div>
      </div>
    );
  };

  const slotCount = (value: string) => (catalog.slots[value] ?? []).reduce((n, c) => n + c.l.length, 0);
  // the slot of every tile key of the gender, made once per catalog: a records change walks the records, not the tiles
  const slotOfKey = useMemo(() => {
    const out = new Map<string, string>();
    for (const s of slots) {
      const { kind, id } = slotParts(s.value);
      for (const coll of catalog.slots[s.value] ?? []) {
        for (const index of coll.l) out.set(fill(grid.key, { model: grid.models[gender], kind, id, collection: coll.c, index }), s.value);
      }
    }
    return out;
  }, [slots, catalog, grid, gender]);
  // the set tiles of every slot, shown in the slot list so a few set ones among thousands are found
  const setCounts = useMemo(() => {
    const out: Record<string, number> = {};
    for (const [key, record] of Object.entries(records ?? {})) {
      const s = slotOfKey.get(key);
      if (s !== undefined && setIn(record)) out[s] = (out[s] ?? 0) + 1;
    }
    return out;
  }, [slotOfKey, setIn, records]);

  return (
    <div className="flex h-full min-h-0 gap-[2vh]">
      {/* one slot (masks, armor) has nothing to pick between */}
      {grid.slots.length > 1 && (
      <nav className="flex w-[22vh] shrink-0 flex-col gap-[0.4vh] overflow-y-auto pr-[0.4vh]">
        {slots.map((s) => {
          const count = slotCount(s.value);
          return (
            <button
              key={s.value}
              type="button"
              onClick={() => setSlot(s.value)}
              className={cn(
                "flex h-[4vh] shrink-0 cursor-pointer items-center justify-between rounded-[0.6vh] px-[1.2vh] text-[1.4vh] transition-[background-color,color] duration-150 ease-out",
                s.value === slot ? "bg-accent-soft font-semibold text-accent" : "text-[#FFFFFFCC] hover:bg-[#FFFFFF0D]",
                count === 0 && s.value !== slot && "opacity-40",
              )}
            >
              <span className="truncate">{t(s.label)}</span>
              <span className="flex shrink-0 items-center gap-[0.6vh] font-mono text-[1.2vh] text-[#FFFFFF73]">
                {!!setCounts[s.value] && <span className="text-accent">{setCounts[s.value]}</span>}
                {count}
              </span>
            </button>
          );
        })}
      </nav>
      )}
      <div className="flex min-w-0 flex-1 flex-col gap-[1.2vh]">
        {grid.settings && settingsMain && tab.cards.length > 0 && (
          <div className="flex shrink-0 flex-col gap-[1vh]">
            {tab.cards.map((c, i) => (
              <Card key={i} spec={c} ctx={settingsCtx} />
            ))}
          </div>
        )}
        <div className="flex shrink-0 flex-wrap items-center gap-[0.8vh]">
          <div className="flex rounded-[0.7vh] bg-[#FFFFFF0D] p-[0.3vh]">
            {GENDERS.map((g) => (
              <button
                key={g}
                type="button"
                onClick={() => setGender(g)}
                className={cn("h-[3.4vh] cursor-pointer rounded-[0.5vh] px-[1.4vh] text-[1.35vh] font-medium", g === gender ? "bg-[#333333] text-white" : "text-[#FFFFFF99] hover:text-white")}
              >
                {t(g === "male" ? "ADMIN_OUTFIT_MALE" : "ADMIN_OUTFIT_FEMALE")}
              </button>
            ))}
          </div>
          <button
            type="button"
            aria-pressed={onlySet}
            onClick={() => setOnlySet((v) => !v)}
            className={cn("h-[3.4vh] cursor-pointer rounded-[0.6vh] px-[1.2vh] text-[1.3vh] font-medium", onlySet ? "bg-accent text-accent-text" : "bg-[#FFFFFF0D] text-[#FFFFFFCC] hover:bg-[#FFFFFF1A]")}
          >
            {t("ADMIN_GRID_ONLY_SET")}
          </button>
          {grid.mode === "price" && grid.price?.lists && (
            <>
              <span className="mx-[0.6vh] h-[2.4vh] w-[0.1vh] bg-[#FFFFFF1F]" />
              {["", ...lists].map((l) => (
                <button
                  key={l || "-"}
                  type="button"
                  onClick={() => setList(l)}
                  className={cn("h-[3.4vh] cursor-pointer rounded-[0.6vh] px-[1.2vh] text-[1.3vh] font-medium", l === listShown ? "bg-accent text-accent-text" : "bg-[#FFFFFF0D] text-[#FFFFFFCC] hover:bg-[#FFFFFF1A]")}
                >
                  {l === "" ? t("ADMIN_GRID_DEFAULT_PRICES") : labelOf(grid.price?.lists ?? "", l)}
                </button>
              ))}
              {manageLists && (
                <Button variant="ghost" icon={FaPlus} onClick={() => dispatch(setTab(manageLists))}>
                  {t("ADMIN_GRID_MANAGE_LISTS")}
                </Button>
              )}
            </>
          )}
        </div>
        {(grid.hint || grid.mode === "price" || slotSpec?.hint) && (
          <div className="flex shrink-0 items-center gap-[1.2vh]">
            <p className="min-w-0 flex-1 text-[1.3vh] leading-[1.45] text-[#FFFFFF8C]">
              {slotSpec?.hint ? t(slotSpec.hint) : grid.mode === "price" ? t(listShown ? "ADMIN_GRID_HINT_LIST" : "ADMIN_GRID_HINT_DEFAULT", listShown ? labelOf(grid.price?.lists ?? "", listShown) : defaultPrice) : t(grid.hint ?? "")}
            </p>
            {grid.mode === "price" && !listShown && defaultCard && (
              <Button variant="ghost" icon={FaPen} onClick={() => {
                  // the card opens on the focus; cleared at once so it does not open again on every return to the tab
                  dispatch(goTo({ tab: tab.id, card: defaultCard.title, field: grid.price?.default }));
                  window.setTimeout(() => dispatch(clearFocus()), 80);
                }}>
                {t("ADMIN_GRID_DEFAULT_PRICE_EDIT")}
              </Button>
            )}
          </div>
        )}
        <div ref={box} className={cn("flex min-h-0 flex-1 flex-col", !active && "pointer-events-none opacity-35")}>
          <VirtualList
            className="min-h-0 flex-1 pr-[0.6vh]"
            items={rows}
            estimateSize={TILE_VH + 4}
            getItemKey={(row) => (row.type === "all" ? "all" : row.type === "head" ? `h:${row.coll.c}` : row.id)}
            empty={<p className="py-[2vh] text-center text-[1.4vh] text-[#FFFFFF80]">{t("ADMIN_GRID_EMPTY")}</p>}
            renderItem={(row) =>
              row.type === "all" ? (
                header(colls, t("ADMIN_GRID_ALL_COLLECTIONS"))
              ) : row.type === "head" ? (
                header([row.coll], row.coll.c || t("ADMIN_GRID_BASE"))
              ) : (
                <div className="grid gap-[1vh] pb-[1vh]" style={{ gridTemplateColumns: `repeat(${cols}, minmax(0, 1fr))` }}>
                  {row.tiles.map((tile) => (
                    <GridTile
                      key={tile.key}
                      grid={grid}
                      file={file}
                      tile={tile}
                      list={listShown}
                      defaultPrice={defaultPrice}
                      priceless={priceless}
                      picked={!!grid.pick && sameCollection(pickedValue.collection, tile.collection) && pickedValue.index === tile.index}
                      select={select || undefined}
                      onPreview={onPreview}
                      onWrite={onWrite}
                      onPick={grid.pick ? onPick : undefined}
                    />
                  ))}
                </div>
              )
            }
          />
        </div>
      </div>
      <Modal open={!!setPriceFor} onClose={() => setSetPriceFor(null)}>
        {setPriceFor && <SetPriceBody every={setPriceFor.length > 1} onDone={() => setSetPriceFor(null)} onSet={(price) => writeAll(setPriceFor, () => price)} />}
      </Modal>
      <ConfirmDialog
        open={!!confirm}
        message={confirm?.message ?? ""}
        confirmLabel={confirm?.label ?? ""}
        onConfirm={() => {
          confirm?.run();
          setConfirm(null);
        }}
        onCancel={() => setConfirm(null)}
      />
    </div>
  );
}

export default memo(GridTab);

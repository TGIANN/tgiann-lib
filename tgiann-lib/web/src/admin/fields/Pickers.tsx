import { memo, useCallback, useMemo, useState, type ReactNode } from "react";
import { FaCube, FaXmark } from "../icons";
import { useAdminSelector, useT } from "../store";
import { itemImageUrl, luaPatternToRegExp } from "../types";
import { cn } from "../utils";
import SearchDropdown, { type DropdownOption } from "./SearchDropdown";

const cleanName = (typed: string) => {
  const v = typed.replace(/[^\w.:-]/g, "");
  return v.length > 0 ? v : null;
};

/** Inventory picture of an item; a flat icon when there is none. */
export const ItemImg = memo(function ItemImg({ item, className }: { item: string; className?: string }) {
  // tgiann-lib config.itemImages, shared by every script
  const base = useAdminSelector((s) => s.admin.lookups.itemImages || (s.admin.schema?.images ?? ""));
  // an item can define its own picture path (def.image, e.g. "para/x.webp" in a subfolder); use it over the {item}.webp name
  const image = useAdminSelector((s) => s.admin.lookups.items.find((i) => i.name === item)?.image);
  const [failed, setFailed] = useState<string | null>(null);
  if (!base || !item || failed === item) {
    return (
      <span className={cn("flex size-[3.2vh] shrink-0 items-center justify-center rounded-[0.6vh] bg-[#FFFFFF0D] text-[#FFFFFF4D]", className)}>
        <FaCube className="h-[1.4vh] w-[1.4vh]" aria-hidden="true" />
      </span>
    );
  }
  const src = image ? base.split("{item}")[0] + image : itemImageUrl(base, item);
  return <img src={src} alt="" draggable={false} onError={() => setFailed(item)} className={cn("size-[3.2vh] shrink-0 object-contain", className)} />;
});

/** Lookup lists as dropdown options. */
export function useLookupOptions(source: "items" | "jobs" | "gangs" | "panels"): DropdownOption[] {
  const lookups = useAdminSelector((s) => s.admin.lookups);
  return useMemo(() => {
    if (source === "panels") return lookups.panels.map((p) => ({ value: p.name, label: p.label, sub: p.resource ? `${p.name} | ${p.resource}` : p.name }));
    return lookups[source].map((x) => ({ value: x.name, label: x.label }));
  }, [lookups, source]);
}

type Lead = { label: string; options: DropdownOption[] };

/** One item: the current pick with its picture, the search to change it; lead = suggested items shown first;
 *  filter = Lua pattern the lower cased item name must match to be listed ("^weapon_"). */
export const ItemPicker = memo(function ItemPicker({ value, onChange, className, lead, filter }: { value: string; onChange: (item: string) => void; className?: string; lead?: Lead; filter?: string }) {
  const t = useT();
  const allItems = useLookupOptions("items");
  const options = useMemo(() => {
    if (!filter) return allItems;
    const re = luaPatternToRegExp(filter);
    return allItems.filter((o) => re.test(o.value.toLowerCase()));
  }, [allItems, filter]);
  const labels = useMemo(() => new Map(options.map((o) => [o.value, o.label])), [options]);
  const customLabel = useCallback((v: string) => t("ADMIN_PICK_CUSTOM", v), [t]);
  const icon = useCallback((v: string) => <ItemImg item={v} />, []);
  return (
    // the current pick and the search share a row when there is room, otherwise the search wraps under it
    <div className={cn("flex min-w-0 flex-wrap items-center gap-[1vh]", className)}>
      <span className="flex h-[4.6vh] min-w-[22vh] flex-1 items-center gap-[1vh] rounded-[0.6vh] bg-[#FFFFFF0A] px-[1vh]">
        <ItemImg item={value} />
        <span className="flex min-w-0 flex-col">
          <span className="truncate text-[1.4vh] leading-[1.3] text-white">{value ? (labels.get(value) ?? value) : t("ADMIN_ITEM_NONE")}</span>
          {value && <span className="truncate font-mono text-[1.15vh] leading-[1.3] text-[#FFFFFF73]">{value}</span>}
        </span>
      </span>
      <SearchDropdown
        className="min-w-[22vh] flex-1"
        options={options}
        onSelect={onChange}
        placeholder={t("ADMIN_ITEM_SEARCH")}
        exclude={value ? [value] : undefined}
        allowCustom={cleanName}
        customLabel={customLabel}
        emptyText={t("ADMIN_PICK_EMPTY")}
        renderIcon={icon}
        lead={lead}
      />
    </div>
  );
});

/** A button that turns into an item search while picking (add an ingredient, change an item); Esc or a click outside gives the button back. */
export const ItemPickButton = memo(function ItemPickButton({ onPick, exclude, lead, children }: { onPick: (item: string) => void; exclude?: string[]; lead?: Lead; children: (open: () => void) => ReactNode }) {
  const t = useT();
  const [open, setOpen] = useState(false);
  const options = useLookupOptions("items");
  const customLabel = useCallback((v: string) => t("ADMIN_PICK_CUSTOM", v), [t]);
  const icon = useCallback((v: string) => <ItemImg item={v} />, []);
  if (!open) return <>{children(() => setOpen(true))}</>;
  return (
    <SearchDropdown
      autoFocus
      options={options}
      onSelect={(v) => {
        setOpen(false);
        onPick(v);
      }}
      onClose={() => setOpen(false)}
      placeholder={t("ADMIN_ITEM_SEARCH")}
      exclude={exclude}
      allowCustom={cleanName}
      customLabel={customLabel}
      emptyText={t("ADMIN_PICK_EMPTY")}
      renderIcon={icon}
      lead={lead}
    />
  );
});

interface ChipListProps {
  values: string[];
  onChange: (values: string[]) => void;
  source: "items" | "jobs" | "gangs" | "panels";
  lead?: Lead;
}

/** Names picked from a lookup (jobs, businesses); names the list does not know can be typed in. */
export const ChipList = memo(function ChipList({ values, onChange, source, lead }: ChipListProps) {
  const t = useT();
  const options = useLookupOptions(source);
  const labels = useMemo(() => new Map(options.map((o) => [o.value, o.label])), [options]);
  const customLabel = useCallback((v: string) => t("ADMIN_PICK_CUSTOM", v), [t]);
  const items = source === "items";
  const icon = useCallback((v: string) => <ItemImg item={v} />, []);
  return (
    <div className="flex flex-col gap-[1vh]">
      {values.length > 0 && (
        <div className="flex flex-wrap gap-[0.6vh]">
          {values.map((v) => (
            <span key={v} className={cn("inline-flex h-[3vh] items-center gap-[0.6vh] rounded-full bg-[#FFFFFF14] pr-[0.4vh] text-[1.3vh] text-white", items ? "pl-[0.4vh]" : "pl-[1.2vh]")}>
              {items && <ItemImg item={v} className="size-[2.4vh]" />}
              {labels.get(v) ?? v}
              <button
                type="button"
                aria-label={t("ADMIN_REMOVE")}
                onClick={() => onChange(values.filter((x) => x !== v))}
                className="flex size-[2.2vh] cursor-pointer items-center justify-center rounded-full text-[#FFFFFF99] transition-[background-color,color] duration-150 ease-out hover:bg-[#FFFFFF26] hover:text-white"
              >
                <FaXmark className="h-[1.1vh] w-[1.1vh]" aria-hidden="true" />
              </button>
            </span>
          ))}
        </div>
      )}
      <SearchDropdown
        options={options}
        onSelect={(v) => onChange([...values, v])}
        placeholder={t(source === "panels" ? "ADMIN_PANEL_SEARCH" : source === "jobs" ? "ADMIN_JOB_SEARCH" : source === "gangs" ? "ADMIN_GANG_SEARCH" : "ADMIN_ITEM_SEARCH")}
        exclude={values}
        allowCustom={cleanName}
        customLabel={customLabel}
        emptyText={t("ADMIN_PICK_EMPTY")}
        renderIcon={items ? icon : undefined}
        lead={lead}
      />
    </div>
  );
});

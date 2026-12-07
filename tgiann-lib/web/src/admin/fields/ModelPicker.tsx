import { memo, useMemo, useState } from "react";
import peds from "../peds.json";
import { FaCheck, FaMagnifyingGlass, FaPlus, FaRightLeft, iconOf } from "../icons";
import { useAdminSelector, useT } from "../store";
import { cn } from "../utils";
import Button from "./Button";
import { Modal } from "./Dialogs";
import { type DropdownOption } from "./SearchDropdown";
import VirtualList from "./VirtualList";

const cleanModel = (typed: string) => {
  const v = typed.toLowerCase().replace(/[^\w]/g, "");
  return v.length > 0 ? v : null;
};

/** Picture of a game model from a url template ("{value}" = the model); the template's icon when there is none. */
export const ModelImg = memo(function ModelImg({ model, image, icon, className }: { model: string; image?: string; icon?: string; className?: string }) {
  const [failed, setFailed] = useState<string | null>(null);
  const url = image && model ? image.replace("{value}", model) : "";
  if (!url || failed === url) {
    const Icon = iconOf(icon);
    return (
      <span className={cn("flex size-[4vh] shrink-0 items-center justify-center rounded-[0.6vh] bg-[#FFFFFF0D] text-[#FFFFFF4D]", className)}>
        <Icon className="h-[40%] w-[40%]" aria-hidden="true" />
      </span>
    );
  }
  return <img src={url} alt="" draggable={false} loading="lazy" onError={() => setFailed(url)} className={cn("size-[4vh] shrink-0 rounded-[0.6vh] bg-[#FFFFFF0D] object-contain", className)} />;
});

/** The ped models of the FiveM docs (peds.json), their group under the name. */
const PED_OPTIONS: DropdownOption[] = peds.peds.map((p) => ({ value: p.name, label: p.name, sub: p.group }));
/** Picture url template of a source without an image of its own. */
export const sourceImage = (source?: string) => (source === "peds" ? `${peds.base}{value}.${peds.ext}` : undefined);

/** Models to pick from: a client lookup of the admin's game (model -> label), or a game list (source "peds"). */
export function useModelOptions(lookup?: string, source?: string): DropdownOption[] {
  const models = useAdminSelector((s) => s.admin.lookups.custom[lookup ?? ""]);
  return useMemo(() => {
    if (source === "peds") return PED_OPTIONS;
    return Object.entries(models ?? {})
      .map(([value, label]) => ({ value, label: typeof label === "string" && label !== "" ? label : value, sub: value }))
      .sort((a, b) => a.label.localeCompare(b.label));
  }, [models, source]);
}

interface SearchProps {
  open: boolean;
  onClose: () => void;
  onPick: (model: string) => void;
  /** the model picked now (marked in the list) */
  value?: string;
  lookup?: string;
  /** a game list instead of a lookup ("peds") */
  source?: string;
  image?: string;
  icon?: string;
}

/** Popup search over every model of the admin's game with pictures; a typed name the list lacks can be added (addon
 *  models streamed later). Enter picks the first row, a click picks and closes. */
export const ModelSearch = memo(function ModelSearch({ open, onClose, onPick, value, lookup, source, image, icon }: SearchProps) {
  const t = useT();
  return (
    <Modal open={open} onClose={onClose} width="64vh">
      <span className="text-[1.9vh] font-semibold leading-[1.2] text-white">{t("ADMIN_MODEL_PICK")}</span>
      <ModelSearchBody value={value} lookup={lookup} source={source} image={image} icon={icon} onPick={onPick} />
    </Modal>
  );
});

type Row = { value: string; label: string; sub?: string; custom?: boolean };

function ModelSearchBody({ value, lookup, source, image, icon, onPick }: Omit<SearchProps, "open" | "onClose">) {
  const t = useT();
  const options = useModelOptions(lookup, source);
  const [query, setQuery] = useState("");
  // a list with pictures (the ped models) is a two column grid of big cards, not one line rows
  const grid = source === "peds";
  const rows = useMemo<Row[]>(() => {
    const q = query.trim().toLocaleLowerCase("tr");
    const out: Row[] = q ? options.filter((o) => o.label.toLocaleLowerCase("tr").includes(q) || o.value.includes(q)) : options;
    const custom = cleanModel(query.trim());
    if (custom && !options.some((o) => o.value === custom)) out.unshift({ value: custom, label: t("ADMIN_PICK_CUSTOM", custom), custom: true });
    return out;
  }, [options, query, t]);
  const pairs = useMemo<Row[][]>(() => {
    if (!grid) return [];
    const out: Row[][] = [];
    for (const row of rows) {
      if (row.custom) continue;
      const last = out[out.length - 1];
      if (last && last.length === 1) last.push(row);
      else out.push([row]);
    }
    return out;
  }, [grid, rows]);
  const typed = grid ? rows.find((r) => r.custom) : undefined;
  return (
    <>
      <div className="flex h-[4.4vh] items-center gap-[0.9vh] rounded-[0.6vh] border border-[#FFFFFF14] bg-[#1c1c1c] px-[1.2vh] focus-within:border-accent">
        <FaMagnifyingGlass className="h-[1.4vh] w-[1.4vh] shrink-0 text-[#FFFFFF66]" aria-hidden="true" />
        <input
          autoFocus
          value={query}
          placeholder={t("ADMIN_MODEL_SEARCH")}
          onChange={(e) => setQuery(e.target.value)}
          onKeyDown={(e) => {
            if (e.key === "Enter" && rows[0]) onPick(rows[0].value);
          }}
          className="w-full min-w-0 text-[1.45vh] text-white placeholder:text-[#FFFFFF4D]"
        />
      </div>
      {typed && (
        <button
          type="button"
          onClick={() => onPick(typed.value)}
          className="flex h-[4.4vh] w-full cursor-pointer items-center gap-[1vh] rounded-[0.6vh] bg-[#FFFFFF08] px-[1vh] text-left hover:bg-[#FFFFFF14]"
        >
          <FaPlus className="h-[1.4vh] w-[1.4vh] shrink-0 text-accent" aria-hidden="true" />
          <span className="truncate text-[1.4vh] text-accent">{typed.label}</span>
        </button>
      )}
      {grid ? (
        <VirtualList
          className="h-[50vh] rounded-[0.8vh] bg-[#00000033] p-[0.8vh]"
          items={pairs}
          estimateSize={23}
          gap={0.8}
          getItemKey={(p) => p[0].value}
          empty={<p className="px-[1vh] py-[1.2vh] text-[1.3vh] text-[#FFFFFF80]">{t("ADMIN_PICK_EMPTY")}</p>}
          renderItem={(pair) => (
            <div className="flex gap-[0.8vh]">
              {pair.map((r) => (
                <button
                  key={r.value}
                  type="button"
                  onClick={() => onPick(r.value)}
                  className={cn(
                    "flex min-w-0 flex-1 cursor-pointer flex-col items-center gap-[0.6vh] rounded-[0.8vh] p-[0.8vh] text-center transition-[background-color] duration-150 ease-out",
                    r.value === value ? "bg-accent-soft" : "bg-[#FFFFFF08] hover:bg-[#FFFFFF14]",
                  )}
                >
                  <ModelImg model={r.value} image={image} icon={icon} className="h-[15vh] w-full rounded-[0.6vh]" />
                  <span className="w-full truncate font-mono text-[1.3vh] leading-[1.3] text-white">{r.value}</span>
                  {r.sub && <span className="w-full truncate text-[1.15vh] leading-[1.3] text-[#FFFFFF73]">{r.sub}</span>}
                </button>
              ))}
              {pair.length === 1 && <span className="flex-1" />}
            </div>
          )}
        />
      ) : (
      <VirtualList
        className="h-[50vh] rounded-[0.8vh] bg-[#00000033] p-[0.5vh]"
        items={rows}
        estimateSize={5.4}
        getItemKey={(r) => (r.custom ? `+${r.value}` : r.value)}
        empty={<p className="px-[1vh] py-[1.2vh] text-[1.3vh] text-[#FFFFFF80]">{t("ADMIN_PICK_EMPTY")}</p>}
        renderItem={(r) => (
          <button
            type="button"
            onClick={() => onPick(r.value)}
            className={cn(
              "flex h-[5.4vh] w-full cursor-pointer items-center gap-[1.2vh] rounded-[0.6vh] px-[0.8vh] text-left transition-[background-color] duration-150 ease-out",
              r.value === value && !r.custom ? "bg-accent-soft" : "hover:bg-[#FFFFFF14]",
            )}
          >
            {r.custom ? (
              <span className="flex size-[4vh] shrink-0 items-center justify-center">
                <FaPlus className="h-[1.4vh] w-[1.4vh] text-accent" aria-hidden="true" />
              </span>
            ) : (
              <ModelImg model={r.value} image={image} icon={icon} />
            )}
            <span className="flex min-w-0 flex-1 flex-col">
              <span className={cn("truncate text-[1.4vh] leading-[1.3]", r.custom ? "text-accent" : "text-white")}>{r.label}</span>
              {!r.custom && (r.label !== r.value ? <span className="truncate font-mono text-[1.15vh] leading-[1.3] text-[#FFFFFF73]">{r.value}</span> : r.sub && <span className="truncate text-[1.15vh] leading-[1.3] text-[#FFFFFF73]">{r.sub}</span>)}
            </span>
            {r.value === value && !r.custom && <FaCheck className="h-[1.2vh] w-[1.2vh] shrink-0 text-accent" aria-hidden="true" />}
          </button>
        )}
      />
      )}
    </>
  );
}

interface Props {
  value: string;
  onChange: (model: string) => void;
  lookup?: string;
  /** a game list instead of a lookup ("peds") */
  source?: string;
  image?: string;
  icon?: string;
  className?: string;
  /** inside a list row: as tall as the other row controls */
  compact?: boolean;
}

/** One game model: the current pick with its picture and label, Change opens the model search. */
export const ModelPicker = memo(function ModelPicker({ value, onChange, lookup, source, image, icon, className, compact }: Props) {
  const t = useT();
  const [open, setOpen] = useState(false);
  const options = useModelOptions(lookup, source);
  const label = useMemo(() => options.find((o) => o.value === value)?.label, [options, value]);
  return (
    <div className={cn("flex min-w-[30vh] items-center gap-[1vh] rounded-[0.6vh] bg-[#FFFFFF0A] pl-[0.5vh] pr-[0.4vh]", compact ? "h-[4vh]" : "h-[5vh]", className)}>
      <ModelImg model={value} image={image} icon={icon} className={compact ? "size-[3.2vh]" : undefined} />
      <span className="flex min-w-0 flex-1 flex-col">
        <span className={cn("truncate leading-[1.25] text-white", compact ? "text-[1.3vh]" : "text-[1.4vh]")}>{value ? (label ?? value) : t("ADMIN_MODEL_NONE")}</span>
        {value && label !== value && <span className="truncate font-mono text-[1.1vh] leading-[1.25] text-[#FFFFFF73]">{value}</span>}
      </span>
      <Button variant="ghost" icon={FaRightLeft} onClick={() => setOpen(true)} className={compact ? "h-[3.2vh]" : undefined}>
        {t("ADMIN_MODEL_CHANGE")}
      </Button>
      <ModelSearch
        open={open}
        onClose={() => setOpen(false)}
        value={value}
        lookup={lookup}
        source={source}
        image={image}
        icon={icon}
        onPick={(model) => {
          setOpen(false);
          if (model !== value) onChange(model);
        }}
      />
    </div>
  );
});

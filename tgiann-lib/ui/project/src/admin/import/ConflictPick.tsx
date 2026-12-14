import { useMemo, useState } from "react";
import Button from "../fields/Button";
import VirtualList from "../fields/VirtualList";
import { FaCheck } from "../icons";
import { useT } from "../store";
import type { ImportConflict } from "../types";
import { cn } from "../utils";

export type DuplicateAction = "replace" | "skip" | "both";
type Side = "incoming" | "existing";
type Pick = Record<Side, boolean>;

const NONE: Pick = { incoming: false, existing: false };

function Tick({ on, label, onClick }: { on: boolean; label: string; onClick: () => void }) {
  return (
    <button
      type="button"
      role="checkbox"
      aria-checked={on}
      aria-label={label}
      onClick={onClick}
      className={cn(
        "flex size-[2.4vh] shrink-0 cursor-pointer items-center justify-center rounded-[0.5vh] transition-[background-color] duration-150",
        on ? "bg-accent text-accent-text" : "bg-[#FFFFFF14] hover:bg-[#FFFFFF29]",
      )}
    >
      {on && <FaCheck className="h-[1.2vh] w-[1.2vh]" aria-hidden="true" />}
    </button>
  );
}

function Cell({ on, label, title, sub, onClick }: { on: boolean; label: string; title: string; sub: string; onClick: () => void }) {
  return (
    <div className="flex min-w-0 flex-1 items-center gap-[1vh]">
      <Tick on={on} label={label} onClick={onClick} />
      <span className="flex min-w-0 flex-col gap-[0.3vh]">
        <span className="truncate text-[1.4vh] font-semibold leading-[1.2] text-white">{title}</span>
        <span className="truncate font-mono text-[1.15vh] leading-[1.2] text-[#FFFFFF73]">{sub}</span>
      </span>
    </div>
  );
}

/**
 * Windows' "Let me decide for each file": tick the imported one, the existing one, or both (both = the imported one
 * comes in under a new name). Every row needs at least one tick.
 */
export default function ConflictPick({ conflicts, onDone, onBack }: { conflicts: ImportConflict[]; onDone: (picks: Record<string, DuplicateAction>) => void; onBack: () => void }) {
  const t = useT();
  const [picks, setPicks] = useState<Record<string, Pick>>({});
  const pickOf = (key: string): Pick => picks[key] ?? NONE;
  const toggle = (key: string, side: Side) =>
    setPicks((old) => {
      const cur = old[key] ?? NONE;
      return { ...old, [key]: { ...cur, [side]: !cur[side] } };
    });
  const allOn = (side: Side) => conflicts.every((c) => pickOf(c.key)[side]);
  const toggleAll = (side: Side) => {
    const next = !allOn(side);
    setPicks((old) => Object.fromEntries(conflicts.map((c) => [c.key, { ...(old[c.key] ?? NONE), [side]: next }])));
  };

  const open = useMemo(() => conflicts.filter((c) => !picks[c.key]?.incoming && !picks[c.key]?.existing).length, [conflicts, picks]);
  const finish = () => {
    const out: Record<string, DuplicateAction> = {};
    for (const c of conflicts) {
      const p = pickOf(c.key);
      out[c.key] = p.incoming && p.existing ? "both" : p.incoming ? "replace" : "skip";
    }
    onDone(out);
  };

  return (
    <>
      <div className="flex flex-col gap-[0.8vh]">
        <span className="text-[1.9vh] font-semibold leading-[1.2] text-white">{t("ADMIN_IMPORT_PICK_TITLE", conflicts.length)}</span>
        <p className="text-[1.35vh] leading-[1.5] text-[#FFFFFF99]">{t("ADMIN_IMPORT_PICK_DESC")}</p>
      </div>
      <div className="flex items-center gap-[1.4vh] px-[1.4vh]">
        <div className="flex flex-1 items-center gap-[1vh]">
          <Tick on={allOn("incoming")} label={t("ADMIN_IMPORT_COL_NEW")} onClick={() => toggleAll("incoming")} />
          <span className="text-[1.3vh] font-semibold text-[#FFFFFFB3]">{t("ADMIN_IMPORT_COL_NEW")}</span>
        </div>
        <div className="flex flex-1 items-center gap-[1vh]">
          <Tick on={allOn("existing")} label={t("ADMIN_IMPORT_COL_OLD")} onClick={() => toggleAll("existing")} />
          <span className="text-[1.3vh] font-semibold text-[#FFFFFFB3]">{t("ADMIN_IMPORT_COL_OLD")}</span>
        </div>
      </div>
      <VirtualList
        className="h-[40vh] rounded-[0.8vh] bg-[#00000033] p-[0.5vh]"
        items={conflicts}
        estimateSize={6}
        gap={0.4}
        getItemKey={(c) => c.key}
        renderItem={(c) => {
          const p = pickOf(c.key);
          return (
            <div className={cn("flex h-[6vh] items-center gap-[1.4vh] rounded-[0.6vh] px-[1vh]", !p.incoming && !p.existing ? "bg-[#FFFFFF08]" : "bg-[#181818]")}>
              <Cell on={p.incoming} label={t("ADMIN_IMPORT_COL_NEW")} title={c.label} sub={c.key} onClick={() => toggle(c.key, "incoming")} />
              <Cell on={p.existing} label={t("ADMIN_IMPORT_COL_OLD")} title={c.current} sub={c.key} onClick={() => toggle(c.key, "existing")} />
            </div>
          );
        }}
      />
      {open > 0 && <p className="text-[1.3vh] leading-[1.4] text-[#FBBF24]">{t("ADMIN_IMPORT_PICK_NEED", open)}</p>}
      <div className="flex justify-end gap-[0.8vh]">
        <Button onClick={onBack}>{t("ADMIN_IMPORT_BACK")}</Button>
        <Button variant="primary" disabled={open > 0} onClick={finish}>
          {t("ADMIN_IMPORT_CONTINUE")}
        </Button>
      </div>
    </>
  );
}

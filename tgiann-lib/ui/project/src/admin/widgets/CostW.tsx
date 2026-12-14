import { useState } from "react";
import { type FieldCtx } from "../fieldCtx";
import NumberField from "../fields/NumberField";
import { ItemPicker } from "../fields/Pickers";
import { useT } from "../store";
import { type FieldSpec } from "../types";
import { cn } from "../utils";

type Mode = "free" | "money" | "item";

const modeOf = (v: string): Mode => (v === "" || v === "free" ? "free" : /^\d+$/.test(v) ? "money" : "item");

const MODES: { mode: Mode; label: string }[] = [
  { mode: "free", label: "ADMIN_COST_FREE" },
  { mode: "money", label: "ADMIN_COST_MONEY" },
  { mode: "item", label: "ADMIN_COST_ITEM" },
];

/** What something costs, stored as text: "free", a money amount or an item name. */
export function CostW({ spec, ctx }: { spec: Extract<FieldSpec, { widget: "cost" }>; ctx: FieldCtx }) {
  const t = useT();
  const value = String(ctx.get(spec.path) ?? "");
  // "item" waits here until one is picked: the empty text would be refused
  const [draft, setDraft] = useState<Mode | null>(null);
  const mode = draft ?? modeOf(value);
  const pick = (next: Mode) => {
    setDraft(next === "item" && modeOf(value) !== "item" ? "item" : null);
    if (next === "free") ctx.set(spec.path, "free");
    else if (next === "money" && modeOf(value) !== "money") ctx.set(spec.path, "100");
  };
  return (
    <div className="flex flex-wrap items-center gap-[0.8vh]">
      <div className="flex gap-[0.3vh] rounded-[0.7vh] bg-[#FFFFFF0A] p-[0.3vh]">
        {MODES.map((m) => (
          <button
            key={m.mode}
            type="button"
            aria-pressed={mode === m.mode}
            onClick={() => pick(m.mode)}
            className={cn(
              "h-[3.4vh] cursor-pointer rounded-[0.5vh] px-[1vh] text-[1.3vh] transition-[background-color,color] duration-150 ease-out",
              mode === m.mode ? "bg-accent-soft font-semibold text-accent" : "font-medium text-[#FFFFFFB2] hover:text-white",
            )}
          >
            {t(m.label)}
          </button>
        ))}
      </div>
      {mode === "money" && <NumberField value={Number(value) || 0} min={0} max={1000000000} step={50} decimals={0} unit="$" onCommit={(n) => ctx.set(spec.path, n > 0 ? String(n) : "free")} />}
      {mode === "item" && (
        <ItemPicker
          className="min-w-[46vh] flex-1"
          value={modeOf(value) === "item" ? value : ""}
          onChange={(item) => {
            setDraft(null);
            ctx.set(spec.path, item);
          }}
        />
      )}
    </div>
  );
}

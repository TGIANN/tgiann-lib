import { type FieldCtx } from "../fieldCtx";
import { iconOf } from "../icons";
import { useT } from "../store";
import { type FieldSpec } from "../types";
import { cn } from "../utils";

/** Numbered tiles drawn like inventory slots: a click turns one on or off. Numbers above count stay in the list. */
export function SlotsW({ spec, ctx }: { spec: Extract<FieldSpec, { widget: "slots" }>; ctx: FieldCtx }) {
  const t = useT();
  const count = spec.count ?? 5;
  const picked = ((ctx.get(spec.path) as unknown[] | undefined) ?? []).map(String);
  const Icon = iconOf(spec.icon ?? "gun");
  const toggle = (slot: string) => {
    const next = picked.includes(slot) ? picked.filter((x) => x !== slot) : [...picked, slot];
    ctx.set(spec.path, next.sort((a, b) => Number(a) - Number(b)));
  };
  return (
    <div className="flex flex-wrap gap-[0.8vh]">
      {Array.from({ length: count }, (_, i) => {
        const slot = String(i + 1);
        const on = picked.includes(slot);
        return (
          <button
            key={slot}
            type="button"
            aria-pressed={on}
            onClick={() => toggle(slot)}
            className={cn(
              "relative flex size-[10vh] cursor-pointer flex-col items-center justify-center gap-[0.7vh] rounded-[1vh] border-[0.1vh] transition-[background-color,border-color] duration-150 ease-out",
              on ? "border-accent bg-accent-soft" : "border-[rgba(255,255,255,0.1)] bg-[rgba(217,217,217,0.02)] hover:border-[rgba(255,255,255,0.28)]",
            )}
          >
            <span className={cn("absolute left-[0.8vh] top-[0.5vh] text-[1.4vh] font-semibold", on ? "text-accent" : "text-[#FFFFFF80]")}>{slot}</span>
            <Icon className={cn("h-[2.6vh] w-[2.6vh]", on ? "text-accent" : "text-[#FFFFFF26]")} aria-hidden="true" />
            {(spec.onText || spec.offText) && <span className={cn("text-[1.15vh] font-medium", on ? "text-white" : "text-[#FFFFFF66]")}>{t((on ? spec.onText : spec.offText) ?? "")}</span>}
          </button>
        );
      })}
    </div>
  );
}

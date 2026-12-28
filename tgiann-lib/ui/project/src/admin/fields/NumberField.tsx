import { memo, useEffect, useRef, useState } from "react";
import { FaMinus, FaPlus } from "../icons";
import { useT } from "../store";
import { cn } from "../utils";
import { unitText } from "../../functions/money";

interface Props {
  value: number;
  onCommit: (value: number) => void;
  min?: number;
  max?: number;
  step?: number;
  decimals?: number;
  /** unit stuck to the number ("m", "s", "°"); "$" is the server's currency */
  unit?: string;
  disabled?: boolean;
  className?: string;
}

const btn =
  "flex h-full w-[3.6vh] shrink-0 cursor-pointer items-center justify-center bg-[#262626] text-[#FFFFFFB2] transition-[background-color,color] duration-150 ease-out hover:bg-[#333333] hover:text-white disabled:pointer-events-none disabled:opacity-40";

/** A field that takes decimals always shows one ("1" is written as "1.0"): the owner sees that the
 *  value is a decimal one, and a whole number typed here is stored as a float (handling multipliers,
 *  blip scale...). Only padded, never rounded, so a value finer than the field stays visible:
 *  1 -> "1.0", 0.5 -> "0.5", 0.05 -> "0.05", 0.004 -> "0.004". */
function text(n: number, decimals: number) {
  const s = String(n);
  if (decimals <= 0 || s.includes("e") || s.includes(".")) return s;
  return s + ".0";
}

/** Stepper: - / + commit at once, typing commits on blur, Enter or after 800 ms; Esc reverts. */
function NumberField({ value, onCommit, min = -1e9, max = 1e9, step = 1, decimals = 2, unit, disabled, className }: Props) {
  const t = useT();
  const [local, setLocal] = useState(text(value, decimals));
  const [dirty, setDirty] = useState(false);
  const [seen, setSeen] = useState(value);
  const timer = useRef<number | null>(null);
  const sent = useRef<number | null>(null);

  // a new value from the store replaces the text unless the field is being typed in
  if (seen !== value) {
    setSeen(value);
    if (!dirty) setLocal(text(value, decimals));
  }

  useEffect(
    () => () => {
      if (timer.current) window.clearTimeout(timer.current);
    },
    [],
  );

  const factor = 10 ** decimals;
  const clamp = (n: number) => Math.round(Math.max(min, Math.min(max, n)) * factor) / factor;

  const emit = (next: number) => {
    setLocal(text(next, decimals));
    if (value === sent.current) sent.current = null;
    if (next !== value && next !== sent.current) {
      sent.current = next;
      onCommit(next);
    }
  };

  const commit = (raw: string) => {
    if (timer.current) window.clearTimeout(timer.current);
    timer.current = null;
    setDirty(false);
    const n = Number(raw.replace(",", "."));
    if (!Number.isFinite(n)) return setLocal(text(value, decimals));
    emit(clamp(n));
  };

  const stepBy = (d: number) => {
    if (timer.current) window.clearTimeout(timer.current);
    timer.current = null;
    setDirty(false);
    emit(clamp((Number(local.replace(",", ".")) || 0) + d));
  };

  const [atMin, atMax] = [Number(local) <= min, Number(local) >= max];
  const limit = (n: number) => `${n}${unit ? ` ${unitText(unit)}` : ""}`;

  return (
    <div className={cn("flex h-[4vh] w-[18vh] shrink-0 overflow-hidden rounded-[0.6vh] border border-[#FFFFFF14] bg-[#1c1c1c]", disabled && "opacity-40", className)}>
      {/* a disabled button gets no mouse events: the tip hangs on what is around it */}
      <span className="flex" data-tip={!disabled && atMin ? t("ADMIN_NUMBER_MIN", limit(min)) : undefined}>
        <button type="button" className={btn} disabled={disabled || atMin} onClick={() => stepBy(-step)} aria-label="-">
          <FaMinus className="h-[1.2vh] w-[1.2vh]" />
        </button>
      </span>
      <span className="flex min-w-0 flex-1 items-center justify-center gap-[0.4vh]">
        <input
          value={local}
          disabled={disabled}
          // as wide as its digits (tabular digits are 1ch): the unit sits right after the number, both centred
          size={1}
          style={{ width: `calc(${Math.max(1, local.length)}ch + 0.2vh)` }}
          onChange={(e) => {
            setLocal(e.target.value);
            setDirty(true);
            if (timer.current) window.clearTimeout(timer.current);
            const raw = e.target.value;
            timer.current = window.setTimeout(() => commit(raw), 800);
          }}
          onBlur={() => dirty && commit(local)}
          onKeyDown={(e) => {
            if (e.key === "Enter") commit(local);
            if (e.key === "Escape") {
              e.preventDefault();
              e.stopPropagation();
              setLocal(String(value));
              setDirty(false);
            }
          }}
          className="min-w-0 p-0 text-center text-[1.4vh] font-bold tabular-nums text-white"
        />
        {unit && <span className="shrink-0 text-[1.25vh] font-semibold text-[#FFFFFF73]">{unitText(unit)}</span>}
      </span>
      <span className="flex" data-tip={!disabled && atMax ? t("ADMIN_NUMBER_MAX", limit(max)) : undefined}>
        <button type="button" className={btn} disabled={disabled || atMax} onClick={() => stepBy(step)} aria-label="+">
          <FaPlus className="h-[1.2vh] w-[1.2vh]" />
        </button>
      </span>
    </div>
  );
}

export default memo(NumberField);

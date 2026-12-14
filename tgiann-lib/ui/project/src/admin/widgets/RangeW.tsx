import { type FieldCtx } from "../fieldCtx";
import NumberField from "../fields/NumberField";
import { asRecord, useT } from "../store";
import { type FieldSpec } from "../types";

/** A lowest and a highest value on one row, saved together; moving one end past the other moves that one too. */
export function RangeW({ spec, ctx }: { spec: Extract<FieldSpec, { widget: "range" }>; ctx: FieldCtx }) {
  const t = useT();
  const minKey = spec.minKey ?? "min";
  const maxKey = spec.maxKey ?? "max";
  const value = asRecord<unknown>(ctx.get(spec.path));
  const lo = Number(value[minKey]) || 0;
  const hi = Number(value[maxKey]) || 0;
  const decimals = spec.integer ? 0 : (spec.decimals ?? 0);
  const write = (nextLo: number, nextHi: number) => ctx.set(spec.path, { ...value, [minKey]: nextLo, [maxKey]: nextHi });
  const box = (label: string, v: number, onCommit: (n: number) => void) => (
    <span className="flex items-center gap-[0.8vh]">
      <span className="text-[1.25vh] text-[#FFFFFF99]">{label}</span>
      <NumberField value={v} onCommit={onCommit} min={spec.min} max={spec.max} step={spec.step} decimals={decimals} unit={spec.unit} />
    </span>
  );
  return (
    <span className="flex flex-wrap items-center gap-[1.6vh]">
      {box(t(spec.minLabel ?? "ADMIN_RANGE_MIN"), lo, (n) => write(n, Math.max(n, hi)))}
      {box(t(spec.maxLabel ?? "ADMIN_RANGE_MAX"), hi, (n) => write(Math.min(n, lo), n))}
    </span>
  );
}

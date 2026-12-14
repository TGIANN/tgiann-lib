import { type FieldCtx } from "../fieldCtx";
import NumberField from "../fields/NumberField";
import { useT } from "../store";
import { type FieldSpec } from "../types";
import { Chip } from "../widgets/Chip";

export function AmountW({ spec, ctx }: { spec: Extract<FieldSpec, { widget: "amount" }>; ctx: FieldCtx }) {
  const t = useT();
  const v = ctx.get(spec.path);
  const ranged = Array.isArray(v);
  const [a, b] = Array.isArray(v) ? (v as number[]) : [Number(v ?? 1), Number(v ?? 1)];
  const max = spec.max ?? 1000;
  const min = spec.min ?? 1;
  return (
    <span className="flex items-center gap-[0.8vh]">
      {ranged ? (
        <>
          <NumberField className="w-[15vh]" decimals={0} min={min} max={b} value={a} onCommit={(x) => ctx.set(spec.path, [x, b])} />
          <span className="text-[1.4vh] text-[#FFFFFF66]">-</span>
          <NumberField className="w-[15vh]" decimals={0} min={a} max={max} value={b} onCommit={(x) => ctx.set(spec.path, [a, x])} />
        </>
      ) : (
        <NumberField className="w-[15vh]" decimals={0} min={min} max={max} value={a} onCommit={(x) => ctx.set(spec.path, x)} />
      )}
      <Chip active={ranged} tip={spec.hint ? t(spec.hint) : undefined} onClick={() => ctx.set(spec.path, ranged ? a : [a, Math.max(a + 1, b)])}>
        {t(spec.label ?? "ADMIN_RANGE")}
      </Chip>
    </span>
  );
}

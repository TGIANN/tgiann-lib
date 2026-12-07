import { type FieldCtx } from "../fieldCtx";
import FieldRow from "../fields/FieldRow";
import NumberField from "../fields/NumberField";
import { useT } from "../store";
import { type FieldSpec } from "../types";

export function VecW({ spec, ctx }: { spec: Extract<FieldSpec, { widget: "vec" }>; ctx: FieldCtx }) {
  const t = useT();
  const v = (ctx.get(spec.path) ?? {}) as Record<string, number>;
  const limit = spec.limit ?? 5;
  return (
    <div className="flex flex-col divide-y divide-[#FFFFFF0F]">
      {spec.axes.map((axis) => (
        <FieldRow
          key={axis.key}
          className="py-[1vh]"
          label={t(axis.label)}
          control={
            <NumberField
              value={Number(v[axis.key] ?? 0)}
              step={axis.key === "w" ? 1 : (spec.step ?? 0.01)}
              decimals={spec.decimals ?? 3}
              min={axis.key === "w" ? -360 : -limit}
              max={axis.key === "w" ? 360 : limit}
              unit={axis.key === "w" ? "°" : (spec.unit ?? "m")}
              onCommit={(n) => ctx.set(spec.path, { ...v, [axis.key]: n })}
            />
          }
        />
      ))}
    </div>
  );
}

import { type FieldCtx } from "../fieldCtx";
import NumberField from "../fields/NumberField";
import { useT } from "../store";
import { type FieldSpec } from "../types";
import { round } from "../utils";
import { formatMoney, unitText } from "../../functions/money";

const money = (n: number, unit: string) => (unit === "$" ? formatMoney(Math.round(n)) : `${unit}${Math.round(n).toLocaleString()}`);
const short = (n: number, unit: string) => `${unitText(unit)}${n >= 1e6 ? `${round(n / 1e6, 1)}M` : n >= 1e3 ? `${round(n / 1e3, 1)}k` : n}`;

/** What the stored value comes to on a few bases (a share of the vehicle price on a $50k / $100k / $200k vehicle). */
function Examples({ value, examples }: { value: number; examples: { values: number[]; unit?: string } }) {
  const t = useT();
  const unit = examples.unit ?? "$";
  return (
    <span className="flex items-center gap-[0.4vh]">
      {examples.values.map((base) => (
        <span
          key={base}
          data-tip={t("ADMIN_EXAMPLE_PRICE", short(base, unit), money(value * base, unit))}
          className="flex min-w-[6.4vh] flex-col items-end rounded-[0.5vh] bg-[#FFFFFF0A] px-[0.8vh] py-[0.3vh] tabular-nums leading-[1.25]"
        >
          <span className="text-[1vh] text-[#FFFFFF59]">{short(base, unit)}</span>
          <span className="text-[1.2vh] font-medium text-[#FFFFFFB2]">{money(value * base, unit)}</span>
        </span>
      ))}
    </span>
  );
}

export function NumberW({ spec, ctx }: { spec: Extract<FieldSpec, { widget: "number" }>; ctx: FieldCtx }) {
  const t = useT();
  const scale = spec.scale ?? 1;
  // zeroEmpty: absent shows 0 and 0 is stored as absent; default: what the runtime uses while absent
  const raw = Number(ctx.get(spec.path) ?? spec.default ?? (spec.zeroEmpty ? 0 : (spec.min ?? 0)));
  const decimals = spec.integer ? 0 : (spec.decimals ?? 2);
  const field = (
    <NumberField
      value={round(raw * scale, decimals)}
      min={spec.min}
      max={spec.max}
      step={spec.step}
      decimals={decimals}
      // a unit may be a language key ("days" in the server language) or a sign ($, m)
      unit={spec.unit && t(spec.unit)}
      onCommit={(v) => {
        if (spec.zeroEmpty && v === 0) return ctx.set(spec.path, undefined);
        const stored = v / scale;
        // ms shown as seconds are whole ms; a share shown as percent keeps its decimals
        ctx.set(spec.path, spec.integer || scale < 1 ? Math.round(stored) : round(stored, decimals + Math.round(Math.log10(scale))));
      }}
    />
  );
  if (!spec.examples) return field;
  return (
    <span className="flex items-center gap-[1vh]">
      <Examples value={raw} examples={spec.examples} />
      {field}
    </span>
  );
}

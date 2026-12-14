import { useState } from "react";
import { type FieldCtx } from "../fieldCtx";
import FieldRow from "../fields/FieldRow";
import NumberField from "../fields/NumberField";
import Switch from "../fields/Switch";
import { useT } from "../store";
import { type FieldSpec } from "../types";

/** Flat DUI page on a surface: size (16:9 lock), shift, lift, flips. */
export function ScreenW({ spec, ctx }: { spec: Extract<FieldSpec, { widget: "screen" }>; ctx: FieldCtx }) {
  const t = useT();
  const ratio = spec.ratio ?? 9 / 16;
  const v = (ctx.get(spec.path) ?? {}) as { x: number; y: number; width: number; height: number; lift: number; flipU: boolean; flipV: boolean };
  const [locked, setLocked] = useState(() => Math.abs(v.height / v.width - ratio) < 0.01);
  const set = (patch: Partial<typeof v>) => ctx.set(spec.path, { ...v, ...patch });
  const m = { step: 0.01, decimals: 3, unit: "m" };
  const r = (n: number) => Math.round(n * 1000) / 1000;
  return (
    <div className="flex flex-col divide-y divide-[#FFFFFF0F]">
      <FieldRow
        className="py-[1vh]"
        label={t("ADMIN_SCREEN_WIDTH")}
        hint={t(locked ? "ADMIN_SCREEN_WIDTH_LOCKED_HINT" : "ADMIN_SCREEN_WIDTH_HINT")}
        control={<NumberField {...m} min={0.05} max={10} value={v.width} onCommit={(width) => set(locked ? { width, height: r(width * ratio) } : { width })} />}
      />
      <FieldRow className="py-[1vh]" label={t("ADMIN_SCREEN_HEIGHT")} hint={t("ADMIN_SCREEN_HEIGHT_HINT")} control={<NumberField {...m} min={0.05} max={10} disabled={locked} value={v.height} onCommit={(height) => set({ height })} />} />
      <FieldRow
        className="py-[1vh]"
        label={t("ADMIN_SCREEN_RATIO")}
        hint={t("ADMIN_SCREEN_RATIO_HINT")}
        control={
          <Switch
            checked={locked}
            label={t("ADMIN_SCREEN_RATIO")}
            onChange={(on) => {
              setLocked(on);
              if (on) set({ height: r(v.width * ratio) });
            }}
          />
        }
      />
      <FieldRow className="py-[1vh]" label={t("ADMIN_SCREEN_X")} hint={t("ADMIN_SCREEN_X_HINT")} control={<NumberField {...m} min={-5} max={5} value={v.x} onCommit={(x) => set({ x })} />} />
      <FieldRow className="py-[1vh]" label={t("ADMIN_SCREEN_Y")} hint={t("ADMIN_SCREEN_Y_HINT")} control={<NumberField {...m} min={-5} max={5} value={v.y} onCommit={(y) => set({ y })} />} />
      <FieldRow className="py-[1vh]" label={t("ADMIN_SCREEN_LIFT")} hint={t("ADMIN_SCREEN_LIFT_HINT")} control={<NumberField {...m} step={0.002} min={-1} max={2} value={v.lift} onCommit={(lift) => set({ lift })} />} />
      <FieldRow className="py-[1vh]" label={t("ADMIN_SCREEN_FLIP_U")} hint={t("ADMIN_SCREEN_FLIP_U_HINT")} control={<Switch checked={v.flipU} label={t("ADMIN_SCREEN_FLIP_U")} onChange={(flipU) => set({ flipU })} />} />
      <FieldRow className="py-[1vh]" label={t("ADMIN_SCREEN_FLIP_V")} hint={t("ADMIN_SCREEN_FLIP_V_HINT")} control={<Switch checked={v.flipV} label={t("ADMIN_SCREEN_FLIP_V")} onChange={(flipV) => set({ flipV })} />} />
    </div>
  );
}

import { useState } from "react";
import { adminApi } from "../api";
import { type FieldCtx } from "../fieldCtx";
import Button from "../fields/Button";
import NumberField from "../fields/NumberField";
import { FaCrosshairs, FaMapLocationDot, FaPersonWalkingArrowRight } from "../icons";
import { useT } from "../store";
import { type FieldSpec } from "../types";
import { round } from "../utils";

export function CoordsW({ spec, ctx }: { spec: Extract<FieldSpec, { widget: "coords" }>; ctx: FieldCtx }) {
  const t = useT();
  const [picking, setPicking] = useState(false);
  const mode = spec.mode ?? "point4";
  const v = (ctx.get(spec.path) ?? { x: 0, y: 0, z: 0, w: 0 }) as Record<string, number>;
  const axes = mode === "point4" ? (["x", "y", "z", "w"] as const) : (["x", "y", "z"] as const);
  const store = (p: { x: number; y: number; z: number; w?: number }) =>
    ctx.set(spec.path, mode === "point4" ? { x: round(p.x, 2), y: round(p.y, 2), z: round(p.z, 2), w: round(p.w ?? 0, 2) } : { x: round(p.x, 2), y: round(p.y, 2), z: round(p.z, 2) });
  return (
    <div className="flex flex-col gap-[1.2vh]">
      <div className="grid grid-cols-[repeat(auto-fill,minmax(24vh,1fr))] gap-x-[1.6vh] gap-y-[1vh]">
        {axes.map((axis) => (
          <label key={axis} className="flex items-center gap-[1vh]">
            <span className="w-[2.4vh] text-[1.35vh] font-semibold uppercase text-[#FFFFFF80]">{axis === "w" ? "°" : axis}</span>
            <NumberField
              className="w-auto flex-1"
              value={Number(v[axis] ?? 0)}
              step={axis === "w" ? 5 : 0.05}
              decimals={2}
              min={axis === "w" ? -360 : -20000}
              max={axis === "w" ? 360 : 20000}
              onCommit={(n) => ctx.set(spec.path, { ...v, [axis]: n })}
            />
          </label>
        ))}
      </div>
      <div className="flex flex-wrap gap-[0.8vh]">
        {spec.place !== false && (
          <Button
            variant="primary"
            icon={FaCrosshairs}
            disabled={picking}
            onClick={async () => {
              setPicking(true);
              const res = await adminApi.pick({ file: ctx.file, key: ctx.key, path: spec.path, mode, value: v });
              setPicking(false);
              if (res) store(res);
            }}
          >
            {t("ADMIN_PLACE")}
          </Button>
        )}
        {spec.moveHere !== false && (
          <Button
            variant="ghost"
            icon={FaMapLocationDot}
            onClick={async () => {
              const pos = await adminApi.playerPos();
              if (pos) store(pos);
            }}
          >
            {t("ADMIN_MOVE_HERE")}
          </Button>
        )}
        <Button variant="ghost" icon={FaPersonWalkingArrowRight} onClick={() => void adminApi.teleport(ctx.file, ctx.key, spec.path)}>
          {t("ADMIN_TELEPORT")}
        </Button>
      </div>
    </div>
  );
}

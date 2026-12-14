import { useState } from "react";
import { adminApi } from "../api";
import { absPath, type FieldCtx } from "../fieldCtx";
import Button from "../fields/Button";
import IconButton from "../fields/IconButton";
import { FaCrosshairs, FaPersonWalkingArrowRight } from "../icons";
import { useT } from "../store";
import { type FieldSpec } from "../types";
import { round } from "../utils";
import { readMarker } from "./MarkerW";

type Point = { x: number; y: number; z: number; w?: number };

/** "x, y, z · w°" of a point (2 decimals). */
export function pointText(p: Point, heading: boolean) {
  const xyz = `${p.x.toFixed(2)}, ${p.y.toFixed(2)}, ${p.z.toFixed(2)}`;
  return heading && typeof p.w === "number" ? `${xyz} · ${Math.round(p.w)}°` : xyz;
}

/** A model name read from the record for the pick ghost, undefined when none is set. */
export const propOf = (v: unknown) => (typeof v === "string" && v !== "" ? v : undefined);

/** One world point as text with Place (the script's world tool, else the freecam pick) and Teleport; never typed in. */
export function PointW({ spec, ctx }: { spec: Extract<FieldSpec, { widget: "point" }>; ctx: FieldCtx }) {
  const t = useT();
  const [busy, setBusy] = useState(false);
  const mode = spec.mode ?? "point";
  const v = ctx.get(spec.path) as Point | undefined;
  const has = !!v && typeof v.x === "number";
  const path = absPath(ctx, spec.path);
  const marker = spec.marker && !spec.tool ? readMarker(ctx.get(spec.marker)) : undefined;
  // the ped that stands here (model + idle): the pick ghost is that ped doing its scenario / animation
  const ped = spec.ped && !spec.tool ? (ctx.get(spec.ped) as unknown) : undefined;
  // the prop that stands here: the pick ghost is that model
  const prop = spec.prop && !spec.tool ? propOf(ctx.get(spec.prop)) : undefined;
  const place = async () => {
    setBusy(true);
    const res = spec.tool
      ? ((await adminApi.worldEdit({ file: ctx.file, key: ctx.key, path, tool: spec.tool, value: v })) as Point | null)
      : await adminApi.pick({ file: ctx.file, key: ctx.key, path, mode, value: v, marker, ped, prop, player: spec.player && !spec.tool ? true : undefined });
    setBusy(false);
    if (!res) return;
    const p = { ...res, x: round(res.x, 2), y: round(res.y, 2), z: round(res.z, 2) };
    // the point and its marker's size in one write of their parent object (two sets in one render overwrite each other)
    const split = (s: string) => [s.slice(0, s.lastIndexOf(".")), s.slice(s.lastIndexOf(".") + 1)];
    const [parent, pointKey] = split(spec.path);
    const [markerParent, markerKey] = spec.marker ? split(spec.marker) : ["", ""];
    if (marker && parent && parent === markerParent && "size" in res && typeof res.size === "number") {
      const base = (ctx.get(parent) as Record<string, unknown> | undefined) ?? {};
      ctx.set(parent, { ...base, [pointKey]: { x: p.x, y: p.y, z: p.z }, [markerKey]: { ...marker, size: round(res.size, 2) } });
      return;
    }
    // a tool may return more than the point (a tilt): kept as it came
    if (mode === "point4") ctx.set(spec.path, { ...p, w: round(res.w ?? 0, 2) });
    else ctx.set(spec.path, spec.tool ? p : { x: p.x, y: p.y, z: p.z });
  };
  return (
    <span className="flex min-w-0 items-center gap-[0.8vh]">
      <span className="min-w-0 truncate font-mono text-[1.2vh] text-[#FFFFFF80]">{has ? pointText(v, mode === "point4") : t("ADMIN_POINT_NOT_SET")}</span>
      <Button variant={has ? "ghost" : "primary"} icon={FaCrosshairs} disabled={busy} onClick={() => void place()}>
        {t("ADMIN_PLACE")}
      </Button>
      {has && <IconButton icon={FaPersonWalkingArrowRight} label={t("ADMIN_TELEPORT")} onClick={() => void adminApi.teleport(ctx.file, ctx.key, path)} />}
    </span>
  );
}

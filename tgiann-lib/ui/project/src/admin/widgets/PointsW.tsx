import { useState } from "react";
import { adminApi } from "../api";
import { FieldControl } from "../Field";
import { absPath, type FieldCtx } from "../fieldCtx";
import Button from "../fields/Button";
import { ConfirmDialog } from "../fields/Dialogs";
import IconButton from "../fields/IconButton";
import VirtualList from "../fields/VirtualList";
import { FaCrosshairs, FaPersonWalkingArrowRight, FaPlus, FaTrash, iconOf } from "../icons";
import { pushToast, useAdminDispatch, useAdminSelector, useT } from "../store";
import { type FieldSpec, type Rec } from "../types";
import { getAt, round, setAt } from "../utils";
import { pointText, propOf } from "./PointW";

type Point = { x: number; y: number; z: number; w?: number };
type Spec = Extract<FieldSpec, { widget: "points" }>;

/** What a tool returned last (a new point starts from the last model); a viewer convenience, so storage may fail. */
function readLast(key: string): unknown {
  try {
    const raw = window.localStorage.getItem(key);
    return raw ? JSON.parse(raw) : undefined;
  } catch {
    return undefined;
  }
}

function writeLast(key: string, value: unknown) {
  try {
    window.localStorage.setItem(key, JSON.stringify(value));
  } catch {
    // private window or blocked storage: nothing to remember
  }
}

const isPoint = (v: unknown): v is Point => !!v && typeof (v as Point).x === "number";

/** Several world points (vec4 / vec3 list, or objects with a point at object.coord): each one is placed with the
 *  script's world tool, never typed in. Long lists scroll in a virtual list. */
export function PointsW({ spec, ctx, compact }: { spec: Spec; ctx: FieldCtx; compact?: boolean }) {
  const t = useT();
  const dispatch = useAdminDispatch();
  const resource = useAdminSelector((s) => s.admin.resource);
  const [busy, setBusy] = useState(false);
  const [clearing, setClearing] = useState(false);
  const list = (ctx.get(spec.path) as unknown[] | undefined) ?? [];
  const obj = spec.object;
  const heading = spec.heading !== false;
  const abs = absPath(ctx, spec.path);
  const lastKey = `tgi-admin:${resource}:${spec.tool}`;
  // a tool may return more than x, y, z, w (a prop's tilt): those are kept as they came
  const r = (p: Point): Point => {
    const out: Point = { ...p, x: round(p.x, 3), y: round(p.y, 3), z: round(p.z, 3) };
    if (typeof p.w === "number") out.w = round(p.w, 2);
    return out;
  };
  const setList = (next: unknown[]) => ctx.set(spec.path, next);

  const pickPoint = async (current: unknown): Promise<Point | null> => {
    const res = await adminApi.pick({ file: ctx.file, key: ctx.key, path: abs, mode: heading ? "point4" : "point", value: current, prop: spec.prop ? propOf(ctx.get(spec.prop)) : undefined });
    return res ? { x: res.x, y: res.y, z: res.z, w: heading ? res.w : undefined } : null;
  };

  const place = async (i: number | null) => {
    setBusy(true);
    const current = i === null ? undefined : obj ? (list[i] as Rec | undefined)?.[obj.coord] : list[i];
    // without a tool the freecam pick places it, showing the record's prop when one is set
    const value = spec.tool
      ? await adminApi.worldEdit({ file: ctx.file, key: ctx.key, path: abs, tool: spec.tool, value: i === null ? undefined : list[i], last: i === null ? readLast(lastKey) : undefined })
      : await pickPoint(current);
    setBusy(false);
    if (!value) return;
    if (spec.tool) writeLast(lastKey, value);
    let next: unknown;
    if (!obj) next = r(value as Point);
    else {
      // the tool answers a point (written at coord) or a whole row
      const row = (i === null ? (obj.newRow ?? {}) : list[i]) as Rec;
      next = isPoint(value) ? { ...row, [obj.coord]: r(value) } : { ...(i === null ? (obj.newRow ?? {}) : {}), ...(value as Rec) };
    }
    setList(i === null ? [...list, next] : list.map((p, j) => (j === i ? next : p)));
  };

  const runAction = async (a: NonNullable<NonNullable<Spec["object"]>["actions"]>[number], i: number) => {
    setBusy(true);
    const res = await adminApi.action({ action: a.action, file: ctx.file, key: ctx.key, values: { path: abs, index: i + 1, row: list[i] }, hide: a.hide });
    setBusy(false);
    const msg = res?.msgKey ?? (res?.ok ? undefined : res?.errKey);
    if (msg) dispatch(pushToast(t(msg, ...(res?.msgArgs ?? [])), res?.ok ? "info" : "error"));
  };

  const renderRow = (item: unknown, i: number) => {
    const row = item as Rec;
    const p = obj ? row?.[obj.coord] : item;
    const rowCtx: FieldCtx = {
      file: ctx.file,
      key: ctx.key,
      record: row,
      root: ctx.root ?? ctx.record,
      base: `${abs}.${i + 1}`,
      row: true,
      get: (path) => getAt(row, path),
      set: (path, v) => setList(list.map((x, j) => (j === i ? setAt(x, path, v) : x))),
    };
    return (
      <div className="flex flex-col gap-[0.8vh] rounded-[0.8vh] bg-[#FFFFFF08] px-[1.2vh] py-[0.8vh]">
        <div className="flex items-center gap-[1vh]">
          <span className="flex min-w-0 flex-1 flex-col gap-[0.2vh]">
            <span className="text-[1.4vh] font-medium text-white">{t("ADMIN_POINT_N", i + 1)}</span>
            <span className="truncate font-mono text-[1.15vh] text-[#FFFFFF66]">{isPoint(p) ? pointText(p, heading) : t("ADMIN_POINT_NOT_SET")}</span>
          </span>
          {obj?.actions?.map((a) => (
            <Button key={a.action} variant="ghost" icon={a.icon ? iconOf(a.icon) : undefined} disabled={busy} onClick={() => void runAction(a, i)}>
              {t(a.label)}
            </Button>
          ))}
          <Button variant="primary" icon={FaCrosshairs} disabled={busy} onClick={() => void place(i)}>
            {t("ADMIN_PLACE")}
          </Button>
          <Button variant="ghost" icon={FaPersonWalkingArrowRight} onClick={() => void adminApi.teleport(ctx.file, ctx.key, obj ? `${abs}.${i + 1}.${obj.coord}` : `${abs}.${i + 1}`)}>
            {t("ADMIN_TELEPORT")}
          </Button>
          <IconButton icon={FaTrash} tone="danger" label={t("ADMIN_REMOVE")} onClick={() => setList(list.filter((_, j) => j !== i))} />
        </div>
        {obj?.fields && obj.fields.length > 0 && (
          <div className="flex flex-wrap items-end gap-[0.8vh]">
            {obj.fields.map((f) =>
              f.label ? (
                <label key={f.path + f.widget} className="flex flex-col gap-[0.4vh]">
                  <span className="text-[1.15vh] font-medium text-[#FFFFFF80]">{t(f.label)}</span>
                  <FieldControl spec={f} ctx={rowCtx} />
                </label>
              ) : (
                <FieldControl key={f.path + f.widget} spec={f} ctx={rowCtx} />
              ),
            )}
          </div>
        )}
      </div>
    );
  };

  const clearDialog = (
    <ConfirmDialog
      open={clearing}
      message={t("ADMIN_CLEAR_ALL_CONFIRM", list.length)}
      confirmLabel={t("ADMIN_CLEAR_ALL")}
      onCancel={() => setClearing(false)}
      onConfirm={() => {
        setClearing(false);
        setList([]);
      }}
    />
  );

  // a closed card: add and clear from its header, without opening the list
  if (compact) {
    return (
      <>
        {list.length < (spec.max ?? 50) && <IconButton icon={FaPlus} label={t("ADMIN_POINT_ADD")} disabled={busy} onClick={() => void place(null)} />}
        {spec.clear && list.length > 0 && <IconButton icon={FaTrash} tone="danger" label={t("ADMIN_CLEAR_ALL")} onClick={() => setClearing(true)} />}
        {clearDialog}
      </>
    );
  }

  return (
    <div className="flex flex-col gap-[1vh]">
      {list.length === 0 && <p className="text-[1.3vh] text-[#FFFFFF80]">{t("ADMIN_POINT_EMPTY")}</p>}
      {list.length > 12 ? (
        <VirtualList className="max-h-[44vh] pr-[0.6vh]" items={list} estimateSize={obj?.fields?.length ? 11 : 6} gap={1} getItemKey={(_, i) => i} renderItem={renderRow} />
      ) : (
        list.map((item, i) => <div key={i}>{renderRow(item, i)}</div>)
      )}
      <div className="flex gap-[0.8vh]">
        {list.length < (spec.max ?? 50) && (
          <Button variant="ghost" icon={FaPlus} disabled={busy} onClick={() => void place(null)}>
            {t("ADMIN_POINT_ADD")}
          </Button>
        )}
        {spec.clear && list.length > 0 && (
          <Button variant="ghost" icon={FaTrash} onClick={() => setClearing(true)}>
            {t("ADMIN_CLEAR_ALL")}
          </Button>
        )}
      </div>
      {clearDialog}
    </div>
  );
}

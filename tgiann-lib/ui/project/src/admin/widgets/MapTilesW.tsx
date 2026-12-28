import { useEffect, useMemo, useRef, useState, type PointerEvent } from "react";
import { FaCrosshairs, FaXmark } from "react-icons/fa6";
import { adminApi } from "../api";
import { type FieldCtx } from "../fieldCtx";
import Button from "../fields/Button";
import { ConfirmDialog } from "../fields/Dialogs";
import { iconOf } from "../icons";
import { pushToast, useAdminDispatch, useAdminSelector, useT } from "../store";
import { type FieldSpec } from "../types";
import { cn } from "../utils";

type Spec = Extract<FieldSpec, { widget: "mapTiles" }>;

const NO_STATES: Record<string, unknown> = {};
const MAX_ZOOM = 12;
/** a press that moved less than this is a click on one tile */
const CLICK_PX = 4;

interface View {
  /** pixels per metre */
  scale: number;
  /** world point in the middle of the picture */
  x: number;
  y: number;
}

interface Drag {
  pan: boolean;
  /** a drag that starts on a picked tile takes tiles out */
  remove: boolean;
  startX: number;
  startY: number;
  lastX: number;
  lastY: number;
  moved: boolean;
}

/**
 * A map cut into square tiles the owner picks from: a click takes one, a drag a rectangle, a legend entry every tile of
 * that state. The buttons run a script action with the picked tiles (values.tiles = "x_y" keys, tile x covers
 * x * tile .. (x + 1) * tile metres); tiles the action returns stay picked.
 */
export function MapTilesW({ spec, ctx }: { spec: Spec; ctx: FieldCtx }) {
  const t = useT();
  const dispatch = useAdminDispatch();
  const states = useAdminSelector((s) => s.admin.lookups.custom[spec.lookup]) ?? NO_STATES;
  const canvas = useRef<HTMLCanvasElement>(null);
  const [picked, setPicked] = useState<ReadonlySet<string>>(new Set());
  const [image, setImage] = useState<HTMLImageElement | null>(null);
  const [size, setSize] = useState({ w: 0, h: 0 });
  const [view, setView] = useState<View | null>(null);
  const [drag, setDrag] = useState<Drag | null>(null);
  const [player, setPlayer] = useState<{ x: number; y: number } | null>(null);
  const [busy, setBusy] = useState<string | null>(null);
  const [asking, setAsking] = useState<Spec["buttons"][number] | null>(null);
  const { minX, minY, maxX, maxY } = spec.bounds;

  const fit = useMemo<View>(() => ({ scale: Math.min(size.w / (maxX - minX), size.h / (maxY - minY)), x: (minX + maxX) / 2, y: (minY + maxY) / 2 }), [size, minX, minY, maxX, maxY]);
  const shown = view ?? fit;

  useEffect(() => {
    const img = new Image();
    img.onload = () => setImage(img);
    img.src = spec.image;
    void adminApi.playerPos().then((p) => p && setPlayer({ x: p.x, y: p.y }));
  }, [spec.image]);

  useEffect(() => {
    const el = canvas.current;
    if (!el) return;
    const observer = new ResizeObserver(() => setSize({ w: el.clientWidth, h: el.clientHeight }));
    observer.observe(el);
    return () => observer.disconnect();
  }, []);

  const toWorld = (px: number, py: number) => ({ x: shown.x + (px - size.w / 2) / shown.scale, y: shown.y - (py - size.h / 2) / shown.scale });
  const tileAt = (px: number, py: number) => {
    const p = toWorld(px, py);
    return { x: Math.floor(p.x / spec.tile), y: Math.floor(p.y / spec.tile) };
  };

  useEffect(() => {
    const el = canvas.current;
    const g = el?.getContext("2d");
    if (!el || !g || !size.w) return;
    const ratio = window.devicePixelRatio || 1;
    el.width = Math.round(size.w * ratio);
    el.height = Math.round(size.h * ratio);
    g.setTransform(ratio, 0, 0, ratio, 0, 0);
    const sx = (x: number) => size.w / 2 + (x - shown.x) * shown.scale;
    const sy = (y: number) => size.h / 2 - (y - shown.y) * shown.scale;
    if (image) g.drawImage(image, sx(minX), sy(maxY), (maxX - minX) * shown.scale, (maxY - minY) * shown.scale);
    const side = spec.tile * shown.scale;
    const place = (key: string) => {
      const [x, y] = key.split("_").map(Number);
      return [sx(x * spec.tile), sy((y + 1) * spec.tile)] as const;
    };
    const colors = new Map(spec.states.map((s) => [s.value, s.color]));
    for (const [key, state] of Object.entries(states)) {
      const color = colors.get(String(state));
      const [x, y] = place(key);
      if (!color || x > size.w || y > size.h || x + side < 0 || y + side < 0) continue;
      g.fillStyle = color;
      g.fillRect(x + 0.5, y + 0.5, side - 1, side - 1);
    }
    const accent = getComputedStyle(el).color;
    for (const key of picked) {
      const [x, y] = place(key);
      g.globalAlpha = 0.45;
      g.fillStyle = accent;
      g.fillRect(x + 0.5, y + 0.5, side - 1, side - 1);
      g.globalAlpha = 1;
      g.strokeStyle = accent;
      g.strokeRect(x + 1, y + 1, side - 2, side - 2);
    }
    g.globalAlpha = 1;
    if (drag && !drag.pan && drag.moved) {
      g.strokeStyle = "#FFFFFF";
      g.setLineDash([4, 3]);
      g.strokeRect(drag.startX, drag.startY, drag.lastX - drag.startX, drag.lastY - drag.startY);
      g.setLineDash([]);
    }
    if (player) {
      g.beginPath();
      g.arc(sx(player.x), sy(player.y), 5, 0, Math.PI * 2);
      g.fillStyle = "#FFFFFF";
      g.fill();
      g.lineWidth = 2;
      g.strokeStyle = "#000000";
      g.stroke();
      g.lineWidth = 1;
    }
  }, [image, size, shown, states, picked, drag, player, spec, minX, minY, maxX, maxY]);

  // React listens to the wheel passively: the panel would scroll along
  useEffect(() => {
    const el = canvas.current;
    if (!el) return;
    const onWheel = (e: WheelEvent) => {
      e.preventDefault();
      setView((old) => {
        const from = old ?? fit;
        const scale = Math.max(fit.scale, Math.min(fit.scale * MAX_ZOOM, from.scale * (e.deltaY < 0 ? 1.25 : 0.8)));
        if (scale === fit.scale) return null;
        const dx = e.offsetX - size.w / 2;
        const dy = e.offsetY - size.h / 2;
        // the point under the cursor stays there
        return { scale, x: from.x + dx / from.scale - dx / scale, y: from.y - dy / from.scale + dy / scale };
      });
    };
    el.addEventListener("wheel", onWheel, { passive: false });
    return () => el.removeEventListener("wheel", onWheel);
  }, [fit, size]);

  const onDown = (e: PointerEvent<HTMLCanvasElement>) => {
    if (busy) return;
    e.currentTarget.setPointerCapture(e.pointerId);
    const { offsetX: x, offsetY: y } = e.nativeEvent;
    const tile = tileAt(x, y);
    setDrag({ pan: e.button !== 0, remove: picked.has(`${tile.x}_${tile.y}`), startX: x, startY: y, lastX: x, lastY: y, moved: false });
  };
  const onMove = (e: PointerEvent<HTMLCanvasElement>) => {
    if (!drag) return;
    const { offsetX: x, offsetY: y } = e.nativeEvent;
    if (drag.pan) setView({ scale: shown.scale, x: shown.x - (x - drag.lastX) / shown.scale, y: shown.y + (y - drag.lastY) / shown.scale });
    setDrag({ ...drag, lastX: x, lastY: y, moved: drag.moved || Math.hypot(x - drag.startX, y - drag.startY) > CLICK_PX });
  };
  const onUp = () => {
    if (drag && !drag.pan) {
      const a = tileAt(drag.startX, drag.startY);
      const b = drag.moved ? tileAt(drag.lastX, drag.lastY) : a;
      const next = new Set(picked);
      for (let y = Math.min(a.y, b.y); y <= Math.max(a.y, b.y); y++) {
        for (let x = Math.min(a.x, b.x); x <= Math.max(a.x, b.x); x++) {
          const key = `${x}_${y}`;
          // a rectangle leaves out the sea, one click reaches any place (an island the standard map does not have)
          if (drag.remove) next.delete(key);
          else if (!drag.moved || states[key] !== undefined) next.add(key);
        }
      }
      setPicked(next);
    }
    setDrag(null);
  };

  const pickAround = async () => {
    const p = await adminApi.playerPos();
    if (!p) return;
    setPlayer({ x: p.x, y: p.y });
    const next = new Set(picked);
    for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) next.add(`${Math.floor(p.x / spec.tile) + dx}_${Math.floor(p.y / spec.tile) + dy}`);
    setPicked(next);
  };

  const run = async (button: Spec["buttons"][number]) => {
    setBusy(button.action);
    const res = await adminApi.action({ action: button.action, file: ctx.file, key: ctx.key, values: { tiles: [...picked] }, hide: button.hide });
    setBusy(null);
    if (res?.ok) setPicked(new Set(Array.isArray(res.tiles) ? res.tiles : []));
    const msg = res?.msgKey ?? (res?.ok ? undefined : res?.errKey);
    if (msg) dispatch(pushToast(t(msg, ...(res?.msgArgs ?? [])), res?.ok ? "info" : "error"));
  };

  const counts = useMemo(() => {
    const out: Record<string, number> = {};
    for (const state of Object.values(states)) out[String(state)] = (out[String(state)] ?? 0) + 1;
    return out;
  }, [states]);
  const minutes = Math.ceil((picked.size * (spec.seconds ?? 0)) / 60);

  return (
    <div className="flex flex-col gap-[1vh]">
      <div className="flex flex-wrap items-center gap-[0.8vh]">
        <Button onClick={() => setPicked(new Set(Object.keys(states)))}>{t("ADMIN_MAP_ALL")}</Button>
        {spec.states.map((s) => (
          <button
            key={s.value}
            type="button"
            disabled={!counts[s.value]}
            onClick={() => setPicked(new Set(Object.keys(states).filter((k) => String(states[k]) === s.value)))}
            className={cn(
              "inline-flex h-[4vh] cursor-pointer items-center gap-[0.8vh] rounded-[0.6vh] bg-[#FFFFFF0F] px-[1.2vh] text-[1.35vh] text-[#FFFFFFCC] transition-colors duration-150 hover:bg-[#FFFFFF1F] hover:text-white",
              !counts[s.value] && "cursor-default opacity-50 hover:bg-[#FFFFFF0F] hover:text-[#FFFFFFCC]",
            )}
          >
            <span className="size-[1.2vh] rounded-[0.3vh]" style={{ background: s.color.slice(0, 7) }} />
            {t(s.label)}
            <span className="tabular-nums text-[#FFFFFF80]">{counts[s.value] ?? 0}</span>
          </button>
        ))}
        <Button icon={FaCrosshairs} onClick={() => void pickAround()}>
          {t("ADMIN_MAP_AROUND")}
        </Button>
        <Button variant="ghost" icon={FaXmark} disabled={picked.size === 0} onClick={() => setPicked(new Set())}>
          {t("ADMIN_CLEAR")}
        </Button>
      </div>
      <canvas
        ref={canvas}
        className="h-[56vh] w-full cursor-crosshair touch-none rounded-[0.8vh] bg-[#0B0D10] text-accent shadow-[inset_0_0_0_0.1vh_rgba(255,255,255,0.06)]"
        onPointerDown={onDown}
        onPointerMove={onMove}
        onPointerUp={onUp}
        onPointerCancel={() => setDrag(null)}
        onContextMenu={(e) => e.preventDefault()}
      />
      <span className="text-[1.3vh] leading-[1.4] text-[#FFFFFF80]">{t("ADMIN_MAP_HELP")}</span>
      <div className="flex flex-wrap items-center justify-between gap-[1vh]">
        <span className="text-[1.45vh] tabular-nums text-white">
          {t("ADMIN_MAP_PICKED", picked.size)}
          {minutes > 0 && <span className="text-[#FFFFFF80]"> · {t("ADMIN_MAP_TIME", minutes)}</span>}
        </span>
        <div className="flex gap-[0.8vh]">
          {spec.buttons.map((b) => (
            <Button
              key={b.action}
              variant={b.tone ?? "primary"}
              icon={b.icon ? iconOf(b.icon) : undefined}
              disabled={picked.size === 0 || (busy !== null && busy !== b.action)}
              busy={busy === b.action}
              onClick={() => (b.confirm ? setAsking(b) : void run(b))}
            >
              {t(b.button)}
            </Button>
          ))}
        </div>
      </div>
      <ConfirmDialog
        open={asking !== null}
        message={asking?.confirm ? t(asking.confirm, picked.size) : ""}
        confirmLabel={asking ? t(asking.button) : ""}
        onCancel={() => setAsking(null)}
        onConfirm={() => {
          const button = asking;
          setAsking(null);
          if (button) void run(button);
        }}
      />
    </div>
  );
}

import { Fragment, useRef, useState, type PointerEvent } from "react";
import { type FieldCtx } from "../fieldCtx";
import NumberField from "../fields/NumberField";
import TextField from "../fields/TextField";
import { useT } from "../store";
import { type FieldSpec } from "../types";

export interface Rgb {
  r: number;
  g: number;
  b: number;
}
export interface Hsv {
  h: number;
  s: number;
  v: number;
}

const clamp255 = (n: number) => Math.max(0, Math.min(255, Math.round(n)));

function readRgb(value: unknown): Rgb {
  const o = value !== null && typeof value === "object" ? (value as Record<string, unknown>) : {};
  const n = (k: string) => clamp255(Number(o[k] ?? 0) || 0);
  return { r: n("r"), g: n("g"), b: n("b") };
}

export function toHsv({ r, g, b }: Rgb): Hsv {
  const R = r / 255, G = g / 255, B = b / 255;
  const max = Math.max(R, G, B), d = max - Math.min(R, G, B);
  let h = 0;
  if (d > 0) h = max === R ? ((G - B) / d) % 6 : max === G ? (B - R) / d + 2 : (R - G) / d + 4;
  return { h: (h * 60 + 360) % 360, s: max === 0 ? 0 : d / max, v: max };
}

export function toRgb({ h, s, v }: Hsv): Rgb {
  const f = (n: number) => {
    const k = (n + h / 60) % 6;
    return clamp255(255 * (v - v * s * Math.max(0, Math.min(k, 4 - k, 1))));
  };
  return { r: f(5), g: f(3), b: f(1) };
}

export const toHex = ({ r, g, b }: Rgb) => "#" + [r, g, b].map((n) => n.toString(16).padStart(2, "0")).join("").toUpperCase();

export function fromHex(text: string): Rgb | null {
  const m = /^#?([0-9a-f]{6})$/i.exec(text.trim());
  if (!m) return null;
  const n = parseInt(m[1], 16);
  return { r: (n >> 16) & 255, g: (n >> 8) & 255, b: n & 255 };
}

// channel letters and the opacity word: right aligned against their boxes
const label = "justify-self-end whitespace-nowrap pl-[0.4vh] text-[1.3vh] font-semibold text-[#FFFFFF80]";

const same = (a: Rgb, b: Rgb) => a.r === b.r && a.g === b.g && a.b === b.b;

/** 0..1 position of a pointer inside an element. */
export function ratio(e: PointerEvent<HTMLDivElement>) {
  const box = e.currentTarget.getBoundingClientRect();
  return {
    x: Math.max(0, Math.min(1, (e.clientX - box.left) / box.width)),
    y: Math.max(0, Math.min(1, (e.clientY - box.top) / box.height)),
  };
}

export const thumb = "pointer-events-none absolute h-[1.6vh] w-[1.6vh] rounded-full border-[0.25vh] border-white [box-shadow:0_0_0_0.1vh_#00000099] -translate-x-1/2 -translate-y-1/2";

/** Colour picker: drag on the square (saturation / brightness) and the hue bar, or type hex / r g b. Saves when the drag ends.
 *  alpha: an opacity in percent next to it, stored as a (0-255) beside r g b. */
export function ColorW({ spec, ctx }: { spec: Extract<FieldSpec, { widget: "color" }>; ctx: FieldCtx }) {
  const t = useT();
  const value = ctx.get(spec.path);
  const stored = readRgb(value);
  const alpha = clamp255(Number((value as { a?: unknown } | undefined)?.a ?? 255) || 0);
  const [hsv, setHsv] = useState<Hsv>(() => toHsv(stored));
  const [seen, setSeen] = useState(stored);
  const [hexKey, setHexKey] = useState(0);
  const dragging = useRef<"sv" | "hue" | null>(null);

  // a new value from the store moves the picker, keeping the hue of a grey / black colour
  if (!same(seen, stored)) {
    setSeen(stored);
    if (!dragging.current && !same(toRgb(hsv), stored)) {
      const next = toHsv(stored);
      setHsv(next.s === 0 || next.v === 0 ? { ...next, h: hsv.h } : next);
    }
  }

  const rgb = toRgb(hsv);
  const save = (next: Rgb) => {
    if (!same(next, stored)) ctx.set(spec.path, spec.alpha ? { ...next, a: alpha } : next);
  };
  const setRgb = (next: Rgb) => {
    const h = toHsv(next);
    setHsv(h.s === 0 || h.v === 0 ? { ...h, h: hsv.h } : h);
    save(next);
  };

  const move = (e: PointerEvent<HTMLDivElement>) => {
    const p = ratio(e);
    if (dragging.current === "sv") setHsv((o) => ({ ...o, s: p.x, v: 1 - p.y }));
    else if (dragging.current === "hue") setHsv((o) => ({ ...o, h: p.x * 360 }));
  };
  const down = (kind: "sv" | "hue") => (e: PointerEvent<HTMLDivElement>) => {
    dragging.current = kind;
    e.currentTarget.setPointerCapture(e.pointerId);
    move(e);
  };
  const up = (e: PointerEvent<HTMLDivElement>) => {
    if (!dragging.current) return;
    move(e);
    dragging.current = null;
    const p = ratio(e);
    const kind = e.currentTarget.dataset.kind;
    save(toRgb(kind === "sv" ? { ...hsv, s: p.x, v: 1 - p.y } : { ...hsv, h: p.x * 360 }));
  };

  const hue = toHex(toRgb({ h: hsv.h, s: 1, v: 1 }));
  const channels: (keyof Rgb)[] = ["r", "g", "b"];

  return (
    <div className="flex gap-[1.6vh] pb-[1vh]">
      <div className="flex w-[26vh] flex-col gap-[1vh]">
        <div
          data-kind="sv"
          className="relative h-[14vh] cursor-crosshair touch-none rounded-[0.6vh]"
          style={{ backgroundColor: hue, backgroundImage: "linear-gradient(to top, #000, transparent), linear-gradient(to right, #fff, transparent)" }}
          onPointerDown={down("sv")}
          onPointerMove={move}
          onPointerUp={up}
        >
          <span className={thumb} style={{ left: `${hsv.s * 100}%`, top: `${(1 - hsv.v) * 100}%`, backgroundColor: toHex(rgb) }} />
        </div>
        <div
          data-kind="hue"
          className="relative h-[1.4vh] cursor-pointer touch-none rounded-full"
          style={{ backgroundImage: "linear-gradient(to right, #f00, #ff0, #0f0, #0ff, #00f, #f0f, #f00)" }}
          onPointerDown={down("hue")}
          onPointerMove={move}
          onPointerUp={up}
        >
          <span className={thumb} style={{ left: `${(hsv.h / 360) * 100}%`, top: "50%", backgroundColor: hue }} />
        </div>
      </div>
      {/* labels in an auto column: a longer word (opacity) widens it, every box stays in one line */}
      <div className="grid grid-cols-[auto_13.2vh] content-start items-center gap-[0.8vh]">
        <span className="h-[4vh] w-[4vh] justify-self-end rounded-[0.6vh] border border-[#FFFFFF14]" style={{ backgroundColor: toHex(rgb) }} />
        <TextField
          key={hexKey}
          className="w-[13.2vh]"
          mono
          maxLength={7}
          value={toHex(rgb)}
          onCommit={(text) => {
            const next = fromHex(text);
            if (next) setRgb(next);
            else setHexKey((k) => k + 1);
          }}
        />
        {channels.map((c) => (
          <Fragment key={c}>
            <span className={label}>{c.toUpperCase()}</span>
            <NumberField className="w-[13.2vh]" value={rgb[c]} min={0} max={255} step={1} decimals={0} onCommit={(v) => setRgb({ ...rgb, [c]: v })} />
          </Fragment>
        ))}
        {spec.alpha && (
          <>
            <span className={label}>{t("ADMIN_COLOR_ALPHA")}</span>
            <NumberField
              className="w-[13.2vh]"
              value={Math.round(alpha / 2.55)}
              min={0}
              max={100}
              step={5}
              decimals={0}
              unit="%"
              onCommit={(p) => ctx.set(spec.path, { ...stored, a: clamp255(p * 2.55) })}
            />
          </>
        )}
      </div>
    </div>
  );
}

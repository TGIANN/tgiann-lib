import { memo, useEffect, useRef, useState, type PointerEvent } from "react";
import { createPortal } from "react-dom";
import { useThrottledCallback } from "@tanstack/react-pacer/throttler";
import { type FieldCtx } from "../fieldCtx";
import TextField from "../fields/TextField";
import { useT } from "../store";
import { type FieldSpec } from "../types";
import { fromHex, ratio, thumb, toHex, toHsv, toRgb, type Hsv } from "./ColorW";

/** The picker's start: the typed colour when it is hex, else white. */
const seed = (css: string): Hsv => {
  const rgb = fromHex(css);
  return rgb ? toHsv(rgb) : { h: 0, s: 0, v: 1 };
};

/** Square + hue bar in a popover under the swatch; a drag writes at most every 400 ms and once more when it closes. */
function Popover({ anchor, value, onChange, onClose }: { anchor: DOMRect; value: string; onChange: (css: string) => void; onClose: () => void }) {
  const [hsv, setHsv] = useState<Hsv>(() => seed(value));
  const box = useRef<HTMLDivElement>(null);
  const dragging = useRef<"sv" | "hue" | null>(null);
  const last = useRef(value);
  const send = useThrottledCallback((css: string) => onChange(css), { wait: 400 });
  const apply = (next: Hsv) => {
    setHsv(next);
    last.current = toHex(toRgb(next));
    send(last.current);
  };

  useEffect(() => {
    const finish = () => {
      if (last.current !== value) onChange(last.current);
      onClose();
    };
    const down = (e: MouseEvent) => {
      if (!box.current?.contains(e.target as Node)) finish();
    };
    const key = (e: KeyboardEvent) => {
      if (e.key !== "Escape") return;
      e.preventDefault();
      e.stopPropagation();
      finish();
    };
    document.addEventListener("mousedown", down, true);
    window.addEventListener("keydown", key, true);
    return () => {
      document.removeEventListener("mousedown", down, true);
      window.removeEventListener("keydown", key, true);
    };
  }, [value, onChange, onClose]);

  const move = (e: PointerEvent<HTMLDivElement>) => {
    const p = ratio(e);
    if (dragging.current === "sv") apply({ ...hsv, s: p.x, v: 1 - p.y });
    else if (dragging.current === "hue") apply({ ...hsv, h: p.x * 360 });
  };
  const down = (kind: "sv" | "hue") => (e: PointerEvent<HTMLDivElement>) => {
    dragging.current = kind;
    e.currentTarget.setPointerCapture(e.pointerId);
    move(e);
  };
  const up = () => {
    dragging.current = null;
  };
  const hue = toHex(toRgb({ h: hsv.h, s: 1, v: 1 }));

  return createPortal(
    <div
      ref={box}
      className="tgi-admin pointer-events-auto fixed z-[80] flex w-[26vh] flex-col gap-[1vh] rounded-[0.8vh] bg-[#1c1c1c] p-[1vh] shadow-[0_0_0_0.1vh_rgba(255,255,255,0.12),0_1.6vh_4vh_rgba(0,0,0,0.6)]"
      style={{ left: anchor.left, top: anchor.bottom + 4 }}
    >
      <div
        className="relative h-[14vh] cursor-crosshair touch-none rounded-[0.6vh]"
        style={{ backgroundColor: hue, backgroundImage: "linear-gradient(to top, #000, transparent), linear-gradient(to right, #fff, transparent)" }}
        onPointerDown={down("sv")}
        onPointerMove={move}
        onPointerUp={up}
      >
        <span className={thumb} style={{ left: `${hsv.s * 100}%`, top: `${(1 - hsv.v) * 100}%`, backgroundColor: toHex(toRgb(hsv)) }} />
      </div>
      <div
        className="relative h-[1.4vh] cursor-pointer touch-none rounded-full"
        style={{ backgroundImage: "linear-gradient(to right, #f00, #ff0, #0f0, #0ff, #00f, #f0f, #f00)" }}
        onPointerDown={down("hue")}
        onPointerMove={move}
        onPointerUp={up}
      >
        <span className={thumb} style={{ left: `${(hsv.h / 360) * 100}%`, top: "50%", backgroundColor: hue }} />
      </div>
    </div>,
    document.body,
  );
}

/** A CSS colour: any CSS colour typed in the box, or picked on the square from the swatch. */
export const CssColorInput = memo(function CssColorInput({ value, onChange, className }: { value: string; onChange: (css: string) => void; className?: string }) {
  const t = useT();
  const swatch = useRef<HTMLButtonElement>(null);
  const [rect, setRect] = useState<DOMRect | null>(null);
  return (
    <span className={className ?? "flex items-center gap-[0.8vh]"}>
      <button
        ref={swatch}
        type="button"
        aria-label={t("ADMIN_COLOR_PICK")}
        data-tip={t("ADMIN_COLOR_PICK")}
        onClick={() => setRect(rect ? null : (swatch.current?.getBoundingClientRect() ?? null))}
        className="size-[4vh] shrink-0 cursor-pointer rounded-[0.6vh] shadow-[inset_0_0_0_0.1vh_rgba(255,255,255,0.16)]"
        style={{ background: value || "transparent" }}
      />
      <TextField className="w-[18vh]" mono value={value} placeholder={t("ADMIN_CSS_COLOR_PLACEHOLDER")} onCommit={(v) => onChange(v.trim())} />
      {rect && <Popover anchor={rect} value={value} onChange={onChange} onClose={() => setRect(null)} />}
    </span>
  );
});

/** color with css: the value is a CSS colour string; empty removes it. */
export function CssColorW({ spec, ctx }: { spec: Extract<FieldSpec, { widget: "color" }>; ctx: FieldCtx }) {
  const v = ctx.get(spec.path);
  return <CssColorInput value={typeof v === "string" ? v : ""} onChange={(css) => ctx.set(spec.path, css === "" ? undefined : css)} />;
}

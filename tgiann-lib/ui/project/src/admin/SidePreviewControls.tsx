import { useEffect, useRef, useState } from "react";
import type { IconType } from "react-icons";
import { adminApi } from "./api";
import { FaArrowDown, FaArrowUp, FaArrowsRotate, FaMagnifyingGlassMinus, FaMagnifyingGlassPlus, FaPerson, FaRotateLeft, FaRotateRight } from "./icons";
import { useT } from "./store";
import type { PreviewView } from "./types";
import { cn } from "./utils";

const SPAN_MIN = 0.2;
const SPAN_MAX = 1.4;
const DEFAULT: PreviewView = { yaw: 0, span: 1.3, height: 0.5, auto: false, turn: 0, reset: false };
/** degrees per screen height of horizontal drag */
const DRAG_TURN = 220;
const BUTTON_ZOOM = 1.35;

const clamp = (v: number, min: number, max: number) => Math.min(Math.max(v, min), max);

/** The view lives as long as the page: another preview tab, or the panel opened again, starts where the admin left it. */
let saved: PreviewView = DEFAULT;

function IconButton({ icon: Icon, label, active, ...rest }: { icon: IconType; label: string; active?: boolean } & React.ButtonHTMLAttributes<HTMLButtonElement>) {
  return (
    <button
      type="button"
      aria-label={label}
      data-tip={label}
      className={cn(
        "flex size-[4vh] cursor-pointer items-center justify-center rounded-full transition-[background-color,color] duration-150 ease-out",
        active ? "bg-accent-soft text-accent" : "text-[#FFFFFFB3] hover:bg-[#FFFFFF14] hover:text-white",
      )}
      {...rest}
    >
      <Icon className="h-[1.7vh] w-[1.7vh]" aria-hidden="true" />
    </button>
  );
}

const Divider = () => <span className="mx-[0.3vh] h-[2.4vh] w-px bg-[#FFFFFF1F]" aria-hidden="true" />;

/** The free area right of a sidePreview tab: drag turns the ped (sideways) and moves it (up / down), the wheel zooms,
 *  the bar under it does the same with buttons. Every change sends the whole view, at most once a frame. */
export default function SidePreviewControls({ width }: { width: string }) {
  const t = useT();
  const view = useRef<PreviewView>(saved);
  const [auto, setAuto] = useState(saved.auto);
  const [dragging, setDragging] = useState(false);
  const frame = useRef(0);
  const reset = useRef(false);
  const last = useRef<{ x: number; y: number } | null>(null);
  // one call in flight: a change made while it runs goes out when it answers (a game hitch does not pile calls up)
  const busy = useRef(false);
  const dirty = useRef(false);
  const gone = useRef(false);

  const flush = () => {
    frame.current = 0;
    if (gone.current) return;
    if (busy.current) {
      dirty.current = true;
      return;
    }
    busy.current = true;
    const sent = adminApi.previewView({ ...view.current, reset: reset.current });
    reset.current = false;
    void sent.finally(() => {
      busy.current = false;
      if (!dirty.current) return;
      dirty.current = false;
      flush();
    });
  };
  const update = (patch: Partial<PreviewView>) => {
    const v = { ...view.current, ...patch };
    v.span = clamp(v.span, SPAN_MIN, SPAN_MAX);
    v.height = clamp(v.height, 0, 1);
    view.current = v;
    saved = { ...v, turn: 0 };
    if (!frame.current) frame.current = requestAnimationFrame(flush);
  };

  // the script gets the view the page has (a new ped, or a script restarted while the page kept its view)
  useEffect(() => {
    gone.current = false;
    update({});
    // a release the page never saw (the game lost focus while a turn button was held) must not leave the ped turning
    const onBlur = () => {
      if (view.current.turn !== 0) update({ turn: 0 });
    };
    window.addEventListener("blur", onBlur);
    return () => {
      window.removeEventListener("blur", onBlur);
      gone.current = true;
      cancelAnimationFrame(frame.current);
      frame.current = 0;
      if (view.current.turn !== 0) void adminApi.previewView({ ...view.current, turn: 0, reset: false });
    };
  }, []);

  const onPointerDown = (e: React.PointerEvent<HTMLDivElement>) => {
    if (e.button !== 0) return;
    e.currentTarget.setPointerCapture(e.pointerId);
    last.current = { x: e.clientX, y: e.clientY };
    setDragging(true);
  };
  const onPointerMove = (e: React.PointerEvent<HTMLDivElement>) => {
    if (!last.current || !e.currentTarget.hasPointerCapture(e.pointerId)) return;
    if ((e.buttons & 1) === 0) return endDrag();
    const h = window.innerHeight;
    const dx = (e.clientX - last.current.x) / h;
    const dy = (e.clientY - last.current.y) / h;
    last.current = { x: e.clientX, y: e.clientY };
    // the ped follows the cursor: a drag of a tenth of the screen moves it a tenth of what is on screen
    update({ yaw: view.current.yaw + dx * DRAG_TURN, height: view.current.height + dy * view.current.span });
  };
  const endDrag = () => {
    last.current = null;
    setDragging(false);
  };
  const onWheel = (e: React.WheelEvent<HTMLDivElement>) => {
    update({ span: view.current.span * Math.exp(e.deltaY * 0.0015) });
  };

  // held: the script turns the ped every frame; a keyboard press turns it a step
  const turnButton = (dir: -1 | 1) => ({
    onPointerDown: (e: React.PointerEvent<HTMLButtonElement>) => {
      if (e.button !== 0) return;
      e.currentTarget.setPointerCapture(e.pointerId);
      update({ turn: dir });
    },
    onLostPointerCapture: () => update({ turn: 0 }),
    onClick: (e: React.MouseEvent<HTMLButtonElement>) => {
      if (e.detail === 0) update({ yaw: view.current.yaw + dir * 45 });
    },
  });

  const toggleAuto = () => {
    setAuto(!view.current.auto);
    update({ auto: !view.current.auto });
  };
  const resetView = () => {
    reset.current = true;
    setAuto(false);
    update(DEFAULT);
  };

  return (
    <div
      className={cn("pointer-events-auto absolute inset-y-0 right-0 touch-none select-none", dragging ? "cursor-grabbing" : "cursor-grab")}
      style={{ width }}
      onPointerDown={onPointerDown}
      onPointerMove={onPointerMove}
      onPointerUp={endDrag}
      onLostPointerCapture={endDrag}
      onWheel={onWheel}
    >
      <div
        className="absolute bottom-[3vh] left-1/2 flex cursor-default flex-col items-center gap-[1vh]"
        style={{ transform: "translateX(-50%)" }}
        onPointerDown={(e) => e.stopPropagation()}
        onWheel={(e) => e.stopPropagation()}
      >
        <span className="whitespace-nowrap rounded-full bg-[rgba(14,14,14,0.7)] px-[1.2vh] py-[0.4vh] text-[1.2vh] text-[#FFFFFFA6]">{t("ADMIN_PREVIEW_HINT")}</span>
        <div className="flex items-center gap-[0.2vh] rounded-full bg-[rgba(14,14,14,0.94)] p-[0.6vh] shadow-[0_0_0_0.1vh_rgba(255,255,255,0.08),0_1.2vh_3.2vh_rgba(0,0,0,0.5)]">
          <IconButton icon={FaRotateLeft} label={t("ADMIN_PREVIEW_TURN_LEFT")} {...turnButton(-1)} />
          <IconButton icon={FaArrowsRotate} label={t("ADMIN_PREVIEW_AUTO")} active={auto} aria-pressed={auto} onClick={toggleAuto} />
          <IconButton icon={FaRotateRight} label={t("ADMIN_PREVIEW_TURN_RIGHT")} {...turnButton(1)} />
          <Divider />
          <IconButton icon={FaMagnifyingGlassMinus} label={t("ADMIN_PREVIEW_ZOOM_OUT")} onClick={() => update({ span: view.current.span * BUTTON_ZOOM })} />
          <IconButton icon={FaMagnifyingGlassPlus} label={t("ADMIN_PREVIEW_ZOOM_IN")} onClick={() => update({ span: view.current.span / BUTTON_ZOOM })} />
          <Divider />
          <IconButton icon={FaArrowUp} label={t("ADMIN_PREVIEW_UP")} onClick={() => update({ height: view.current.height + 0.25 * view.current.span })} />
          <IconButton icon={FaArrowDown} label={t("ADMIN_PREVIEW_DOWN")} onClick={() => update({ height: view.current.height - 0.25 * view.current.span })} />
          <Divider />
          <IconButton icon={FaPerson} label={t("ADMIN_PREVIEW_RESET")} onClick={resetView} />
        </div>
      </div>
    </div>
  );
}

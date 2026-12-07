import { useRef, useState, useSyncExternalStore, type PointerEvent as ReactPointerEvent } from "react";
import { createPortal } from "react-dom";
import { FaEye, FaEyeSlash, FaXmark, iconOf } from "./icons";
import { useAdminSelector, useT } from "./store";
import type { CardSpec } from "./types";
import { cn } from "./utils";
import { Field } from "./Field";
import { EmbedW } from "./widgets/EmbedW";
import { visible, type FieldCtx } from "./fieldCtx";
import Button from "./fields/Button";
import IconButton from "./fields/IconButton";

/** Where a float card's window sits and how big it is (px), and whether it is open; kept per card title. */
interface FloatState {
  open: boolean;
  x: number;
  y: number;
  w: number;
  h: number;
}

const states = new Map<string, FloatState>();
const listeners = new Set<() => void>();

const vh = () => window.innerHeight / 100;

// storage can be missing (private / blocked): the window then opens at its default place
function load(title: string): FloatState {
  const known = states.get(title);
  if (known) return known;
  const w = 72 * vh();
  const h = 46 * vh();
  let state: FloatState = { open: true, x: 2 * vh(), y: 2 * vh(), w, h };
  try {
    const saved = JSON.parse(localStorage.getItem(`tgiAdminFloat2:${title}`) ?? "null") as Partial<FloatState> | null;
    if (saved && typeof saved === "object") state = { ...state, ...saved };
  } catch {
    // nothing kept
  }
  states.set(title, clamp(state));
  return states.get(title)!;
}

/** The window stays on screen (a smaller resolution, a window dragged half out). */
function clamp(s: FloatState): FloatState {
  const minW = 30 * vh();
  const minH = 20 * vh();
  const w = Math.min(Math.max(s.w, minW), window.innerWidth);
  const h = Math.min(Math.max(s.h, minH), window.innerHeight);
  const x = Math.min(Math.max(s.x, 0), window.innerWidth - w);
  const y = Math.min(Math.max(s.y, 0), window.innerHeight - h);
  return { open: s.open, x, y, w, h };
}

function save(title: string, next: FloatState, keep = true) {
  states.set(title, clamp(next));
  if (keep) {
    try {
      localStorage.setItem(`tgiAdminFloat2:${title}`, JSON.stringify(states.get(title)));
    } catch {
      // nothing to keep
    }
  }
  for (const fn of listeners) fn();
}

function subscribe(fn: () => void) {
  listeners.add(fn);
  return () => void listeners.delete(fn);
}

function useFloat(title: string) {
  return useSyncExternalStore(subscribe, () => load(title));
}

/** The header button that opens / closes a float card's window. */
export function FloatToggle({ spec }: { spec: CardSpec }) {
  const t = useT();
  const state = useFloat(spec.title);
  return (
    <Button variant="ghost" icon={state.open ? FaEyeSlash : FaEye} onClick={() => save(spec.title, { ...state, open: !state.open })}>
      {t(spec.title)}
    </Button>
  );
}

/** A float card: its fields (a live preview) in a window over the panel that the admin drags by its header, resizes from
 *  its corner and closes; place, size and open are kept for the next records and panels. Hidden while a world tool runs. */
export function FloatCard({ spec, ctx }: { spec: CardSpec; ctx: FieldCtx }) {
  const t = useT();
  const minimized = useAdminSelector((s) => s.admin.minimized);
  const state = useFloat(spec.title);
  // while dragging the page inside must not take the pointer (an iframe would swallow the moves)
  const [moving, setMoving] = useState(false);
  const start = useRef<{ px: number; py: number; s: FloatState } | null>(null);

  const grab = (mode: "move" | "size") => (e: ReactPointerEvent<HTMLElement>) => {
    if (e.button !== 0 || (mode === "move" && (e.target as HTMLElement).closest("button"))) return;
    e.preventDefault();
    e.currentTarget.setPointerCapture(e.pointerId);
    start.current = { px: e.clientX, py: e.clientY, s: state };
    setMoving(true);
    const el = e.currentTarget;
    const onMove = (m: PointerEvent) => {
      const from = start.current;
      if (!from) return;
      const dx = m.clientX - from.px;
      const dy = m.clientY - from.py;
      save(spec.title, mode === "move" ? { ...from.s, x: from.s.x + dx, y: from.s.y + dy } : { ...from.s, w: from.s.w + dx, h: from.s.h + dy }, false);
    };
    const onUp = () => {
      el.removeEventListener("pointermove", onMove);
      el.removeEventListener("pointerup", onUp);
      el.removeEventListener("pointercancel", onUp);
      start.current = null;
      setMoving(false);
      save(spec.title, states.get(spec.title)!);
    };
    el.addEventListener("pointermove", onMove);
    el.addEventListener("pointerup", onUp);
    el.addEventListener("pointercancel", onUp);
  };

  if (!state.open || !visible(spec, ctx)) return null;
  const Icon = iconOf(spec.icon);
  const fields = spec.fields.filter((f) => visible(f, ctx));
  return createPortal(
    <div
      role="dialog"
      aria-label={t(spec.title)}
      className={cn(
        "tgi-admin pointer-events-auto fixed z-[60] flex flex-col overflow-hidden rounded-[1.2vh] bg-[#141414] shadow-[0_0_0_0.1vh_rgba(255,255,255,0.12),0_2.4vh_6.4vh_rgba(0,0,0,0.6)]",
        minimized && "invisible",
      )}
      style={{ left: state.x, top: state.y, width: state.w, height: state.h }}
    >
      <div
        onPointerDown={grab("move")}
        className={cn("flex h-[4.4vh] shrink-0 touch-none select-none items-center gap-[1vh] border-b border-[#FFFFFF14] pl-[1.4vh] pr-[0.6vh]", moving ? "cursor-grabbing" : "cursor-grab")}
      >
        <Icon className="h-[1.4vh] w-[1.4vh] shrink-0 text-[#FFFFFF99]" aria-hidden="true" />
        <span className="min-w-0 flex-1 truncate text-[1.4vh] font-semibold text-white">{t(spec.title)}</span>
        <IconButton icon={FaXmark} label={t("ADMIN_CLOSE")} onClick={() => save(spec.title, { ...state, open: false })} className="size-[3.2vh] bg-transparent" />
      </div>
      <div className={cn("flex min-h-0 flex-1 flex-col gap-[1vh] p-[1vh]", moving && "pointer-events-none")}>
        {fields.map((f) => (f.widget === "embed" ? <EmbedW key={f.path + f.widget} spec={f} ctx={ctx} fit /> : <Field key={f.path + f.widget} spec={f} ctx={ctx} />))}
      </div>
      <div
        onPointerDown={grab("size")}
        aria-hidden="true"
        className="group absolute bottom-0 right-0 flex size-[3vh] cursor-nwse-resize touch-none items-end justify-end p-[0.5vh]"
      >
        {/* a short arc along the window's rounded corner */}
        <svg viewBox="0 0 12 12" className="h-[1.4vh] w-[1.4vh] text-[#FFFFFF4D] transition-[color] duration-150 ease-out group-hover:text-[#FFFFFFCC]">
          <path d="M11 2v3a6 6 0 0 1-6 6H2" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" />
        </svg>
      </div>
    </div>,
    document.body,
  );
}

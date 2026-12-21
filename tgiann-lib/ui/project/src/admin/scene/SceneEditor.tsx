import "../admin.css";
import { memo, useCallback, useEffect, useLayoutEffect, useMemo, useRef, useState, type ReactNode } from "react";
import { fetchNui } from "fivem-nui-react";
import { motion } from "framer-motion";
import { iconOf, FaMagnifyingGlass, FaXmark } from "../icons";
import Switch from "../fields/Switch";
import VirtualList from "../fields/VirtualList";
import { cn } from "../utils";
import { fmt, type SceneField, type SceneHintRow, type SceneLang, type SceneRequest, type SceneState, type SceneToast, type SceneTool } from "./types";
import { unitText } from "../../functions/money";

// Lua owns every key (shortcuts, Enter, Esc, WASD): nothing here listens to the keyboard except a text box in focus,
// which takes the keys from the game while it has them. Buttons never keep the focus, or Enter would click them too.

function post(name: string, value?: unknown) {
  void fetchNui("sceneEditor:post", { name, value }, { mockData: { ok: true } });
}

const enter = { type: "spring" as const, bounce: 0, duration: 0.3 };
const surface = "rounded-[1.2vh] bg-[#141414F2] shadow-[0_0_0_0.1vh_rgba(255,255,255,0.1),0_1.6vh_4vh_rgba(0,0,0,0.5)]";
const noFocus = { tabIndex: -1, onMouseDown: (e: { preventDefault: () => void }) => e.preventDefault() };

/** Tells Lua when the cursor is over the screen (a click there must not reach the world). Checked on every move and
 *  after every render, since a panel can appear or go under a cursor that stands still. */
function useOverTracker() {
  const over = useRef(false);
  const last = useRef<{ x: number; y: number } | null>(null);
  const check = useCallback(() => {
    const p = last.current;
    if (!p) return;
    const now = document.elementFromPoint(p.x, p.y)?.closest("[data-scene-ui]") != null;
    if (now === over.current) return;
    over.current = now;
    post("over", now);
  }, []);
  useEffect(() => {
    const onMove = (e: PointerEvent) => {
      last.current = { x: e.clientX, y: e.clientY };
      check();
    };
    document.addEventListener("pointermove", onMove, { passive: true });
    return () => {
      document.removeEventListener("pointermove", onMove);
      if (over.current) post("over", false);
    };
  }, [check]);
  useLayoutEffect(check);
}

function Kbd({ children }: { children: ReactNode }) {
  return <kbd className="inline-flex h-[2vh] min-w-[2vh] items-center justify-center rounded-[0.4vh] bg-[#FFFFFF1F] px-[0.5vh] font-sans text-[1.1vh] font-semibold text-[#FFFFFFD9]">{children}</kbd>;
}

/** A text box: while it has the focus the game gets no keys; Esc gives them back, Enter submits. */
function TextBox({ value, onChange, onSubmit, placeholder, autoFocus, icon }: { value: string; onChange: (v: string) => void; onSubmit?: () => void; placeholder?: string; autoFocus?: boolean; icon?: boolean }) {
  const ref = useRef<HTMLInputElement>(null);
  // removed while typing: no blur comes, the game would keep no keys. A layout cleanup runs before the node leaves
  // the DOM, while it still has the focus (a passive one runs after, when the focus is already on body).
  useLayoutEffect(() => {
    const el = ref.current;
    return () => {
      if (el && document.activeElement === el) post("typing", false);
    };
  }, []);
  return (
    <label className="flex h-[3.8vh] items-center gap-[0.8vh] rounded-[0.7vh] bg-[#FFFFFF0F] px-[1vh] ring-accent focus-within:ring-[0.15vh]">
      {icon && <FaMagnifyingGlass className="h-[1.3vh] w-[1.3vh] text-[#FFFFFF66]" aria-hidden="true" />}
      <input
        ref={ref}
        autoFocus={autoFocus}
        value={value}
        placeholder={placeholder}
        onChange={(e) => onChange(e.target.value)}
        onFocus={() => post("typing", true)}
        onBlur={() => post("typing", false)}
        onKeyDown={(e) => {
          if (e.key === "Escape") ref.current?.blur();
          else if (e.key === "Enter" && onSubmit) onSubmit();
        }}
        className="min-w-0 flex-1 text-[1.35vh] placeholder:text-[#FFFFFF59]"
      />
    </label>
  );
}

// Toolbar ------------------------------------------------------------------------------------------------------------

const ToolButton = memo(function ToolButton({ tool, iconOnly, onClick }: { tool: SceneTool; iconOnly?: boolean; onClick?: () => void }) {
  const Icon = iconOf(tool.icon);
  return (
    <button
      type="button"
      {...noFocus}
      disabled={tool.disabled}
      aria-label={tool.label}
      aria-pressed={tool.active || undefined}
      onClick={onClick ?? (() => post("tool", tool.id))}
      className={cn(
        "group relative flex h-[4.2vh] shrink-0 items-center gap-[0.7vh] rounded-[0.8vh] text-[1.3vh] font-medium transition-[background-color,color] duration-150 ease-out",
        iconOnly ? "w-[4.2vh] justify-center" : "px-[1.2vh]",
        tool.active ? "bg-accent-soft text-accent" : "text-[#FFFFFFCC] hover:bg-[#FFFFFF14] hover:text-white",
        tool.disabled && "cursor-not-allowed opacity-35 hover:bg-transparent",
      )}
    >
      <Icon className="h-[1.6vh] w-[1.6vh]" aria-hidden="true" />
      {!iconOnly && <span className="whitespace-nowrap">{tool.label}</span>}
      {(iconOnly || tool.key) && (
        <span className="pointer-events-none absolute left-1/2 top-[calc(100%+0.8vh)] flex -translate-x-1/2 items-center gap-[0.6vh] whitespace-nowrap rounded-[0.6vh] bg-[#262626] px-[0.8vh] py-[0.5vh] text-[1.2vh] text-white opacity-0 transition-opacity delay-200 duration-150 group-hover:opacity-100">
          {iconOnly && tool.label}
          {tool.key && <Kbd>{tool.key}</Kbd>}
        </span>
      )}
    </button>
  );
});

function Divider() {
  return <span className="mx-[0.4vh] h-[2.8vh] w-[0.1vh] shrink-0 bg-[#FFFFFF1F]" />;
}

function Toolbar({ state, lang }: { state: SceneState; lang: SceneLang }) {
  const [select, ...tools] = state.tools;
  const history: SceneTool[] = [
    { id: "undo", icon: "rotate-left", label: lang.ADMIN_TOOL_SCENE_UNDO ?? "", key: "Ctrl+Z", disabled: !state.canUndo },
    { id: "redo", icon: "rotate-right", label: lang.ADMIN_TOOL_SCENE_REDO ?? "", key: "Ctrl+Y", disabled: !state.canRedo },
    { id: "paste", icon: "paste", label: lang.ADMIN_TOOL_SCENE_PASTE ?? "", key: "Ctrl+V", disabled: !state.canPaste },
  ];
  return (
    <motion.nav data-scene-ui initial={{ opacity: 0, y: -12 }} animate={{ opacity: 1, y: 0 }} transition={enter} className={cn("pointer-events-auto fixed left-1/2 top-[2vh] flex -translate-x-1/2 items-center gap-[0.3vh] p-[0.6vh]", surface)}>
      {select && <ToolButton tool={select} />}
      <Divider />
      {tools.map((t) => (
        <ToolButton key={t.id} tool={t} />
      ))}
      <Divider />
      {history.map((t) => (
        <ToolButton key={t.id} tool={t} iconOnly />
      ))}
      <Divider />
      <button
        type="button"
        {...noFocus}
        onClick={() => post("tool", "save")}
        className="group relative flex h-[4.2vh] items-center gap-[0.7vh] whitespace-nowrap rounded-[0.8vh] bg-accent px-[1.4vh] text-[1.3vh] font-bold text-accent-text transition-[background-color] duration-150 ease-out hover:bg-accent-hover"
      >
        {fmt(lang.ADMIN_TOOL_SCENE_SAVE, state.count, state.max)}
        <span className="pointer-events-none absolute left-1/2 top-[calc(100%+0.8vh)] -translate-x-1/2 rounded-[0.6vh] bg-[#262626] px-[0.8vh] py-[0.5vh] opacity-0 transition-opacity delay-200 duration-150 group-hover:opacity-100">
          <Kbd>Enter</Kbd>
        </span>
      </button>
      <button
        type="button"
        {...noFocus}
        onClick={() => post("tool", "cancel")}
        className={cn(
          "group relative flex h-[4.2vh] items-center whitespace-nowrap rounded-[0.8vh] px-[1.2vh] text-[1.3vh] font-medium transition-[background-color,color] duration-150 ease-out",
          state.discarding ? "bg-[#DC2626] text-white hover:bg-[#B91C1C]" : "text-[#FFFFFFCC] hover:bg-[#FFFFFF14] hover:text-white",
        )}
      >
        {state.discarding ? lang.ADMIN_TOOL_SCENE_DISCARD_BUTTON : lang.ADMIN_TOOL_CANCEL}
        <span className="pointer-events-none absolute right-0 top-[calc(100%+0.8vh)] flex items-center gap-[0.6vh] whitespace-nowrap rounded-[0.6vh] bg-[#262626] px-[0.8vh] py-[0.5vh] text-[1.2vh] text-white opacity-0 transition-opacity delay-200 duration-150 group-hover:opacity-100">
          {state.discarding && lang.ADMIN_TOOL_SCENE_DISCARD}
          <Kbd>Esc</Kbd>
        </span>
      </button>
    </motion.nav>
  );
}

// Selection panel ----------------------------------------------------------------------------------------------------

function SliderField({ field, disabled }: { field: Extract<SceneField, { type: "slider" }>; disabled: boolean }) {
  const [value, setValue] = useState(field.value);
  // the script's value wins when it changes (undo, another pick)
  useEffect(() => setValue(field.value), [field.value]);
  const commit = () => {
    if (value !== field.value) post("property", { id: field.id, value });
  };
  return (
    <div className="flex flex-col gap-[0.8vh]">
      <div className="flex items-center justify-between text-[1.3vh]">
        <span className="text-[#FFFFFFB2]">{field.label}</span>
        <span className="font-semibold tabular-nums">
          {value}
          {field.unit ? ` ${unitText(field.unit)}` : ""}
        </span>
      </div>
      <input
        type="range"
        tabIndex={-1}
        disabled={disabled}
        min={field.min}
        max={field.max}
        step={field.step}
        value={value}
        onChange={(e) => setValue(Number(e.target.value))}
        onPointerUp={commit}
        className="h-[1.6vh] w-full cursor-pointer accent-accent"
      />
    </div>
  );
}

function Field({ field, disabled }: { field: SceneField; disabled: boolean }) {
  if (field.type === "info") return <p className="text-[1.25vh] leading-[1.45] text-[#FFFFFF80]">{field.label}</p>;
  if (field.type === "slider") return <SliderField field={field} disabled={disabled} />;
  if (field.type === "toggle") {
    return (
      <div className="flex items-center justify-between gap-[1vh] text-[1.3vh]">
        <span className="text-[#FFFFFFB2]">{field.label}</span>
        <Switch size="sm" checked={field.value} disabled={disabled} label={field.label} onChange={(v) => post("property", { id: field.id, value: v })} />
      </div>
    );
  }
  return (
    <div className="flex flex-col gap-[0.8vh]">
      <span className="text-[1.3vh] text-[#FFFFFFB2]">{field.label}</span>
      <div className="flex flex-wrap gap-[0.5vh]">
        {field.options.map((o) => {
          const on = o.value === field.value;
          return (
            <button
              key={String(o.value)}
              type="button"
              {...noFocus}
              disabled={disabled}
              aria-pressed={on}
              onClick={() => post("property", { id: field.id, value: o.value })}
              className={cn(
                "rounded-full px-[1vh] py-[0.5vh] text-[1.25vh] transition-[background-color,color] duration-150 ease-out",
                on ? "bg-accent font-semibold text-accent-text" : "bg-[#FFFFFF0F] text-[#FFFFFFCC] hover:bg-[#FFFFFF1F] hover:text-white",
              )}
            >
              {o.label}
            </button>
          );
        })}
      </div>
    </div>
  );
}

function SelectionPanel({ selection, busy }: { selection: NonNullable<SceneState["selection"]>; busy: boolean }) {
  return (
    <motion.aside data-scene-ui initial={{ opacity: 0, x: 16 }} animate={{ opacity: 1, x: 0 }} transition={enter} className={cn("pointer-events-auto fixed right-[2vh] top-[10vh] flex max-h-[70vh] w-[30vh] flex-col overflow-y-auto", surface)}>
      <div className="border-b border-[#FFFFFF14] px-[1.6vh] py-[1.3vh] text-[1.5vh] font-semibold">{selection.title}</div>
      {selection.fields.length > 0 && (
        <div className={cn("flex flex-col gap-[1.6vh] border-b border-[#FFFFFF14] px-[1.6vh] py-[1.4vh]", busy && "opacity-50")}>
          {selection.fields.map((f) => (
            <Field key={f.id} field={f} disabled={busy} />
          ))}
        </div>
      )}
      <div className="flex flex-col p-[0.6vh]">
        {selection.actions.map((a) => {
          const Icon = iconOf(a.icon);
          return (
            <button
              key={a.id}
              type="button"
              {...noFocus}
              disabled={busy}
              onClick={() => post("tool", a.id)}
              className={cn(
                "flex h-[3.8vh] items-center gap-[1vh] rounded-[0.7vh] px-[1vh] text-[1.3vh] transition-[background-color,color] duration-150 ease-out disabled:opacity-40",
                a.tone === "danger" ? "text-[#F87171] hover:bg-[#EF444426]" : "text-[#FFFFFFCC] hover:bg-[#FFFFFF14] hover:text-white",
              )}
            >
              <Icon className="h-[1.4vh] w-[1.4vh]" aria-hidden="true" />
              <span className="flex-1 text-left">{a.label}</span>
              {a.key && <Kbd>{a.key}</Kbd>}
            </button>
          );
        })}
      </div>
    </motion.aside>
  );
}

// Lists (menu, text, catalog) ----------------------------------------------------------------------------------------

type Row = { type: "head"; label: string } | { type: "item"; label: string; sub?: string; answer: unknown };

function RowList({ rows, empty, onPick }: { rows: Row[]; empty: string; onPick: (answer: unknown) => void }) {
  return (
    <VirtualList
      items={rows}
      estimateSize={3.8}
      getItemKey={(r, i) => `${r.type}:${i}:${r.label}`}
      className="min-h-0 flex-1 px-[0.6vh] pb-[0.6vh]"
      empty={<p className="px-[1vh] py-[2vh] text-center text-[1.3vh] text-[#FFFFFF66]">{empty}</p>}
      renderItem={(r) =>
        r.type === "head" ? (
          <div className="px-[1vh] pb-[0.4vh] pt-[1.2vh] text-[1.2vh] font-semibold text-[#FFFFFF66]">{r.label}</div>
        ) : (
          <button
            type="button"
            {...noFocus}
            onClick={() => onPick(r.answer)}
            className="flex min-h-[3.8vh] w-full items-center gap-[1vh] rounded-[0.7vh] px-[1vh] text-left text-[1.35vh] text-[#FFFFFFD9] transition-[background-color,color] duration-150 ease-out hover:bg-[#FFFFFF14] hover:text-white"
          >
            <span className="flex-1 truncate">{r.label}</span>
            {r.sub && <span className="shrink-0 text-[1.15vh] text-[#FFFFFF59]">{r.sub}</span>}
          </button>
        )
      }
    />
  );
}

const SEARCH_FROM = 9;

function Drawer({ request, lang, onClosed }: { request: SceneRequest; lang: SceneLang; onClosed: () => void }) {
  const [query, setQuery] = useState("");
  const [model, setModel] = useState("");
  const [kind, setKind] = useState<unknown>(request.kind === "catalog" ? request.kinds?.[0]?.value : undefined);
  const answer = (value: unknown) => {
    post("answer", { id: request.id, value });
    onClosed();
  };
  const q = query.trim().toLocaleLowerCase();

  const rows = useMemo<Row[]>(() => {
    if (request.kind === "menu") {
      return request.items.flatMap((label, i) => (!q || label.toLocaleLowerCase().includes(q) ? [{ type: "item" as const, label, answer: i + 1 }] : []));
    }
    if (request.kind !== "catalog") return [];
    const out: Row[] = [];
    request.groups.forEach((g, gi) => {
      const items = g.items.flatMap((label, ii) => (!q || label.toLocaleLowerCase().includes(q) ? [{ type: "item" as const, label, sub: q ? g.label : undefined, answer: { group: gi + 1, item: ii + 1 } }] : []));
      if (items.length === 0) return;
      if (!q) out.push({ type: "head", label: g.label });
      out.push(...items);
    });
    return out;
  }, [request, q]);

  const searchable = request.kind === "catalog" || (request.kind === "menu" && request.items.length >= SEARCH_FROM);
  const firstItem = rows.find((r): r is Extract<Row, { type: "item" }> => r.type === "item");

  return (
    <motion.aside data-scene-ui initial={{ opacity: 0, x: -16 }} animate={{ opacity: 1, x: 0 }} transition={enter} className={cn("pointer-events-auto fixed left-[2vh] top-[10vh] flex max-h-[74vh] w-[34vh] flex-col", surface)}>
      <div className="flex items-center gap-[1vh] px-[1.6vh] pb-[1vh] pt-[1.3vh]">
        <span className="flex-1 text-[1.5vh] font-semibold leading-[1.3]">{request.title}</span>
        <button type="button" {...noFocus} aria-label={lang.ADMIN_TOOL_CANCEL} onClick={() => answer(null)} className="flex size-[3vh] items-center justify-center rounded-full text-[#FFFFFF99] transition-[background-color,color] duration-150 ease-out hover:bg-[#FFFFFF14] hover:text-white">
          <FaXmark className="h-[1.4vh] w-[1.4vh]" aria-hidden="true" />
        </button>
      </div>
      {request.kind === "input" ? (
        <div className="flex flex-col gap-[1vh] px-[1.6vh] pb-[1.6vh]">
          <TextBox value={model} onChange={setModel} onSubmit={() => answer(model.trim())} autoFocus />
          <button type="button" {...noFocus} disabled={!model.trim()} onClick={() => answer(model.trim())} className="h-[3.8vh] rounded-[0.7vh] bg-accent text-[1.35vh] font-bold text-accent-text transition-[background-color] duration-150 ease-out hover:bg-accent-hover disabled:opacity-40">
            {lang.ADMIN_TOOL_SCENE_OK}
          </button>
        </div>
      ) : (
        <>
          {searchable && (
            <div className="px-[1.6vh] pb-[0.6vh]">
              <TextBox value={query} onChange={setQuery} onSubmit={() => firstItem && answer(firstItem.answer)} placeholder={lang.ADMIN_TOOL_SCENE_SEARCH} icon />
            </div>
          )}
          <RowList rows={rows} empty={lang.ADMIN_TOOL_SCENE_NO_RESULT ?? ""} onPick={answer} />
          {request.kind === "catalog" && request.kinds && (
            <div className="flex flex-col gap-[0.8vh] border-t border-[#FFFFFF14] px-[1.6vh] py-[1.2vh]">
              <span className="text-[1.25vh] text-[#FFFFFFB2]">{lang.ADMIN_TOOL_SCENE_MODEL_TYPE}</span>
              <div className="flex gap-[0.5vh]">
                {request.kinds.map((k) => (
                  <button
                    key={String(k.value)}
                    type="button"
                    {...noFocus}
                    aria-pressed={kind === k.value}
                    onClick={() => setKind(k.value)}
                    className={cn("flex-1 rounded-full py-[0.5vh] text-center text-[1.25vh] transition-[background-color,color] duration-150 ease-out", kind === k.value ? "bg-accent font-semibold text-accent-text" : "bg-[#FFFFFF0F] text-[#FFFFFFCC] hover:bg-[#FFFFFF1F]")}
                  >
                    {k.label}
                  </button>
                ))}
              </div>
              <div className="flex gap-[0.6vh]">
                <div className="min-w-0 flex-1">
                  <TextBox value={model} onChange={setModel} onSubmit={() => model.trim() && answer({ kind, model: model.trim() })} placeholder="prop_roadcone02a" />
                </div>
                <button type="button" {...noFocus} disabled={!model.trim()} onClick={() => answer({ kind, model: model.trim() })} className="h-[3.8vh] shrink-0 rounded-[0.7vh] bg-accent px-[1.4vh] text-[1.3vh] font-bold text-accent-text transition-[background-color] duration-150 ease-out hover:bg-accent-hover disabled:opacity-40">
                  {lang.ADMIN_TOOL_SCENE_ADD}
                </button>
              </div>
            </div>
          )}
        </>
      )}
    </motion.aside>
  );
}

// Hint line and toast ------------------------------------------------------------------------------------------------

function HintBar({ rows, back, lang }: { rows: SceneHintRow[]; back: boolean; lang: SceneLang }) {
  return (
    <div className={cn("pointer-events-none fixed bottom-[3vh] left-1/2 flex max-w-[90vw] -translate-x-1/2 items-center gap-[1.8vh] px-[1.8vh] py-[0.9vh] text-[1.25vh] text-[#FFFFFFCC]", surface, "rounded-full")}>
      {rows.map((r, i) => (
        <span key={i} className="flex shrink-0 items-center gap-[0.5vh] whitespace-nowrap">
          {r.keys.map((k) => (
            <Kbd key={k}>{k}</Kbd>
          ))}
          <span className="ml-[0.2vh]">{r.label}</span>
        </span>
      ))}
      {back && (
        <button type="button" data-scene-ui {...noFocus} onClick={() => post("back")} className="pointer-events-auto -my-[0.4vh] -mr-[1vh] flex items-center gap-[0.6vh] rounded-full bg-[#FFFFFF14] px-[1.2vh] py-[0.5vh] font-medium text-white transition-[background-color] duration-150 ease-out hover:bg-[#FFFFFF26]">
          {lang.ADMIN_TOOL_SCENE_BACK}
        </button>
      )}
    </div>
  );
}

const TOAST_MS = 2600;

function Toast({ toast }: { toast: SceneToast | null }) {
  const [shown, setShown] = useState<SceneToast | null>(null);
  useEffect(() => {
    if (!toast) return;
    setShown(toast);
    const timer = setTimeout(() => setShown(null), TOAST_MS);
    return () => clearTimeout(timer);
  }, [toast]);
  if (!shown) return null;
  return (
    <motion.div
      key={shown.at}
      initial={{ opacity: 0, y: 8 }}
      animate={{ opacity: 1, y: 0 }}
      transition={enter}
      className={cn("pointer-events-none fixed bottom-[8.5vh] left-1/2 max-w-[60vh] -translate-x-1/2 px-[1.6vh] py-[1vh] text-center text-[1.3vh]", surface, shown.tone === "error" ? "text-[#F87171]" : "text-white")}
    >
      {shown.text}
    </motion.div>
  );
}

// Screen -------------------------------------------------------------------------------------------------------------

interface Props {
  lang: SceneLang;
  state: SceneState | null;
  request: SceneRequest | null;
  toast: SceneToast | null;
  onRequestClosed: () => void;
}

export default function SceneEditor({ lang, state, request, toast, onRequestClosed }: Props) {
  useOverTracker();
  return (
    <div className="tgi-admin pointer-events-none fixed inset-0 z-[60]">
      {state && <Toolbar state={state} lang={lang} />}
      {state?.selection && !request && <SelectionPanel key="selection" selection={state.selection} busy={state.busy} />}
      {request && <Drawer key={request.id} request={request} lang={lang} onClosed={onRequestClosed} />}
      {state && <HintBar rows={state.hint} back={state.back} lang={lang} />}
      <Toast toast={toast} />
    </div>
  );
}

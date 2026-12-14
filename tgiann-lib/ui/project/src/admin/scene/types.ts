// Messages of the admin lib scene editor (tgiann-lib adminPanel/client/tools/scene.lua through
// client/adminPanel/sceneEditor.lua). Lua sends them as "sceneEditor:<name>"; every one is parsed here from unknown.

export interface SceneTool {
  id: string;
  icon: string;
  label: string;
  key?: string;
  active?: boolean;
  disabled?: boolean;
  tone?: "danger";
}

export interface SceneOption {
  label: string;
  value: string | number | boolean;
}

export type SceneField =
  | { type: "select"; id: string; label: string; value: unknown; options: SceneOption[] }
  | { type: "toggle"; id: string; label: string; value: boolean }
  | { type: "slider"; id: string; label: string; value: number; min: number; max: number; step: number; unit?: string }
  | { type: "info"; id: string; label: string };

export interface SceneHintRow {
  keys: string[];
  label: string;
}

export interface SceneState {
  busy: boolean;
  tools: SceneTool[];
  canUndo: boolean;
  canRedo: boolean;
  canPaste: boolean;
  count: number;
  max: number;
  discarding: boolean;
  selection: { title: string; fields: SceneField[]; actions: SceneTool[] } | null;
  hint: SceneHintRow[];
  back: boolean;
}

export type SceneRequest =
  | { kind: "menu"; id: number; title: string; items: string[] }
  | { kind: "input"; id: number; title: string }
  | { kind: "catalog"; id: number; title: string; groups: { label: string; items: string[] }[]; kinds: SceneOption[] | null };

export interface SceneToast {
  text: string;
  tone: "info" | "error";
  at: number;
}

export type SceneLang = Record<string, string>;

type Obj = Record<string, unknown>;

const isObj = (v: unknown): v is Obj => typeof v === "object" && v !== null && !Array.isArray(v);
const str = (v: unknown, fallback = ""): string => (typeof v === "string" ? v : fallback);
const num = (v: unknown, fallback = 0): number => (typeof v === "number" && Number.isFinite(v) ? v : fallback);
// an empty Lua table arrives as {} or []
const list = (v: unknown): unknown[] => (Array.isArray(v) ? v : []);
const strings = (v: unknown): string[] => list(v).map((x) => str(x));

function parseTool(v: unknown): SceneTool | null {
  if (!isObj(v) || typeof v.id !== "string") return null;
  return {
    id: v.id,
    icon: str(v.icon),
    label: str(v.label),
    key: typeof v.key === "string" ? v.key : undefined,
    active: v.active === true,
    disabled: v.disabled === true,
    tone: v.tone === "danger" ? "danger" : undefined,
  };
}

function parseOption(v: unknown): SceneOption | null {
  if (!isObj(v)) return null;
  const value = v.value;
  if (typeof value !== "string" && typeof value !== "number" && typeof value !== "boolean") return null;
  return { label: str(v.label), value };
}

function parseField(v: unknown): SceneField | null {
  if (!isObj(v) || typeof v.id !== "string") return null;
  const base = { id: v.id, label: str(v.label) };
  switch (v.type) {
    case "select":
      return { ...base, type: "select", value: v.value, options: list(v.options).map(parseOption).filter((o): o is SceneOption => o !== null) };
    case "toggle":
      return { ...base, type: "toggle", value: v.value === true };
    case "slider": {
      const min = num(v.min, 0);
      const max = num(v.max, 100);
      return { ...base, type: "slider", value: num(v.value, min), min, max, step: num(v.step, 1), unit: typeof v.unit === "string" ? v.unit : undefined };
    }
    case "info":
      return { ...base, type: "info" };
    default:
      return null;
  }
}

const tools = (v: unknown): SceneTool[] => list(v).map(parseTool).filter((t): t is SceneTool => t !== null);

const hintRows = (v: unknown): SceneHintRow[] => list(v).flatMap((r) => (isObj(r) ? [{ keys: strings(r.keys), label: str(r.label) }] : []));

/** "sceneEditor:hint": only the hint line changed (a live readout while picking) */
export function parseHint(v: unknown): SceneHintRow[] {
  return hintRows(isObj(v) ? v.rows : null);
}

export function parseState(raw: unknown): SceneState | null {
  const v: unknown = typeof raw === "string" ? JSON.parse(raw) : raw;
  if (!isObj(v)) return null;
  const sel = v.selection;
  return {
    busy: v.busy === true,
    tools: tools(v.tools),
    canUndo: v.canUndo === true,
    canRedo: v.canRedo === true,
    canPaste: v.canPaste === true,
    count: num(v.count),
    max: num(v.max),
    discarding: v.discarding === true,
    selection: isObj(sel)
      ? { title: str(sel.title), fields: list(sel.fields).map(parseField).filter((f): f is SceneField => f !== null), actions: tools(sel.actions) }
      : null,
    hint: hintRows(v.hint),
    back: v.back === true,
  };
}

export function parseRequest(kind: SceneRequest["kind"], v: unknown): SceneRequest | null {
  if (!isObj(v) || typeof v.id !== "number") return null;
  const title = str(v.title);
  if (kind === "menu") return { kind, id: v.id, title, items: strings(v.items) };
  if (kind === "input") return { kind, id: v.id, title };
  const kinds = list(v.kinds).map(parseOption).filter((o): o is SceneOption => o !== null);
  return {
    kind,
    id: v.id,
    title,
    groups: list(v.groups).flatMap((g) => (isObj(g) ? [{ label: str(g.label), items: strings(g.items) }] : [])),
    kinds: kinds.length > 0 ? kinds : null,
  };
}

export function parseLang(v: unknown): SceneLang {
  const out: SceneLang = {};
  const lang = isObj(v) && isObj(v.lang) ? v.lang : {};
  for (const [k, value] of Object.entries(lang)) if (typeof value === "string") out[k] = value;
  return out;
}

export function parseToast(v: unknown): SceneToast | null {
  if (!isObj(v) || typeof v.text !== "string") return null;
  return { text: v.text, tone: v.tone === "error" ? "error" : "info", at: Date.now() };
}

/** "{0} / {1}" filled in order */
export function fmt(text: string | undefined, ...args: (string | number)[]): string {
  return (text ?? "").replace(/\{(\d+)\}/g, (_, i: string) => String(args[Number(i)] ?? ""));
}

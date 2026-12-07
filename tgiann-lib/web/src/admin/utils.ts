import { clsx, type ClassValue } from "clsx";
import { twMerge } from "tailwind-merge";
import type { Rec } from "./types";

export function cn(...inputs: ClassValue[]) {
  return twMerge(clsx(inputs));
}

/** Value at a dotted path ("distances.spawn"). */
export function getAt(obj: unknown, path: string): unknown {
  let v: unknown = obj;
  for (const part of path.split(".")) {
    if (v === null || typeof v !== "object") return undefined;
    v = (v as Rec)[part];
  }
  return v;
}

/** Every value at a dotted path where "[]" walks a list ("recipes[].item", "stations[].items[]"). */
export function valuesAt(obj: unknown, path: string): unknown[] {
  const at = path.indexOf("[]");
  if (at < 0) {
    const v = getAt(obj, path);
    return v === undefined ? [] : [v];
  }
  const list = at === 0 ? obj : getAt(obj, path.slice(0, at));
  if (!Array.isArray(list)) return [];
  const rest = path.slice(at + 2).replace(/^\./, "");
  return rest ? list.flatMap((x) => valuesAt(x, rest)) : list;
}

/** Copy of obj with fn applied to every value at a path where "[]" walks a list (a key dropped from every station). */
export function mapAt(obj: unknown, path: string, fn: (v: unknown) => unknown): unknown {
  const at = path.indexOf("[]");
  if (at < 0) return setAt(obj, path, fn(getAt(obj, path)));
  const head = path.slice(0, at);
  const rest = path.slice(at + 2).replace(/^\./, "");
  const list = head ? getAt(obj, head) : obj;
  if (!Array.isArray(list)) return obj;
  const next = list.map((x) => (rest ? mapAt(x, rest, fn) : fn(x)));
  return head ? setAt(obj, head, next) : next;
}

/** The text names at paths of one or more objects ("[]" walks lists), each once, in the order found. */
export function namesAt(objs: unknown[], paths: string[]): string[] {
  const out = new Set<string>();
  for (const o of objs) for (const p of paths) for (const v of valuesAt(o, p)) if (typeof v === "string" && v !== "") out.add(v);
  return [...out];
}

/** Copy of obj with the value at a dotted path replaced (undefined removes it). */
export function setAt<T>(obj: T, path: string, value: unknown): T {
  const [head, ...rest] = path.split(".");
  // an empty Lua table reaches the panel as []: a named key turns it into an object (a key set on a list is
  // dropped when the patch is sent)
  const emptyListAsObject = Array.isArray(obj) && obj.length === 0 && !/^\d+$/.test(head);
  let base: Rec;
  if (Array.isArray(obj) && !emptyListAsObject) base = [...obj] as unknown as Rec;
  else if (emptyListAsObject) base = {};
  else base = { ...((obj ?? {}) as Rec) };
  if (rest.length === 0) {
    if (value === undefined) delete base[head];
    else base[head] = value;
  } else {
    base[head] = setAt(base[head], rest.join("."), value);
  }
  return base as T;
}

/** First segment of a path = the record section a patch replaces. */
export function sectionOf(path: string): string {
  return path.split(".")[0];
}

/** Record key from a label: lower case a-z, 0-9 and _. */
export function keyFromLabel(label: string, max: number): string {
  const tr: Record<string, string> = { ç: "c", ğ: "g", ı: "i", i̇: "i", ö: "o", ş: "s", ü: "u" };
  return label
    .toLocaleLowerCase("tr")
    .replace(/[çğıöşü]/g, (c) => tr[c] ?? c)
    .replace(/[^a-z0-9]+/g, "_")
    .replace(/^_+|_+$/g, "")
    .slice(0, max);
}

/** JSON null does not reliably become a Lua nil: absent fields are left out instead. */
export function stripEmpty(value: unknown): unknown {
  if (Array.isArray(value)) return value.map(stripEmpty);
  if (value && typeof value === "object") {
    const out: Rec = {};
    for (const [k, v] of Object.entries(value)) {
      if (v !== undefined && v !== null) out[k] = stripEmpty(v);
    }
    return out;
  }
  return value;
}

export const vhPx = () => window.innerHeight / 100;

/** Turkish order for labels; one collator, a locale compare per call is slow on long lists in the game CEF. */
export const compareTr = new Intl.Collator("tr").compare;

/** n rounded to d decimals. */
export const round = (n: number, d: number) => Math.round(n * 10 ** d) / 10 ** d;

/** Where a dropdown list of an anchor fits on screen: under it when the list fits there or there is more room under
 *  than over it, else over it; maxHeight keeps it inside the screen, left keeps it off the right edge. Heights in px. */
export function dropPlace(rect: DOMRect, wanted: number, width: number) {
  const gap = 4;
  const margin = vhPx();
  const under = window.innerHeight - rect.bottom - gap - margin;
  const over = rect.top - gap - margin;
  const down = under >= wanted || under >= over;
  return {
    left: Math.max(margin, Math.min(rect.left, window.innerWidth - width - margin)),
    width,
    maxHeight: Math.min(wanted, down ? under : over),
    ...(down ? { top: rect.bottom + gap } : { bottom: window.innerHeight - rect.top + gap }),
  };
}

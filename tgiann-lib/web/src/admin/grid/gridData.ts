import { asRecord } from "../store";
import type { GridSpec, Patch, Rec } from "../types";

export type Gender = "male" | "female";
export const GENDERS: Gender[] = ["male", "female"];

/** one collection of a slot: its name ("" = the game's own clothes) and the local indexes it has */
export interface GridCollection {
  c: string;
  l: number[];
}

export interface Catalog {
  image: string;
  /** picture template per slot, for slots whose pictures are named otherwise */
  images: Record<string, string>;
  slots: Record<string, GridCollection[]>;
}

/** The catalog the script's client lookup sends for one gender. */
export function catalogOf(raw: unknown, gender: Gender): Catalog {
  const all = asRecord<unknown>(raw);
  const slots: Record<string, GridCollection[]> = {};
  for (const [slot, list] of Object.entries(asRecord<unknown>(all[gender]))) {
    slots[slot] = (Array.isArray(list) ? list : []).filter((x): x is GridCollection => !!x && typeof x === "object" && Array.isArray((x as GridCollection).l));
  }
  const images: Record<string, string> = {};
  for (const [slot, template] of Object.entries(asRecord<unknown>(all.images))) if (typeof template === "string") images[slot] = template;
  return { image: typeof all.image === "string" ? all.image : "", images, slots };
}

export function fill(template: string, vars: Record<string, string | number>): string {
  return template.replace(/\{(\w+)\}/g, (m, name: string) => (name in vars ? String(vars[name]) : m));
}

/** "components_8" -> kind "components", id "8", kind1 "component" (the picture name) */
export function slotParts(slot: string) {
  const at = slot.lastIndexOf("_");
  const kind = slot.slice(0, at);
  return { kind, id: slot.slice(at + 1), kind1: kind === "props" ? "prop" : "component" };
}

export interface Tile {
  key: string;
  collection: string;
  index: number;
  image: string;
}

export function tilesOf(grid: GridSpec, catalog: Catalog, gender: Gender, slot: string, coll: GridCollection): Tile[] {
  const { kind, id, kind1 } = slotParts(slot);
  const image = catalog.images[slot] ?? catalog.image;
  return coll.l.map((index) => ({
    key: fill(grid.key, { model: grid.models[gender], kind, id, collection: coll.c, index }),
    collection: coll.c,
    index,
    image: image ? fill(image, { gender, kind1, id, collection: coll.c, index }) : "",
  }));
}

/** The patch that leaves one section of a drawable's record at value: a missing record is created with it, a record
 *  whose last section goes is deleted. null = nothing changes. */
export function sectionPatch(file: string, key: string, record: Rec | undefined, section: string, value: unknown): Patch | null {
  const empty = value === undefined || value === null || value === false;
  if (!record) return empty ? null : { file, action: "create", key, value: { [section]: value } };
  if (empty) {
    if (record[section] === undefined) return null;
    const others = Object.keys(record).some((k) => k !== section && record[k] !== undefined && record[k] !== null);
    return others ? { file, action: "remove", key, section } : { file, action: "delete", key };
  }
  return { file, action: "set", key, section, value };
}

/** Whether a tile's record holds a value of the grid (the "set" count, the ring, the "only set" filter): the flag on, a
 *  price (of the shown list), a pick. */
export function isSet(grid: GridSpec, record: Rec | undefined, list: string, listPath: string): boolean {
  if (!record) return false;
  if (grid.mode === "flag") return record[grid.path] === true;
  if (grid.mode === "select") return typeof record[grid.path] === "string" && record[grid.path] !== "";
  if (list) return asRecord<number>(record[listPath])[list] !== undefined;
  return typeof record[grid.path] === "number";
}

/** the lists map of a record without one list (undefined when nothing is left) */
export function withListPrice(record: Rec | undefined, listPath: string, list: string, price: number | undefined): Rec | undefined {
  const next = { ...asRecord<number>(record?.[listPath]) };
  if (price === undefined) delete next[list];
  else next[list] = price;
  return Object.keys(next).length > 0 ? next : undefined;
}

/** "" and "base" are the same collection (keys and pictures use "", settings outfits "base") */
export const sameCollection = (a: unknown, b: string) => (a === "" || a === "base" ? "" : a) === (b === "base" ? "" : b);

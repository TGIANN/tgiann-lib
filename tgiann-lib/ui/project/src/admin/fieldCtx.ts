import { useMemo } from "react";
import { matches, type FieldSpec, type Rec } from "./types";
import { usePatch } from "./usePatch";
import { getAt, sectionOf, setAt } from "./utils";

/** Where a field reads and writes: a record, or one row of a list inside it. */
export interface FieldCtx {
  file: string;
  key: string;
  record: Rec;
  /** value at a path of this context */
  get: (path: string) => unknown;
  /** commit a new value at a path of this context */
  set: (path: string, value: unknown) => void;
  /** true inside a list row: controls are laid out inline */
  row?: boolean;
  /** the control fills the row width */
  wide?: boolean;
  /** record section a path writes (for the save mark); undefined inside list rows */
  sectionFor?: (path: string) => string;
  /** the record of the editor (record is a row inside list rows and sub editors) */
  root?: Rec;
  /** absolute path of this context inside the record ("cabins.2" = the second row of cabins, 1-based like Lua) */
  base?: string;
  /** the record belongs to the script (file readOnlyIf): fields are shown, nothing is written */
  readOnly?: boolean;
}

/** A path of a context as a path of the record (teleport, pick and world tools resolve it on the Lua side). */
export function absPath(ctx: FieldCtx, path: string): string {
  if (!ctx.base) return path;
  return path ? `${ctx.base}.${path}` : ctx.base;
}

/** Record context: a write replaces the whole section the path starts with. */
export function useRecordCtx(file: string, key: string, record: Rec): FieldCtx {
  const { setSection } = usePatch();
  return useMemo(
    () => ({
      file,
      key,
      record,
      sectionFor: sectionOf,
      get: (path: string) => getAt(record, path),
      set: (path: string, value: unknown) => {
        const section = sectionOf(path);
        const rest = path.slice(section.length + 1);
        const next = rest ? setAt(record[section] ?? {}, rest, value) : value;
        void setSection(file, key, section, next);
      },
    }),
    [file, key, record, setSection],
  );
}

export function visible(spec: { showIf?: FieldSpec["showIf"] }, ctx: FieldCtx): boolean {
  return !spec.showIf || matches(spec.showIf, ctx.record, ctx.get);
}

import { useCallback, useMemo } from "react";
import { tFrom, useAdminSelector } from "./store";
import type { Rec, Text } from "./types";
import { getAt, valuesAt } from "./utils";

/**
 * Template strings of the schema: "{path}" is the record's value, filters after "|":
 *   {bench|ref:bench}          label of the referenced record (a list of keys: every label)
 *   a list value is shown joined with ", "
 *   {recipes|len}              list length
 *   {result.item|item}         item label
 *   {access.type|upper}
 *   {$key|usedBy:station:bench} how many records of another file reference this one
 * A { lang, args } object is a language key (itself a template) with template arguments.
 */
/** A langText value ({ tr, en }) in the server language, else English, else the first one written; other values as they are. */
export function localized(v: unknown, language: string): unknown {
  if (v === null || typeof v !== "object" || Array.isArray(v)) return v;
  const o = v as Record<string, unknown>;
  for (const code of [language, "en", ...Object.keys(o)]) {
    if (typeof o[code] === "string" && o[code] !== "") return o[code];
  }
  return v;
}

export function useText() {
  const lang = useAdminSelector((s) => s.admin.lang);
  const language = useAdminSelector((s) => s.admin.lookups.language);
  const records = useAdminSelector((s) => s.admin.records);
  const schema = useAdminSelector((s) => s.admin.schema);
  const items = useAdminSelector((s) => s.admin.lookups.items);
  const itemLabels = useMemo(() => new Map(items.map((i) => [i.name, i.label])), [items]);

  const labelOf = useCallback(
    (file: string, key: string) => {
      const record = records[file]?.[key];
      // labelItem: the label of the item the record is about
      const item = schema?.files[file]?.labelItem;
      if (item) {
        const name = record ? getAt(record, item) : undefined;
        return typeof name === "string" && name !== "" ? (itemLabels.get(name) ?? name) : key;
      }
      const path = schema?.files[file]?.labelPath ?? "label";
      const label = record ? localized(getAt(record, path), language) : undefined;
      return typeof label === "string" && label !== "" ? label : key;
    },
    [records, schema, language, itemLabels],
  );

  const usedBy = useCallback(
    (file: string, path: string, key: string) => {
      let n = 0;
      for (const record of Object.values(records[file] ?? {})) {
        // a path with "[]" walks lists ("stations[].globalSets"); a record counts once
        if (valuesAt(record, path).some((v) => v === key || (Array.isArray(v) && v.includes(key)))) n += 1;
      }
      return n;
    },
    [records],
  );

  const template = useCallback(
    (src: string, record: Rec | undefined, key: string) =>
      src.replace(/\{([^{}]+)\}/g, (_, expr: string) => {
        const [path, ...filters] = expr.split("|");
        let v: unknown = path === "$key" ? key : localized(getAt(record, path), language);
        for (const f of filters) {
          const [name, a, b] = f.split(":");
          if (name === "ref") v = typeof v === "string" ? labelOf(a, v) : Array.isArray(v) ? v.map((x) => (typeof x === "string" ? labelOf(a, x) : "")) : "";
          else if (name === "len") v = Array.isArray(v) ? v.length : 0;
          else if (name === "item") v = typeof v === "string" ? (itemLabels.get(v) ?? v) : "";
          else if (name === "upper") v = String(v ?? "").toUpperCase();
          else if (name === "usedBy") v = usedBy(a, b, key);
        }
        if (Array.isArray(v)) return v.filter((x) => x !== "" && x !== null && x !== undefined).join(", ");
        return v === undefined || v === null || v === false ? "" : String(v);
      }),
    [labelOf, usedBy, itemLabels, language],
  );

  const text = useCallback(
    (spec: Text, record?: Rec, key = ""): string => {
      if (typeof spec === "string") return template(spec, record, key);
      const k = template(spec.lang, record, key);
      return tFrom(lang, k, ...(spec.args ?? []).map((a) => text(a, record, key)));
    },
    [template, lang],
  );

  const itemLabel = useCallback((name: string) => itemLabels.get(name) ?? name, [itemLabels]);

  return { text, labelOf, usedBy, itemLabel };
}

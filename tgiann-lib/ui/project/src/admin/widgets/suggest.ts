import { useMemo } from "react";
import { type FieldCtx } from "../fieldCtx";
import { type DropdownOption } from "../fields/SearchDropdown";
import { useAdminSelector, useT } from "../store";
import { useText } from "../text";
import { type ItemSuggest, type ListSuggest } from "../types";
import { compareTr, namesAt, valuesAt } from "../utils";

/** Item names a suggest spec points at: paths of the record (root), and of every record of its files. */
export function useSuggestNames(spec: ListSuggest | undefined, ctx: FieldCtx): string[] {
  const records = useAdminSelector((s) => s.admin.records);
  const root = ctx.root ?? ctx.record;
  return useMemo(() => {
    if (!spec) return [];
    const names = namesAt([root], spec.paths ?? []);
    for (const f of spec.files ?? []) names.push(...namesAt(Object.values(records[f.file] ?? {}), f.paths));
    for (const r of spec.refs ?? []) {
      // a path may hold one value or a list of them
      const vias = r.via ? valuesAt(root, r.via).flat() : [root];
      for (const via of vias) {
        const keys = valuesAt(via, r.refs).flat().filter((k): k is string => typeof k === "string");
        const skip = new Set(r.exclude ? valuesAt(via, r.exclude).flat() : []);
        const refRecords = keys.map((k) => records[r.file]?.[k]).filter((x) => x !== undefined);
        names.push(...namesAt(refRecords, r.paths).filter((n) => !skip.has(n)));
      }
    }
    return [...new Set(names)];
  }, [spec, root, records]);
}

/** The suggested items as the leading group of an item search: items not counted yet first, the rest with "on {n}". */
export function useItemSuggest(spec: ItemSuggest | ListSuggest | undefined, ctx: FieldCtx): { label: string; options: DropdownOption[] } | undefined {
  const t = useT();
  const { itemLabel } = useText();
  const names = useSuggestNames(spec, ctx);
  const root = ctx.root ?? ctx.record;
  return useMemo(() => {
    if (!spec || names.length === 0) return undefined;
    const counts = new Map<string, number>();
    for (const p of spec.counts ?? []) {
      for (const v of valuesAt(root, p)) if (typeof v === "string") counts.set(v, (counts.get(v) ?? 0) + 1);
    }
    const options = names
      .map((name) => ({ value: name, label: itemLabel(name), n: counts.get(name) ?? 0 }))
      .sort((a, b) => (a.n === 0 ? 0 : 1) - (b.n === 0 ? 0 : 1) || compareTr(a.label, b.label))
      .map((o) => ({ value: o.value, label: o.label, note: o.n > 0 ? t("ADMIN_SUGGEST_COUNT", o.n) : undefined }));
    return { label: t(spec.label ?? "ADMIN_SUGGESTED"), options };
  }, [spec, names, root, itemLabel, t]);
}

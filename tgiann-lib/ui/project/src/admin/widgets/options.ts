import { useMemo } from "react";
import { GAME_CONTROLS, GAME_KEYS } from "../gameKeys";
import scenarios from "../scenarios.json";
import { useAdminSelector, useT } from "../store";
import { localized, useText } from "../text";
import { matches, type Option, type Rec, type ShowIf } from "../types";
import { getAt, compareTr } from "../utils";

/** Keys a NUI page listens for (react-hotkeys-hook names), not the game's key bind ids */
const NUI_KEYS = [
  ...Array.from("ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"),
  ...Array.from({ length: 12 }, (_, i) => `F${i + 1}`),
  "Escape", "Backspace", "Tab", "Enter", "Space", "Delete", "Insert", "Home", "End", "PageUp", "PageDown", "ArrowUp", "ArrowDown", "ArrowLeft", "ArrowRight",
].map((k) => ({ value: k, label: k }));

/** Row of a select list whose stored value may be a custom one */
type OptionRow = { value: string; label: string; raw?: unknown; icon?: string };

interface OptionSpec {
  options?: Option[];
  source?: string;
  none?: string;
  where?: ShowIf;
  extra?: Option[];
  valuePath?: string;
  fromRecord?: { path: string; value?: string; label?: string };
  /** the editor's record, read by fromRecord */
  record?: unknown;
  /** the job whose grades are the options (gradesOf) */
  job?: string;
}

/** Options of a select: inline (language keys), a script list (schema.options), the records of a file, the framework's jobs, or a game list (keys, controls). */
export function useOptions(spec: OptionSpec) {
  const t = useT();
  const schema = useAdminSelector((s) => s.admin.schema);
  const records = useAdminSelector((s) => s.admin.records);
  const lookups = useAdminSelector((s) => s.admin.lookups);
  const { labelOf } = useText();
  const fromRows = spec.fromRecord ? getAt(spec.record, spec.fromRecord.path) : undefined;
  const { fromRecord, job, valuePath } = spec;
  return useMemo(() => {
    // value is the option as text (select keys), raw what is stored (a number, true / false)
    let list: OptionRow[] = [];
    const src = spec.source ?? "";
    if (fromRecord) {
      const valueKey = fromRecord.value ?? "value";
      const labelKey = fromRecord.label ?? valueKey;
      list = (Array.isArray(fromRows) ? (fromRows as Rec[]) : [])
        .map((r) => ({ value: String(getAt(r, valueKey) ?? ""), label: String(localized(getAt(r, labelKey), lookups.language) || getAt(r, valueKey) || "") }))
        .filter((o) => o.value !== "");
    } else if (job !== undefined) {
      list = (lookups.jobs.find((j) => j.name === job)?.grades ?? []).map((g) => ({ value: g.value, label: `${g.value} | ${g.label}` }));
    } else if (src === "gangs") {
      list = lookups.gangs.map((g) => ({ value: g.name, label: g.label || g.name })).sort((a, b) => compareTr(a.label, b.label));
    } else if (src === "accounts") {
      list = lookups.accounts.map((a) => ({ value: a.name, label: a.label || a.name }));
    } else if (src === "nuiKeys") {
      list = NUI_KEYS;
    } else if (src.startsWith("lookup:")) {
      // a script list: value -> label
      list = Object.entries(lookups.custom[src.slice(7)] ?? {})
        .map(([value, label]) => ({ value, label: typeof label === "string" ? label : value }))
        .sort((a, b) => compareTr(a.label, b.label));
    } else if (src === "jobs") {
      // one job of the framework (the jobs lookup)
      list = lookups.jobs.map((j) => ({ value: j.name, label: j.label || j.name })).sort((a, b) => compareTr(a.label, b.label));
    } else if (src === "keys" || src === "controls") {
      list = (src === "keys" ? GAME_KEYS : GAME_CONTROLS).map((o) => ({ value: String(o.value), raw: o.value, label: o.text }));
    } else if (src === "scenarios") {
      // every GTA scenario name (scenarios.json), searched by name: never typed by hand
      list = scenarios.scenarios.map((name) => ({ value: name, label: name }));
    } else if (src.startsWith("records:")) {
      const file = src.slice(8);
      // where: only records whose value at a path matches (the shared emotes of an emote list)
      const w = spec.where;
      const seen = new Set<string>();
      list = Object.keys(records[file] ?? {})
        .filter((k) => !w || matches(w, records[file][k]))
        .map((k) => ({ value: valuePath ? String(getAt(records[file][k], valuePath) ?? k) : k, label: labelOf(file, k) }))
        .filter((o) => !seen.has(o.value) && !!seen.add(o.value))
        .sort((a, b) => compareTr(a.label, b.label));
    } else if (src.startsWith("settings:")) {
      // values picked in a settings file of the panel (enabled accounts); labels from the lookups
      const [, file, path] = src.split(":");
      const picked = getAt(records[file]?.main, path);
      const labels = new Map(lookups.accounts.map((a) => [a.name, a.label]));
      list = (Array.isArray(picked) ? (picked as string[]) : []).map((v) => ({ value: v, label: labels.get(v) ?? v }));
    } else if (src.startsWith("options:")) {
      list = (schema?.options?.[src.slice(8)] ?? []).map((o) => ({ value: String(o.value), raw: o.value, icon: o.icon, label: o.text ?? (o.label ? t(o.label) : String(o.value)) }));
    } else {
      list = (spec.options ?? []).map((o) => ({ value: String(o.value), raw: o.value, icon: o.icon, label: o.text ?? (o.label ? t(o.label) : String(o.value)) }));
    }
    // fixed choices led before the source's list ("Not shown" next to the records of a file)
    if (spec.extra) list.unshift(...spec.extra.map((o) => ({ value: String(o.value), raw: o.value, icon: o.icon, label: o.text ?? (o.label ? t(o.label) : String(o.value)) })));
    if (spec.none) list.unshift({ value: "", label: t(spec.none) });
    return list;
  }, [spec.source, spec.options, spec.none, spec.where, spec.extra, fromRecord, fromRows, job, valuePath, schema, records, lookups, labelOf, t]);
}

/** Without a "none" option a value that is not listed shows a placeholder instead of the first option. */
export function withPlaceholder(options: { value: string; label: string }[], value: string, hasNone: boolean, placeholder: string) {
  if (hasNone || options.some((o) => o.value === value)) return options;
  return [{ value: "", label: placeholder }, ...options];
}

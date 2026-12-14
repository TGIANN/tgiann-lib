import { Fragment, useMemo, useState } from "react";
import { type FieldCtx } from "../fieldCtx";
import TextField from "../fields/TextField";
import { useAdminSelector, useT } from "../store";
import { type FieldSpec, type Option } from "../types";
import { valuesAt } from "../utils";
import ToggleTile from "./toggleTree/ToggleTile";

type Spec = Extract<FieldSpec, { widget: "toggleTree" }>;

const names = (v: unknown) => (Array.isArray(v) ? v.map(String) : []);

/**
 * Switches over a tree of options (part categories and their slots), drawn as picture tiles. The names switched off
 * are kept at path; a parent switched off closes its children. With inherit the starting state comes from referenced
 * records (the part sets of a shop): a change is kept at path (off) or onPath (back on) and can be reset.
 */
export function ToggleTreeW({ spec, ctx }: { spec: Spec; ctx: FieldCtx }) {
  const t = useT();
  const schemaOptions = useAdminSelector((s) => s.admin.schema?.options);
  const refRecords = useAdminSelector((s) => (spec.inherit ? s.admin.records[spec.inherit.file] : undefined));
  const [query, setQuery] = useState("");
  const [expanded, setExpanded] = useState<string[]>([]);

  const tree: Option[] = useMemo(() => (spec.source.startsWith("options:") ? (schemaOptions?.[spec.source.slice(8)] ?? []) : []), [spec.source, schemaOptions]);
  const off = new Set(names(ctx.get(spec.path)));
  const on = new Set(spec.onPath ? names(ctx.get(spec.onPath)) : []);
  const inheritedOff = useMemo(() => {
    const out = new Set<string>();
    if (!spec.inherit || !refRecords) return out;
    for (const ref of names(ctx.get(spec.inherit.refs))) {
      for (const v of valuesAt(refRecords[ref], spec.inherit.path)) names(v).forEach((n) => out.add(n));
    }
    return out;
  }, [spec.inherit, refRecords, ctx]);

  const base = (key: string) => !inheritedOff.has(key);
  const isOn = (key: string) => (off.has(key) ? false : on.has(key) ? true : base(key));
  const changed = (key: string) => !!spec.inherit && (off.has(key) || on.has(key));

  const write = (key: string, next: boolean | null) => {
    const hadOff = off.has(key);
    const hadOn = on.has(key);
    off.delete(key);
    on.delete(key);
    // null = back to the inherited state; without inherit only the closed names are kept
    if (next !== null && (!spec.inherit || next !== base(key))) (next ? on : off).add(key);
    if (hadOff !== off.has(key)) ctx.set(spec.path, [...off]);
    if (spec.onPath && hadOn !== on.has(key)) ctx.set(spec.onPath, [...on]);
  };

  const label = (o: Option) => o.text ?? (o.label ? t(o.label) : String(o.value));
  const image = (o: Option) => (spec.image && o.image ? spec.image.split("{image}").join(o.image) : undefined);
  const fallback = spec.image && spec.imageFallback ? spec.image.split("{image}").join(spec.imageFallback) : undefined;
  const q = query.trim().toLocaleLowerCase("tr");
  const hit = (o: Option) => !q || label(o).toLocaleLowerCase("tr").includes(q) || String(o.value).toLowerCase().includes(q);
  const toggleOpen = (key: string) => setExpanded((prev) => (prev.includes(key) ? prev.filter((k) => k !== key) : [...prev, key]));

  return (
    <div className="flex flex-col gap-[1vh] pb-[1vh]">
      <TextField className="w-full" search live value={query} placeholder={t("ADMIN_LIST_SEARCH")} onCommit={setQuery} />
      <div className="grid grid-cols-3 gap-[0.8vh]">
        {tree.map((parent) => {
          const key = String(parent.value);
          const children = parent.children ?? [];
          const shownChildren = hit(parent) ? children : children.filter(hit);
          if (!hit(parent) && shownChildren.length === 0) return null;
          const parentOn = isOn(key);
          const closed = parentOn ? children.filter((c) => !isOn(String(c.value))).length : 0;
          // a search that matched a slot opens its category
          const open = children.length > 0 && (expanded.includes(key) || (!!q && !hit(parent)));
          return (
            <Fragment key={key}>
              <ToggleTile
                label={label(parent)}
                image={image(parent)}
                fallback={fallback}
                checked={parentOn}
                changed={changed(key)}
                count={children.length}
                closed={closed}
                expanded={open}
                onToggle={(next) => write(key, next)}
                onReset={() => write(key, null)}
                onOpen={children.length ? () => toggleOpen(key) : undefined}
              />
              {open && (
                <div className="col-span-3 grid grid-cols-3 gap-[0.8vh] rounded-[0.8vh] bg-[#0B0B0B] p-[0.8vh] shadow-[inset_0_0_0_0.1vh_rgba(255,255,255,0.04)]">
                  {shownChildren.map((child) => {
                    const childKey = String(child.value);
                    return (
                      <ToggleTile
                        key={childKey}
                        small
                        label={label(child)}
                        image={image(child)}
                        fallback={fallback}
                        checked={parentOn && isOn(childKey)}
                        disabled={!parentOn}
                        changed={changed(childKey)}
                        onToggle={(next) => write(childKey, next)}
                        onReset={() => write(childKey, null)}
                      />
                    );
                  })}
                </div>
              )}
            </Fragment>
          );
        })}
      </div>
    </div>
  );
}

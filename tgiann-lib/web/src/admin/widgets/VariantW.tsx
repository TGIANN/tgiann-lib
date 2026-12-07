import { useMemo, useState } from "react";
import { Field } from "../Field";
import { type FieldCtx, visible } from "../fieldCtx";
import FieldRow from "../fields/FieldRow";
import SelectField from "../fields/SelectField";
import { useAdminSelector, useT } from "../store";
import { type DataSpec, type FieldSpec, type Rec } from "../types";
import { getAt, sectionOf, setAt } from "../utils";

/** A rule with a type and per type fields (access). A rule whose list is still empty stays a local draft. */
export function VariantW({ spec, ctx }: { spec: Extract<FieldSpec, { widget: "variant" }>; ctx: FieldCtx }) {
  const t = useT();
  const schema = useAdminSelector((s) => s.admin.schema);
  const by = spec.by ?? "type";
  const saved = ctx.get(spec.path) as Rec | undefined;
  const [draft, setDraft] = useState<Rec | null>(null);
  const value = draft ?? saved;
  const current = (value?.[by] as string | undefined) ?? "";
  const choice = spec.choices.find((c) => c.value === current);
  // the data spec of the variant itself: walk the path from its section through the object fields, so a variant
  // nested in an object (the idle pose of AdminPanel.Ped: "ped.idle") finds its variants too. Without it the draft
  // check passes on an empty rule, the server refuses it and the panel reload wipes what was picked.
  const dataSpec: DataSpec | undefined = useMemo(() => {
    const keys = spec.path.split(".");
    let at: DataSpec | undefined = schema?.files[ctx.file]?.sections[keys[0]];
    for (const key of keys.slice(1)) at = at?.fields?.[key] ?? at?.of?.fields?.[key];
    return at;
  }, [schema, ctx.file, spec.path]);

  // the server refuses a rule whose required list is empty: keep it here until it is complete
  const complete = (v: Rec) => {
    const fields = dataSpec?.variants?.[String(v[by])] ?? {};
    return Object.entries(fields).every(([k, f]) => {
      const x = v[k];
      if (f.min && (!Array.isArray(x) || x.length < f.min)) return false;
      return f.optional || x !== undefined;
    });
  };
  const change = (next: Rec | undefined) => {
    if (next && !complete(next)) return setDraft(next);
    setDraft(null);
    ctx.set(spec.path, next);
  };
  const draftCtx: FieldCtx = { ...ctx, sectionFor: () => sectionOf(spec.path), get: (p) => getAt(value, p), set: (p, v) => change(setAt(value ?? {}, p, v)) };

  const options = [...(spec.none ? [{ value: "", label: t(spec.none.label) }] : []), ...spec.choices.map((c) => ({ value: c.value, label: t(c.label) }))];
  return (
    <div className="flex flex-col divide-y divide-[#FFFFFF0F]">
      {/* the field's own row already carries spec.label: repeating it here printed the title twice */}
      <FieldRow className="py-[1vh]" label={spec.label ? "" : t("ADMIN_TYPE")} hint={choice?.hint ? t(choice.hint) : spec.none?.hint ? t(spec.none.hint) : undefined}>
          <SelectField
            className="w-full"
            value={current}
            options={options}
            onChange={(next) => {
              if (!next) return change(undefined);
              const keep: Rec = { [by]: next };
              // values of fields that exist in both types carry over (job lists between job and notJob)
              const fields = spec.choices.find((c) => c.value === next)?.fields ?? [];
              for (const f of fields) if (value && value[f.path] !== undefined) keep[f.path] = value[f.path];
              change(keep);
            }}
          />
      </FieldRow>
      {draft && <p className="py-[1vh] text-[1.3vh] leading-[1.4] text-[#FBBF24]">{t("ADMIN_DRAFT")}</p>}
      {choice?.fields.filter((f) => visible(f, draftCtx)).map((f) => <Field key={f.path + f.widget} spec={f} ctx={draftCtx} />)}
    </div>
  );
}

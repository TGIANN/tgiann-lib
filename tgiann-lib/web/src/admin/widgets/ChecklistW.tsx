import { type FieldCtx } from "../fieldCtx";
import FieldRow from "../fields/FieldRow";
import Switch from "../fields/Switch";
import TextField from "../fields/TextField";
import { useAdminSelector, useT } from "../store";
import { type FieldSpec } from "../types";

/**
 * Names to tick on or off: the framework's accounts (tgiann-lib GetMoneyTypes) or a list of the schema
 * (source "options:<key>"); picked names that are not listed any more stay with a warning. With textPath a ticked
 * name gets a short text next to its switch (the account's symbol), kept in the map at textPath.
 */
export function ChecklistW({ spec, ctx }: { spec: Extract<FieldSpec, { widget: "checklist" }>; ctx: FieldCtx }) {
  const t = useT();
  const lookups = useAdminSelector((s) => s.admin.lookups);
  const options = useAdminSelector((s) => s.admin.schema?.options);
  // option values may be numbers (vehicle classes, percents): rows compare by their text, a pick stores the value itself
  const picked = (ctx.get(spec.path) as (string | number)[] | undefined) ?? [];
  const texts = spec.textPath ? ((ctx.get(spec.textPath) as Record<string, string> | undefined) ?? {}) : null;
  const setText = (name: string, text: string) => {
    if (!spec.textPath || !texts) return;
    const next = { ...texts };
    if (text.trim()) next[name] = text.trim();
    else delete next[name];
    ctx.set(spec.textPath, next);
  };
  const known = spec.source.startsWith("options:")
    ? (options?.[spec.source.slice(8)] ?? []).map((o) => ({ name: String(o.value), value: o.value as string | number, label: o.text ?? (o.label ? t(o.label) : String(o.value)) }))
    : lookups.accounts.map((a) => ({ ...a, value: a.name as string | number }));
  const rows = [
    ...known,
    ...picked.filter((p) => !known.some((k) => k.name === String(p))).map((p) => ({ name: String(p), value: p, label: String(p), missing: true })),
  ];
  return (
    <div className="flex flex-col divide-y divide-[#FFFFFF0F]">
      {rows.map((row) => {
        const on = picked.some((p) => String(p) === row.name);
        const missing = "missing" in row;
        return (
          <FieldRow
            key={row.name}
            className="py-[1vh]"
            label={row.label}
            hint={missing ? t("ADMIN_CHECKLIST_MISSING", row.name) : row.label !== row.name ? row.name : undefined}
            control={
              <div className="flex items-center gap-[1vh]">
                {texts && on && (
                  <TextField className="w-[12vh]" value={texts[row.name] ?? ""} maxLength={spec.textMax ?? 12} placeholder={spec.textPlaceholder ? t(spec.textPlaceholder) : undefined} onCommit={(v) => setText(row.name, v)} />
                )}
                <Switch checked={on} label={row.label} onChange={(next) => ctx.set(spec.path, next ? [...picked, row.value] : picked.filter((x) => String(x) !== row.name))} />
              </div>
            }
          />
        );
      })}
    </div>
  );
}

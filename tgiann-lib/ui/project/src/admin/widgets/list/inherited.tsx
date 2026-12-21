import { memo, useMemo } from "react";
import Badge from "../../fields/Badge";
import Button from "../../fields/Button";
import { ModelImg, sourceImage } from "../../fields/ModelPicker";
import { ItemImg } from "../../fields/Pickers";
import { FaCopy, FaLock } from "../../icons";
import { useAdminSelector, useT } from "../../store";
import { useText } from "../../text";
import { type FieldSpec, type ListInherited, type Rec } from "../../types";
import { getAt, valuesAt } from "../../utils";
import { formatMoney } from "../../../functions/money";

/** Values at a path, lists opened (a path may name a list or one value). */
const flat = (obj: unknown, path: string) => valuesAt(obj, path).flatMap((v) => (Array.isArray(v) ? v : [v]));

export interface InheritedRow {
  row: Rec;
  /** labels of the records it comes from (the first one gave the row) */
  sources: string[];
}

/** Rows the record takes over from referenced records: for each via entry (or the record) each referenced key, each row
 *  whose key is not excluded. The first source wins, every source is listed. */
export function useInherited(spec: ListInherited | undefined, root: Rec): Map<string, InheritedRow> {
  const records = useAdminSelector((s) => (spec ? s.admin.records[spec.file] : undefined));
  const { labelOf } = useText();
  return useMemo(() => {
    const out = new Map<string, InheritedRow>();
    if (!spec || !records) return out;
    const holders = spec.via ? flat(root, spec.via) : [root];
    for (const holder of holders) {
      const excluded = new Set(spec.exclude ? flat(holder, spec.exclude) : []);
      for (const ref of flat(holder, spec.refs)) {
        if (typeof ref !== "string" || !records[ref]) continue;
        const label = labelOf(spec.file, ref);
        for (const row of flat(records[ref], spec.rows)) {
          const key = getAt(row, spec.key);
          if (typeof key !== "string" || excluded.has(key)) continue;
          const had = out.get(key);
          if (!had) out.set(key, { row: row as Rec, sources: [label] });
          else if (!had.sources.includes(label)) had.sources.push(label);
        }
      }
    }
    return out;
  }, [spec, records, root, labelOf]);
}

function valueText(v: unknown, unit?: string): string {
  if (v && typeof v === "object" && "min" in v && "max" in v) return `${(v as Rec).min}-${(v as Rec).max}`;
  if (typeof v === "number" && unit === "$") return formatMoney(v);
  if (typeof v === "number") return `${v.toLocaleString("en-US")}${unit ? ` ${unit}` : ""}`;
  if (typeof v === "string") return v;
  return "";
}

/** A row taken over from a referenced record: read only, values as text, a lock badge and Override (copy it in). */
export const InheritedRowView = memo(function InheritedRowView({ row, sources, rows, badge, onOverride }: InheritedRow & { rows: FieldSpec[]; badge: string; onOverride?: (row: Rec) => void }) {
  const t = useT();
  const { itemLabel } = useText();
  const first = rows.find((r) => r.widget === "item");
  const item = first ? getAt(row, first.path) : undefined;
  // a row without an item is named by its first model or text (a vehicle model)
  const named = first ? undefined : (rows.find((r) => r.widget === "model") ?? rows.find((r) => r.widget === "text"));
  const name = named ? getAt(row, named.path) : undefined;
  return (
    <div className="flex items-center gap-[1vh] rounded-[0.8vh] bg-[#FFFFFF04] px-[1.2vh] py-[0.8vh] shadow-[inset_0_0_0_0.1vh_rgba(255,255,255,0.05)]">
      {typeof item === "string" && <ItemImg item={item} className="size-[3.4vh] opacity-80" />}
      {named?.widget === "model" && typeof name === "string" && <ModelImg model={name} image={named.image ?? sourceImage(named.source)} icon={named.icon} className="opacity-80" />}
      <span className="flex min-w-0 flex-1 flex-col gap-[0.3vh]">
        {typeof item === "string" && <span className="truncate text-[1.4vh] leading-[1.2] text-[#FFFFFFCC]">{itemLabel(item)}</span>}
        {typeof name === "string" && <span className="truncate font-mono text-[1.4vh] leading-[1.2] text-[#FFFFFFCC]">{name}</span>}
        <span className="flex flex-wrap gap-x-[1.2vh] text-[1.2vh] text-[#FFFFFF80]">
          {rows
            .filter((r) => r !== first && r !== named)
            .map((r) => {
              const v = getAt(row, r.path);
              if (typeof v === "boolean") return v && r.label ? <span key={r.path}>{t(r.label)}</span> : null;
              const s = valueText(v, r.widget === "number" ? r.unit : undefined);
              return s ? <span key={r.path}>{r.label ? `${t(r.label)}: ${s}` : s}</span> : null;
            })}
        </span>
      </span>
      <Badge tone="accent" className="gap-[0.5vh]">
        <FaLock className="h-[1vh] w-[1vh]" aria-hidden="true" />
        {t(badge, sources.join(", "))}
      </Badge>
      {onOverride && (
        <span data-tip={t("ADMIN_OVERRIDE_TIP")}>
          <Button variant="ghost" icon={FaCopy} onClick={() => onOverride(JSON.parse(JSON.stringify(row)) as Rec)}>
            {t("ADMIN_OVERRIDE")}
          </Button>
        </span>
      )}
    </div>
  );
});

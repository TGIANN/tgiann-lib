import { type FieldCtx } from "../fieldCtx";
import { useT } from "../store";
import { type FieldSpec } from "../types";
import { cn } from "../utils";

type FactsSpec = Extract<FieldSpec, { widget: "facts" }>;

/** a value as the owner reads it: dates from database time stamps (ms or s), yes / no, plain text */
function shown(value: unknown, format: FactsSpec["rows"][number]["format"], t: (key: string) => string): string {
  if (value === undefined || value === null || value === "") return "-";
  if (format === "date") {
    const n = Number(value);
    if (!Number.isFinite(n) || n <= 0) return String(value);
    return new Date(n < 1e12 ? n * 1000 : n).toLocaleString();
  }
  if (typeof value === "boolean") return t(value ? "ADMIN_YES" : "ADMIN_NO");
  if (Array.isArray(value)) return value.length ? value.join(", ") : "-";
  return String(value);
}

/** Facts of a record shown, never edited (a phone account's e-mail, number, creation date): label left, value right. */
export function FactsW({ spec, ctx }: { spec: FactsSpec; ctx: FieldCtx }) {
  const t = useT();
  return (
    <div className="flex flex-col divide-y divide-[#FFFFFF0F] pb-[0.6vh]">
      {spec.rows.map((row) => (
        <div key={row.path} className="flex items-baseline justify-between gap-[2vh] py-[0.8vh]">
          <span className="shrink-0 text-[1.35vh] text-[#FFFFFF99]">{t(row.label)}</span>
          <span className={cn("min-w-0 select-text truncate text-right text-[1.4vh] text-white", row.mono && "font-mono text-[1.3vh]")}>
            {shown(ctx.get(row.path), row.format, t)}
          </span>
        </div>
      ))}
    </div>
  );
}

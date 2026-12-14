import { type FieldCtx } from "../fieldCtx";
import TextField from "../fields/TextField";
import { useAdminSelector, useT } from "../store";
import { type FieldSpec } from "../types";

/** A plain string (an older file) counts as the same text in every language. */
export function langValues(value: unknown, languages: string[]): Record<string, string> {
  if (typeof value === "string") return Object.fromEntries(languages.map((code) => [code, value]));
  if (value === null || typeof value !== "object") return {};
  const out: Record<string, string> = {};
  for (const [code, text] of Object.entries(value)) if (typeof text === "string") out[code] = text;
  return out;
}

/** One box per language of the script; the server language first. */
export function LangTextW({ spec, ctx }: { spec: Extract<FieldSpec, { widget: "langText" }>; ctx: FieldCtx }) {
  const t = useT();
  const languages = useAdminSelector((s) => s.admin.lookups.languages);
  const server = useAdminSelector((s) => s.admin.lookups.language);
  const ordered = [...languages].sort((a, b) => (a === server ? -1 : b === server ? 1 : a.localeCompare(b)));
  const values = langValues(ctx.get(spec.path), languages);

  const commit = (code: string, raw: string) => {
    const next: Record<string, string> = { ...values, [code]: raw.trim() };
    for (const k of Object.keys(next)) if (!next[k]) delete next[k];
    ctx.set(spec.path, Object.keys(next).length > 0 ? next : undefined);
  };

  return (
    <div className="flex w-full flex-col gap-[0.6vh]">
      {ordered.map((code) => (
        <div key={code} className="flex items-center gap-[0.8vh]">
          <span className="flex h-[4vh] w-[4.4vh] shrink-0 items-center justify-center rounded-[0.6vh] bg-[#FFFFFF0F] font-mono text-[1.2vh] font-semibold uppercase text-[#FFFFFFB2]">{code}</span>
          <TextField
            className="min-w-0 flex-1"
            maxLength={spec.max}
            placeholder={spec.placeholder ? t(spec.placeholder) : undefined}
            value={values[code] ?? ""}
            onCommit={(v) => commit(code, v)}
          />
        </div>
      ))}
    </div>
  );
}

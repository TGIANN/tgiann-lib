import { FaCircleCheck, FaCircleInfo, FaTriangleExclamation } from "react-icons/fa6";
import { type FieldCtx } from "../fieldCtx";
import { useAdminSelector, useT } from "../store";
import { type FieldSpec } from "../types";

type Notice = { text: string; args?: (string | number)[]; tone?: "ok" | "warn" | "info" };

const TONES = {
  ok: { icon: FaCircleCheck, color: "text-[#36FF9F]" },
  warn: { icon: FaTriangleExclamation, color: "text-[#FBBF24]" },
  info: { icon: FaCircleInfo, color: "text-[#FFFFFF80]" },
};

function isNotice(v: unknown): v is Notice {
  return typeof v === "object" && v !== null && typeof (v as { text?: unknown }).text === "string";
}

/** A status line a script tells from a lookup (lookups.custom[lookup][key ?? record key] = { text, args?, tone? }): nothing when absent. */
export function NoticeW({ spec, ctx }: { spec: Extract<FieldSpec, { widget: "notice" }>; ctx: FieldCtx }) {
  const t = useT();
  const value = useAdminSelector((s) => s.admin.lookups.custom[spec.lookup]?.[spec.key ?? ctx.key]);
  if (!isNotice(value)) return null;
  const tone = TONES[value.tone ?? "info"] ?? TONES.info;
  const Icon = tone.icon;
  return (
    <div className={`flex items-start gap-[0.8vh] py-[0.6vh] text-[1.3vh] leading-[1.45] ${tone.color}`}>
      <Icon className="mt-[0.25vh] size-[1.4vh] shrink-0" />
      <p>{t(value.text, ...(value.args ?? []))}</p>
    </div>
  );
}

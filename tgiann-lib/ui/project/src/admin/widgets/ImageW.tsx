import { type FieldCtx } from "../fieldCtx";
import LookupImage from "../fields/LookupImage";
import { useAdminSelector, useT } from "../store";
import { type FieldSpec } from "../types";

/** A large picture of the record from a script lookup (a recorded preview), or a line saying there is none. */
export function ImageW({ spec, ctx }: { spec: Extract<FieldSpec, { widget: "image" }>; ctx: FieldCtx }) {
  const t = useT();
  const has = useAdminSelector((s) => typeof s.admin.lookups.custom[spec.lookup]?.[ctx.key] === "string");
  return (
    <div className="flex items-center gap-[1.6vh] py-[1.2vh]">
      <LookupImage lookup={spec.lookup} recordKey={ctx.key} className="size-[16vh]" />
      {!has && spec.empty && <p className="max-w-[40vh] text-[1.35vh] leading-[1.5] text-[#FFFFFF80]">{t(spec.empty)}</p>}
    </div>
  );
}

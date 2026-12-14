import { type FieldCtx } from "../fieldCtx";
import FieldRow from "../fields/FieldRow";
import Switch from "../fields/Switch";
import { useAdminSelector } from "../store";
import { useText } from "../text";
import { type FieldSpec } from "../types";
import { usePatch } from "../usePatch";
import { getAt, mapAt, sectionOf, compareTr, valuesAt } from "../utils";

/** The other side of a refs list: which records of another file list this one. A refPath with "[]" (lists inside list
 *  entries) can only be switched off here: it is not known which entry to add to. */
export function BackRefsW({ spec, ctx }: { spec: Extract<FieldSpec, { widget: "backrefs" }>; ctx: FieldCtx }) {
  const records = useAdminSelector((s) => s.admin.records[spec.file]) ?? {};
  const { labelOf } = useText();
  const { setSection } = usePatch();
  const keys = Object.keys(records).sort((a, b) => compareTr(labelOf(spec.file, a), labelOf(spec.file, b)));
  return (
    <div className="flex flex-col divide-y divide-[#FFFFFF0F]">
      {keys.map((k) => {
        const on = valuesAt(records[k], spec.refPath).some((v) => Array.isArray(v) && v.includes(ctx.key));
        const nested = spec.refPath.includes("[]");
        const section = sectionOf(spec.refPath).replace("[]", "");
        const toggle = (next: boolean) => {
          const after = mapAt(records[k], spec.refPath, (v) => {
            const list = Array.isArray(v) ? (v as string[]) : [];
            return next ? [...list, ctx.key] : list.filter((x) => x !== ctx.key);
          });
          void setSection(spec.file, k, section, getAt(after, section));
        };
        return (
          <FieldRow
            key={k}
            className="py-[1vh]"
            label={labelOf(spec.file, k)}
            hint={k}
            control={
              <Switch checked={on} disabled={nested && !on} label={labelOf(spec.file, k)} onChange={toggle} />
            }
          />
        );
      })}
    </div>
  );
}

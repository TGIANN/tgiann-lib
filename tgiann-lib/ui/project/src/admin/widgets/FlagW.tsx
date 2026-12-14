import { type FieldCtx } from "../fieldCtx";
import { FaEye, FaEyeSlash } from "../icons";
import { useT } from "../store";
import { type FieldSpec } from "../types";
import { Chip } from "../widgets/Chip";

export function FlagW({ spec, ctx }: { spec: Extract<FieldSpec, { widget: "flag" }>; ctx: FieldCtx }) {
  const t = useT();
  const on = ctx.get(spec.path) === true;
  return (
    <Chip
      active={on}
      tip={spec.tip ? t(spec.tip) : undefined}
      onClick={() => ctx.set(spec.path, on ? undefined : true)}
      icon={on ? <FaEyeSlash className="h-[1.2vh] w-[1.2vh]" /> : <FaEye className="h-[1.2vh] w-[1.2vh]" />}
    >
      {t(spec.label ?? "")}
    </Chip>
  );
}

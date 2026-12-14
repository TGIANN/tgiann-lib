import { type FieldCtx } from "../fieldCtx";
import { ModelPicker, sourceImage } from "../fields/ModelPicker";
import { type FieldSpec } from "../types";

/** One game model (vehicle, prop, ped) picked from the models the admin's game has, or from a game list (source
 *  "peds": the FiveM docs ped models with their pictures), shown with its picture. */
export function ModelW({ spec, ctx }: { spec: Extract<FieldSpec, { widget: "model" }>; ctx: FieldCtx }) {
  return (
    <ModelPicker
      className={ctx.row ? undefined : "w-full"}
      compact={ctx.row}
      value={String(ctx.get(spec.path) ?? "")}
      onChange={(v) => ctx.set(spec.path, v)}
      lookup={spec.lookup}
      source={spec.source}
      image={spec.image ?? sourceImage(spec.source)}
      icon={spec.icon}
    />
  );
}

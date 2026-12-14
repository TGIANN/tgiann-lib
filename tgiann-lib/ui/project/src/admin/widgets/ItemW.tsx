import { type FieldCtx } from "../fieldCtx";
import IconButton from "../fields/IconButton";
import { ItemPicker } from "../fields/Pickers";
import { FaXmark } from "../icons";
import { useT } from "../store";
import { type FieldSpec } from "../types";
import { useItemSuggest } from "./suggest";

/** One item with its picture; suggest puts the record's likely items first in the search. */
export function ItemW({ spec, ctx }: { spec: Extract<FieldSpec, { widget: "item" }>; ctx: FieldCtx }) {
  const t = useT();
  const lead = useItemSuggest(spec.suggest, ctx);
  const value = String(ctx.get(spec.path) ?? "");
  const picker = <ItemPicker className="w-full" value={value} onChange={(v) => ctx.set(spec.path, v)} lead={lead} filter={spec.filter} />;
  if (!spec.clearable || !value) return picker;
  return (
    <div className="flex items-center gap-[0.8vh]">
      {picker}
      <IconButton icon={FaXmark} label={t("ADMIN_REMOVE")} onClick={() => ctx.set(spec.path, undefined)} />
    </div>
  );
}

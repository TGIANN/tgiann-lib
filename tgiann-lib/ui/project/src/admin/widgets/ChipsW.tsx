import { type FieldCtx } from "../fieldCtx";
import { ChipList } from "../fields/Pickers";
import { type FieldSpec } from "../types";
import ListSuggest from "./list/ListSuggest";
import { useItemSuggest, useSuggestNames } from "./suggest";

/** Names picked from a lookup (jobs, businesses, items with pictures); suggest puts the record's likely items first,
 *  and with a title also shows the ones not picked yet above the chips (+ adds one, Add all adds every one). */
export function ChipsW({ spec, ctx }: { spec: Extract<FieldSpec, { widget: "chips" }>; ctx: FieldCtx }) {
  const suggest = spec.source === "items" ? spec.suggest : undefined;
  const lead = useItemSuggest(suggest, ctx);
  const names = useSuggestNames(suggest, ctx);
  const values = (ctx.get(spec.path) as string[] | undefined) ?? [];
  const missing = names.filter((n) => !values.includes(n));
  const onChange = (v: string[]) => ctx.set(spec.path, v);
  return (
    <div className="flex flex-col gap-[1vh]">
      {suggest && <ListSuggest spec={suggest} names={missing} onAdd={(add) => onChange([...values, ...add])} />}
      <ChipList values={values} onChange={onChange} source={spec.source} lead={lead} />
    </div>
  );
}

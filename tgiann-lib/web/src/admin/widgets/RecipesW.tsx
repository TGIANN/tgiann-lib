import { useCallback, useMemo, useRef, useState } from "react";
import { type FieldCtx } from "../fieldCtx";
import Button from "../fields/Button";
import { ConfirmDialog } from "../fields/Dialogs";
import { ItemPickButton } from "../fields/Pickers";
import VirtualList from "../fields/VirtualList";
import { FaPlus, FaTrash } from "../icons";
import { useT } from "../store";
import { useText } from "../text";
import { type FieldSpec } from "../types";
import { compareTr } from "../utils";
import RecipeCard, { type Recipe } from "./recipes/RecipeCard";

/** What is stored: count only above 1, input / extra lists only when they hold something. */
function clean(r: Recipe): Recipe {
  const out: Recipe = { item: r.item };
  if (r.count && r.count > 1) out.count = Math.round(r.count);
  if (r.inputs?.length) out.inputs = r.inputs;
  if (r.extras?.length) out.extras = r.extras;
  return out;
}

/** Crafting recipes, one card per output item (sorted by its label); more than 6 scroll in a virtual list. */
export function RecipesW({ spec, ctx }: { spec: Extract<FieldSpec, { widget: "recipes" }>; ctx: FieldCtx }) {
  const t = useT();
  const { itemLabel } = useText();
  const [clearing, setClearing] = useState(false);
  const list = (ctx.get(spec.path) as Recipe[] | undefined) ?? [];
  const max = spec.max ?? 200;
  // cards keep stable callbacks: they read the latest list from here
  const latest = useRef({ list, ctx });
  latest.current = { list, ctx };
  const setList = useCallback((next: Recipe[]) => latest.current.ctx.set(spec.path, next.map(clean)), [spec.path]);
  const change = useCallback((i: number, r: Recipe) => setList(latest.current.list.map((x, j) => (j === i ? r : x))), [setList]);
  const remove = useCallback((i: number) => setList(latest.current.list.filter((_, j) => j !== i)), [setList]);
  const copy = useCallback(
    (i: number, item: string) => setList([...latest.current.list, { ...(JSON.parse(JSON.stringify(latest.current.list[i])) as Recipe), item }]),
    [setList],
  );
  const outputs = useMemo(() => list.map((r) => r.item), [list]);
  const sorted = useMemo(() => list.map((r, i) => ({ r, i })).sort((a, b) => compareTr(itemLabel(a.r.item), itemLabel(b.r.item))), [list, itemLabel]);
  const card = ({ r, i }: { r: Recipe; i: number }) => <RecipeCard recipe={r} index={i} outputs={outputs} onChange={change} onRemove={remove} onCopy={copy} />;

  return (
    <div className="flex flex-col gap-[1vh] pb-[1vh]">
      {sorted.length > 6 ? (
        <VirtualList className="max-h-[48vh] pr-[0.6vh]" items={sorted} estimateSize={26} gap={1} getItemKey={(x) => x.r.item} renderItem={card} />
      ) : (
        sorted.map((x) => <div key={x.r.item}>{card(x)}</div>)
      )}
      <div className="flex gap-[0.8vh]">
        {list.length < max && (
          <ItemPickButton exclude={outputs} onPick={(item) => setList([...list, { item }])}>
            {(open) => (
              <Button variant="ghost" icon={FaPlus} onClick={open}>
                {t("ADMIN_RECIPE_ADD")}
              </Button>
            )}
          </ItemPickButton>
        )}
        {list.length > 0 && (
          <Button variant="ghost" icon={FaTrash} onClick={() => setClearing(true)}>
            {t("ADMIN_CLEAR_ALL")}
          </Button>
        )}
      </div>
      <ConfirmDialog
        open={clearing}
        message={t("ADMIN_CLEAR_ALL_CONFIRM", list.length)}
        confirmLabel={t("ADMIN_CLEAR_ALL")}
        onCancel={() => setClearing(false)}
        onConfirm={() => {
          setClearing(false);
          setList([]);
        }}
      />
    </div>
  );
}

import { memo, useState, type ReactNode } from "react";
import Button from "../../fields/Button";
import { ConfirmDialog } from "../../fields/Dialogs";
import IconButton from "../../fields/IconButton";
import ItemChip from "../../fields/ItemChip";
import { ItemImg, ItemPickButton } from "../../fields/Pickers";
import { FaArrowDown, FaCopy, FaPlus, FaTrash } from "../../icons";
import { useT } from "../../store";
import { useText } from "../../text";
import { cn } from "../../utils";

export interface Stack {
  item: string;
  count: number;
}

export interface Recipe {
  item: string;
  /** made per craft; stored only when above 1 */
  count?: number;
  inputs?: Stack[];
  extras?: Stack[];
}

interface Props {
  recipe: Recipe;
  index: number;
  /** every output item of the list (a recipe per item) */
  outputs: string[];
  onChange: (index: number, recipe: Recipe) => void;
  onRemove: (index: number) => void;
  onCopy: (index: number, item: string) => void;
}

/** A box of item chips with a title (hint in the tooltip) and an add button. */
function Box({ title, tip, accent, children }: { title: string; tip: string; accent?: boolean; children: ReactNode }) {
  return (
    <div className={cn("flex flex-col gap-[0.8vh] rounded-[0.8vh] p-[1vh]", accent ? "shadow-[inset_0_0_0_0.1vh_var(--green,#36ff9f)]" : "shadow-[inset_0_0_0_0.1vh_rgba(255,255,255,0.08)]")}>
      <span data-tip={tip} className={cn("self-start text-[1.15vh] font-semibold uppercase tracking-[0.08em]", accent ? "text-accent" : "text-[#FFFFFF80]")}>
        {title}
      </span>
      <div className="flex flex-wrap items-center gap-[0.8vh]">{children}</div>
    </div>
  );
}

/** One recipe: what crafting takes (inputs) above, what it gives (the output, its count and extra items) below. */
function RecipeCard({ recipe, index, outputs, onChange, onRemove, onCopy }: Props) {
  const t = useT();
  const { itemLabel } = useText();
  const [confirm, setConfirm] = useState(false);
  const inputs = recipe.inputs ?? [];
  const extras = recipe.extras ?? [];
  const set = (patch: Partial<Recipe>) => onChange(index, { ...recipe, ...patch });
  const setStack = (list: Stack[], key: "inputs" | "extras", i: number, next: Stack | null) =>
    set({ [key]: next ? list.map((x, j) => (j === i ? next : x)) : list.filter((_, j) => j !== i) });
  const addButton = (label: string, exclude: string[], onPick: (item: string) => void) => (
    <ItemPickButton exclude={exclude} onPick={onPick}>
      {(open) => (
        <Button variant="ghost" icon={FaPlus} onClick={open}>
          {label}
        </Button>
      )}
    </ItemPickButton>
  );
  const label = itemLabel(recipe.item);

  return (
    <div className="flex flex-col gap-[0.8vh] rounded-[1vh] bg-[#FFFFFF08] p-[1.2vh]">
      <div className="flex items-center gap-[1vh]">
        <ItemImg item={recipe.item} className="size-[3.6vh]" />
        <span className="flex min-w-0 flex-1 flex-col">
          <span className="truncate text-[1.5vh] font-semibold leading-[1.25] text-white">{label}</span>
          <span className="truncate font-mono text-[1.15vh] leading-[1.25] text-[#FFFFFF73]">{recipe.item}</span>
        </span>
        <ItemPickButton exclude={outputs} onPick={(item) => onCopy(index, item)}>
          {(open) => <IconButton icon={FaCopy} label={t("ADMIN_RECIPE_COPY")} onClick={open} />}
        </ItemPickButton>
        <IconButton icon={FaTrash} tone="danger" label={t("ADMIN_RECIPE_REMOVE")} onClick={() => setConfirm(true)} />
      </div>
      <Box title={t("ADMIN_RECIPE_INPUTS")} tip={t("ADMIN_RECIPE_INPUTS_TIP")}>
        {inputs.length === 0 && <span className="text-[1.25vh] text-[#FFFFFF80]">{t("ADMIN_RECIPE_NO_INPUTS")}</span>}
        {inputs.map((s, i) => (
          <ItemChip
            key={s.item}
            item={s.item}
            count={s.count}
            exclude={inputs.map((x) => x.item)}
            onCount={(count) => setStack(inputs, "inputs", i, { ...s, count })}
            onChange={(item) => setStack(inputs, "inputs", i, { ...s, item })}
            onRemove={() => setStack(inputs, "inputs", i, null)}
          />
        ))}
        {addButton(t("ADMIN_RECIPE_ADD_INPUT"), inputs.map((x) => x.item), (item) => set({ inputs: [...inputs, { item, count: 1 }] }))}
      </Box>
      <FaArrowDown className="h-[1.3vh] w-[1.3vh] self-center text-[#FFFFFF59]" aria-hidden="true" />
      <Box title={t("ADMIN_RECIPE_OUTPUTS")} tip={t("ADMIN_RECIPE_OUTPUTS_TIP")} accent>
        <ItemChip
          accent
          item={recipe.item}
          count={recipe.count ?? 1}
          exclude={outputs}
          changeTip={t("ADMIN_RECIPE_CHANGE_OUTPUT")}
          onCount={(count) => set({ count: count > 1 ? count : undefined })}
          onChange={(item) => set({ item })}
        />
        {extras.map((s, i) => (
          <ItemChip
            key={s.item}
            item={s.item}
            count={s.count}
            exclude={[recipe.item, ...extras.map((x) => x.item)]}
            onCount={(count) => setStack(extras, "extras", i, { ...s, count })}
            onChange={(item) => setStack(extras, "extras", i, { ...s, item })}
            onRemove={() => setStack(extras, "extras", i, null)}
          />
        ))}
        {addButton(t("ADMIN_RECIPE_ADD_EXTRA"), [recipe.item, ...extras.map((x) => x.item)], (item) => set({ extras: [...extras, { item, count: 1 }] }))}
      </Box>
      <ConfirmDialog
        open={confirm}
        message={t("ADMIN_RECIPE_REMOVE_CONFIRM", label)}
        confirmLabel={t("ADMIN_RECIPE_REMOVE")}
        onCancel={() => setConfirm(false)}
        onConfirm={() => {
          setConfirm(false);
          onRemove(index);
        }}
      />
    </div>
  );
}

export default memo(RecipeCard);

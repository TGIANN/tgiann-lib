import { memo, useState } from "react";
import { FaPen, FaTrash } from "../icons";
import { useT } from "../store";
import { useText } from "../text";
import { cn } from "../utils";
import { ConfirmDialog } from "./Dialogs";
import IconButton from "./IconButton";
import NumberField from "./NumberField";
import { ItemImg, ItemPickButton } from "./Pickers";

interface Props {
  item: string;
  count: number;
  onCount: (count: number) => void;
  /** a pencil that picks another item (the count stays) */
  onChange?: (item: string) => void;
  /** items the change search hides */
  exclude?: string[];
  changeTip?: string;
  /** a bin that asks first */
  onRemove?: () => void;
  accent?: boolean;
}

/** An item with its picture, label and name, a count stepper (min 1), change and remove. */
function ItemChip({ item, count, onCount, onChange, exclude, changeTip, onRemove, accent }: Props) {
  const t = useT();
  const { itemLabel } = useText();
  const [confirm, setConfirm] = useState(false);
  return (
    <div className={cn("flex items-center gap-[0.8vh] rounded-[0.8vh] bg-[#FFFFFF0A] py-[0.5vh] pl-[0.6vh] pr-[0.5vh]", accent && "shadow-[inset_0_0_0_0.1vh_var(--green,#36ff9f)]")}>
      <ItemImg item={item} className="size-[3.4vh]" />
      <span className="flex min-w-0 max-w-[18vh] flex-col">
        <span className="truncate text-[1.35vh] leading-[1.3] text-white">{itemLabel(item)}</span>
        <span className="truncate font-mono text-[1.1vh] leading-[1.3] text-[#FFFFFF73]">{item}</span>
      </span>
      <NumberField className="h-[3.6vh] w-[12vh]" value={count} min={1} step={1} decimals={0} onCommit={onCount} />
      {onChange && (
        <ItemPickButton exclude={[item, ...(exclude ?? [])]} onPick={onChange}>
          {(open) => <IconButton icon={FaPen} label={changeTip ?? t("ADMIN_CHANGE_ITEM")} onClick={open} className="size-[3.6vh]" />}
        </ItemPickButton>
      )}
      {onRemove && (
        <>
          <IconButton icon={FaTrash} tone="danger" label={t("ADMIN_REMOVE")} onClick={() => setConfirm(true)} className="size-[3.6vh]" />
          <ConfirmDialog
            open={confirm}
            message={t("ADMIN_REMOVE_CONFIRM", itemLabel(item))}
            confirmLabel={t("ADMIN_REMOVE")}
            onCancel={() => setConfirm(false)}
            onConfirm={() => {
              setConfirm(false);
              onRemove();
            }}
          />
        </>
      )}
    </div>
  );
}

export default memo(ItemChip);

import { memo, useMemo } from "react";
import { FieldControl } from "../../Field";
import { type FieldCtx } from "../../fieldCtx";
import Badge from "../../fields/Badge";
import IconButton from "../../fields/IconButton";
import { ItemImg, ItemPicker } from "../../fields/Pickers";
import { FaChevronRight, FaCircleInfo, FaClone, FaTrash } from "../../icons";
import { chipShown } from "../../RecordList";
import { useAdminSelector, useT } from "../../store";
import { useText } from "../../text";
import { type ChipSpec, type FieldSpec, type Rec, type Text } from "../../types";
import { getAt, setAt } from "../../utils";

const NO_CHIPS: ChipSpec[] = [];

interface Props {
  row: Rec;
  index: number;
  /** row fields (a unique select already narrowed to the free values) */
  rows: FieldSpec[];
  file: string;
  recordKey: string;
  root: Rec;
  /** absolute path of the list in the record */
  base: string;
  rowLabel?: string;
  /** shown in the title of a summary row and in the remove confirm */
  title: string;
  rowSub?: Text;
  rowChips?: ChipSpec[];
  /** grey badge: this row replaces rows taken over from referenced records */
  overrides?: string;
  setRow: (index: number, row: Rec) => void;
  /** absent: the row cannot be removed (a fixed list) */
  onRemove?: (index: number) => void;
  onDuplicate?: (index: number) => void;
  /** summary row: a click opens the row's sub editor */
  onOpen?: (index: number) => void;
}

/** One list row: a single line of controls, an item row (item picker, controls under it) or a summary row that opens
 *  a sub editor. Memoised so a long list only renders the rows that changed. */
function ListRow({ row, index, rows, file, recordKey, root, base, rowLabel, title, rowSub, rowChips, overrides, setRow, onRemove, onDuplicate, onOpen }: Props) {
  const t = useT();
  const { text, usedBy } = useText();
  const custom = useAdminSelector((s) => s.admin.lookups.custom);
  const ctx = useMemo<FieldCtx>(
    () => ({ file, key: recordKey, record: row, root, base: `${base}.${index + 1}`, row: true, get: (path) => getAt(row, path), set: (path, value) => setRow(index, setAt(row, path, value)) }),
    [file, recordKey, row, root, base, index, setRow],
  );
  const first = rows.find((r) => r.widget === "item");
  const label = rowLabel ? <span className="shrink-0 text-[1.35vh] font-medium text-[#FFFFFFB2]">{t(rowLabel, String(index + 1))}</span> : null;
  const badge = overrides ? <Badge>{overrides}</Badge> : null;
  const actions = (
    <>
      {onDuplicate && <IconButton icon={FaClone} label={t("ADMIN_DUPLICATE_ROW")} onClick={() => onDuplicate(index)} />}
      {onRemove && <IconButton icon={FaTrash} tone="danger" label={t("ADMIN_REMOVE")} onClick={() => onRemove(index)} />}
    </>
  );

  if (onOpen) {
    const item = first ? getAt(row, first.path) : undefined;
    const sub = rowSub ? text(rowSub, row, recordKey) : "";
    return (
      <div className="flex items-center gap-[1vh] rounded-[0.8vh] bg-[#FFFFFF08] px-[1.2vh] py-[0.8vh] transition-[background-color] duration-150 ease-out hover:bg-[#FFFFFF0F]">
        <button type="button" onClick={() => onOpen(index)} className="flex min-w-0 flex-1 cursor-pointer items-center gap-[1.2vh] text-left">
          {typeof item === "string" && item !== "" && <ItemImg item={item} className="size-[3.6vh]" />}
          <span className="flex min-w-0 flex-1 flex-col gap-[0.3vh]">
            <span className="truncate text-[1.45vh] font-semibold leading-[1.2] text-white">{title}</span>
            {sub && <span className="truncate text-[1.25vh] leading-[1.2] text-[#FFFFFF80]">{sub}</span>}
          </span>
          <span className="flex shrink-0 items-center gap-[0.5vh]">
            {badge}
            {(rowChips ?? NO_CHIPS)
              .filter((c) => chipShown(c, row, recordKey, usedBy, custom))
              .map((c, i) => (
                <Badge key={i} tone={c.tone}>
                  {text(c.text, row, recordKey)}
                </Badge>
              ))}
          </span>
          <FaChevronRight className="h-[1.2vh] w-[1.2vh] text-[#FFFFFF4D]" aria-hidden="true" />
        </button>
        {actions}
      </div>
    );
  }

  const controls = rows
    .filter((r) => r !== first)
    .map((r) =>
      // a labelled row control names itself (several numbers or switches in one row)
      r.label ? (
        <label key={r.path + r.widget} className="flex flex-col gap-[0.4vh]">
          <span className="flex items-center gap-[0.5vh] text-[1.15vh] font-medium text-[#FFFFFF80]">
            {t(r.label)}
            {/* what the value does: a row has no room for the hint line */}
            {r.hint && (
              <span data-tip={t(r.hint)} className="flex cursor-help">
                <FaCircleInfo className="h-[1.1vh] w-[1.1vh] text-[#FFFFFF59]" aria-hidden="true" />
              </span>
            )}
          </span>
          <FieldControl spec={r} ctx={ctx} />
        </label>
      ) : (
        <FieldControl key={r.path + r.widget} spec={r} ctx={ctx} />
      ),
    );
  if (!first) {
    return (
      <div className="flex items-center gap-[1.2vh] rounded-[0.8vh] bg-[#FFFFFF08] px-[1.2vh] py-[0.8vh]">
        {label && <span className="w-[8vh] shrink-0">{label}</span>}
        <div className="flex min-w-0 flex-1 flex-wrap items-end gap-[0.8vh]">{controls}</div>
        {badge}
        {actions}
      </div>
    );
  }
  return (
    <div className="flex flex-col gap-[1vh] rounded-[0.8vh] bg-[#FFFFFF08] p-[1vh]">
      <div className="flex items-center gap-[1vh]">
        {label}
        <ItemPicker className="flex-1" value={String(getAt(row, first.path) ?? "")} onChange={(item) => ctx.set(first.path, item)} />
        {badge}
        {actions}
      </div>
      {controls.length > 0 && <div className="flex flex-wrap items-center gap-[0.8vh]">{controls}</div>}
    </div>
  );
}

export default memo(ListRow);

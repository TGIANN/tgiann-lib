import { Reorder } from "framer-motion";
import { useCallback, useEffect, useMemo, useState } from "react";
import { type FieldCtx } from "../fieldCtx";
import IconButton from "../fields/IconButton";
import SearchDropdown from "../fields/SearchDropdown";
import VirtualList from "../fields/VirtualList";
import { FaGripVertical, FaTrash } from "../icons";
import { useT } from "../store";
import { type FieldSpec } from "../types";
import { cn } from "../utils";
import { useOptions } from "./options";

/** Several values of a select source (game controls, keys): a search to add, the picked ones in the order picked. */
export function PicksW({ spec, ctx }: { spec: Extract<FieldSpec, { widget: "picks" }>; ctx: FieldCtx }) {
  const t = useT();
  const options = useOptions(spec);
  const list = (ctx.get(spec.path) as unknown[] | undefined) ?? [];
  const allowCustom = useCallback((typed: string) => typed.replace(/[^\w.:-]/g, "") || null, []);
  const max = spec.max ?? 50;
  const picked = useMemo(() => list.map(String), [list]);
  const labels = useMemo(() => new Map(options.map((o) => [o.value, o.label])), [options]);
  const rows = picked.map((value, i) => ({ value, i }));
  // while dragging the order is local; it is saved once the row is let go
  const [order, setOrder] = useState(picked);
  const pickedKey = picked.join("|");
  // eslint-disable-next-line react-hooks/exhaustive-deps -- the text key: an absent value is a new [] every render
  useEffect(() => setOrder(picked), [pickedKey]);
  const raw = useMemo(() => new Map(list.map((v) => [String(v), v])), [list]);
  const saveOrder = () => {
    if (order.join("|") !== pickedKey) ctx.set(spec.path, order.map((v) => raw.get(v) ?? v));
  };
  const remove = (i: number) => ctx.set(spec.path, list.filter((_, j) => j !== i));
  return (
    <div className="flex flex-col gap-[1vh] pb-[1vh]">
      {list.length < max && (
        <SearchDropdown
          className="w-full"
          options={options}
          exclude={picked}
          onSelect={(v) => ctx.set(spec.path, [...list, options.find((o) => o.value === v)?.raw ?? v])}
          placeholder={t("ADMIN_REFS_ADD")}
          emptyText={t("ADMIN_PICK_EMPTY")}
          allowCustom={spec.custom ? allowCustom : undefined}
          customLabel={spec.custom ? (v) => t("ADMIN_PICK_CUSTOM", v) : undefined}
        />
      )}
      {spec.sortable ? (
        <Reorder.Group as="div" axis="y" values={order} onReorder={setOrder} className="flex flex-col gap-[0.5vh] rounded-[0.8vh] bg-[#00000033] p-[0.5vh]">
          {order.length === 0 && <p className="px-[1vh] py-[1.2vh] text-[1.3vh] text-[#FFFFFF80]">{t("ADMIN_LIST_EMPTY")}</p>}
          {order.map((value, i) => (
            <Reorder.Item
              as="div"
              key={value}
              value={value}
              onDragEnd={saveOrder}
              className="flex h-[4.4vh] cursor-grab touch-none select-none items-center gap-[1vh] rounded-[0.6vh] bg-[#1c1c1c] px-[1vh] active:cursor-grabbing"
              whileDrag={{ scale: 1.02, boxShadow: "0 1.2vh 3vh rgba(0,0,0,0.5), inset 0 0 0 0.1vh rgba(54,255,159,0.6)" }}
            >
              <FaGripVertical className="h-[1.4vh] w-[1.4vh] shrink-0 text-[#FFFFFF59]" aria-hidden="true" />
              {spec.numbered && <span className="w-[2.4vh] shrink-0 text-center font-mono text-[1.25vh] text-[#FFFFFF73]">{i + 1}</span>}
              <span className="min-w-0 flex-1 truncate text-[1.4vh] text-white">{labels.get(value) ?? value}</span>
              <IconButton icon={FaTrash} tone="danger" label={t("ADMIN_REMOVE")} onClick={() => remove(picked.indexOf(value))} />
            </Reorder.Item>
          ))}
        </Reorder.Group>
      ) : (
      <VirtualList
        className={cn("rounded-[0.8vh] bg-[#00000033] p-[0.5vh]", rows.length > 8 ? "h-[40vh]" : "")}
        items={rows}
        estimateSize={4.4}
        getItemKey={(row) => `${row.i}-${row.value}`}
        empty={<p className="px-[1vh] py-[1.2vh] text-[1.3vh] text-[#FFFFFF80]">{t("ADMIN_LIST_EMPTY")}</p>}
        renderItem={(row) => (
          <div className="flex h-[4.4vh] items-center gap-[1vh] rounded-[0.6vh] px-[1vh] transition-[background-color] duration-150 ease-out hover:bg-[#FFFFFF0D]">
            {spec.numbered && <span className="w-[2.4vh] shrink-0 text-center font-mono text-[1.25vh] text-[#FFFFFF73]">{row.i + 1}</span>}
            <span className="min-w-0 flex-1 truncate text-[1.4vh] text-white">{labels.get(row.value) ?? row.value}</span>
            <IconButton icon={FaTrash} tone="danger" label={t("ADMIN_REMOVE")} onClick={() => remove(row.i)} />
          </div>
        )}
      />
      )}
    </div>
  );
}

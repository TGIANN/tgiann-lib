import { memo, useState } from "react";
import { Reorder } from "framer-motion";
import Button from "./fields/Button";
import { FaGripVertical } from "./icons";
import { useAdminSelector, useT } from "./store";
import { useText } from "./text";
import type { TabSpec } from "./types";
import { usePatch } from "./usePatch";
import { getAt } from "./utils";

/** Records in their list order (list.order path: smaller first, unset last, then by name). */
export function orderedKeys(records: Record<string, unknown>, path: string, labelOf: (key: string) => string): string[] {
  const at = (key: string) => {
    const v = getAt(records[key] as Record<string, unknown>, path);
    return typeof v === "number" ? v : Number.POSITIVE_INFINITY;
  };
  return Object.keys(records).sort((a, b) => at(a) - at(b) || labelOf(a).localeCompare(labelOf(b), "tr") || a.localeCompare(b));
}

/** Drag the records into the order the game shows them; Save writes 1..n at the order path of the ones that moved. */
function ReorderBody({ tab, onDone }: { tab: TabSpec; onDone: () => void }) {
  const t = useT();
  const { labelOf, text } = useText();
  const { send } = usePatch();
  const path = tab.list!.order!.path;
  const records = useAdminSelector((s) => s.admin.records[tab.file]) ?? {};
  const [keys, setKeys] = useState(() => orderedKeys(records, path, (k) => labelOf(tab.file, k)));
  const [busy, setBusy] = useState(false);

  const save = async () => {
    setBusy(true);
    // one write per record that moved (the section is the order path)
    for (let i = 0; i < keys.length; i++) {
      const key = keys[i];
      if (getAt(records[key], path) === i + 1) continue;
      const ok = await send({ file: tab.file, action: "set", key, section: path, value: i + 1 });
      if (!ok) break;
    }
    setBusy(false);
    onDone();
  };

  return (
    <>
      <span className="flex flex-col gap-[0.6vh]">
        <span className="text-[1.9vh] font-semibold leading-[1.2] text-white">{t("ADMIN_ORDER_TITLE")}</span>
        <span className="text-[1.35vh] leading-[1.4] text-[#FFFFFF99]">{t(tab.list?.order?.hint ?? "ADMIN_ORDER_DESC")}</span>
      </span>
      <Reorder.Group as="div" axis="y" values={keys} onReorder={setKeys} layoutScroll className="flex max-h-[56vh] flex-col gap-[0.6vh] overflow-y-auto pr-[0.4vh]">
        {keys.map((key, i) => {
          const sub = (tab.list?.sub ?? []).map((s) => text(s, records[key], key)).filter(Boolean).join(" | ");
          return (
            <Reorder.Item
              as="div"
              key={key}
              value={key}
              className="flex cursor-grab touch-none select-none items-center gap-[1.2vh] rounded-[0.8vh] bg-[#1c1c1c] px-[1.2vh] py-[0.9vh] shadow-[inset_0_0_0_0.1vh_rgba(255,255,255,0.06)] active:cursor-grabbing"
              whileDrag={{ scale: 1.02, boxShadow: "0 1.2vh 3vh rgba(0,0,0,0.5), inset 0 0 0 0.1vh rgba(54,255,159,0.6)" }}
            >
              <span className="w-[2.6vh] shrink-0 text-center font-mono text-[1.3vh] font-semibold text-[#FFFFFF66]">{i + 1}</span>
              <span className="flex min-w-0 flex-1 flex-col gap-[0.2vh]">
                <span className="truncate text-[1.45vh] font-semibold text-white">{labelOf(tab.file, key)}</span>
                {sub && <span className="truncate text-[1.2vh] text-[#FFFFFF80]">{sub}</span>}
              </span>
              <FaGripVertical className="h-[1.5vh] w-[1.5vh] shrink-0 text-[#FFFFFF59]" aria-hidden="true" />
            </Reorder.Item>
          );
        })}
      </Reorder.Group>
      <div className="flex justify-end gap-[1vh]">
        <Button variant="ghost" onClick={onDone}>
          {t("ADMIN_CANCEL")}
        </Button>
        <Button variant="primary" disabled={busy} onClick={() => void save()}>
          {t("ADMIN_ORDER_SAVE")}
        </Button>
      </div>
    </>
  );
}

export default memo(ReorderBody);

import { memo, useState, type Dispatch, type SetStateAction } from "react";
import { adminApi } from "./api";
import { iconOf } from "./icons";
import { pushToast, useAdminDispatch, useT } from "./store";
import type { TabSpec } from "./types";
import Button from "./fields/Button";

interface Props {
  tab: TabSpec;
  /** records the list shows now (search and filter applied) */
  keys: string[];
  ticked: Set<string>;
  setTicked: Dispatch<SetStateAction<Set<string>>>;
}

/** Count of ticked records, tick all shown / clear, and the script action that runs on them. */
function BulkBar({ tab, keys, ticked, setTicked }: Props) {
  const t = useT();
  const dispatch = useAdminDispatch();
  const [busy, setBusy] = useState(false);
  const bulk = tab.list!.bulk!;
  const allShown = keys.length > 0 && keys.every((k) => ticked.has(k));

  const run = async () => {
    setBusy(true);
    const res = await adminApi.action({ action: bulk.action, file: tab.file, keys: [...ticked], hide: bulk.hide });
    setBusy(false);
    if (res?.ok) setTicked(new Set());
    const msg = res?.msgKey ?? (res?.ok ? undefined : res?.errKey);
    if (msg) dispatch(pushToast(t(msg, ...(res?.msgArgs ?? [])), res?.ok ? "info" : "error"));
  };

  const link = "cursor-pointer text-[1.25vh] font-medium text-[#FFFFFFB2] transition-[color] duration-150 hover:text-white";
  return (
    <div className="flex flex-col gap-[0.8vh]">
      <div className="flex items-center gap-[1.2vh]">
        <span className="text-[1.2vh] font-semibold uppercase tracking-[0.08em] text-[#FFFFFF59]">{t("ADMIN_LIST_COUNT", keys.length)}</span>
        <span className="flex-1" />
        <button
          type="button"
          className={link}
          onClick={() =>
            setTicked((old) => {
              const next = new Set(old);
              for (const k of keys) {
                if (allShown) next.delete(k);
                else next.add(k);
              }
              return next;
            })
          }
        >
          {t(allShown ? "ADMIN_BULK_UNTICK_SHOWN" : "ADMIN_BULK_TICK_SHOWN")}
        </button>
        {ticked.size > 0 && (
          <button type="button" className={link} onClick={() => setTicked(new Set())}>
            {t("ADMIN_BULK_CLEAR")}
          </button>
        )}
      </div>
      {ticked.size > 0 && (
        <div className="flex items-center gap-[1.2vh] rounded-[0.9vh] bg-[#181818] px-[1.4vh] py-[1vh] shadow-[0_0_0_0.1vh_rgba(255,255,255,0.06)]">
          <span className="flex min-w-0 flex-1 flex-col gap-[0.3vh]">
            <span className="text-[1.4vh] font-semibold text-white">{t("ADMIN_BULK_TICKED", ticked.size)}</span>
            {bulk.hint && <span className="text-[1.2vh] leading-[1.3] text-[#FFFFFF80]">{t(bulk.hint)}</span>}
          </span>
          <Button variant="primary" icon={bulk.icon ? iconOf(bulk.icon) : undefined} disabled={busy} onClick={() => void run()}>
            {t(bulk.button)}
          </Button>
        </div>
      )}
    </div>
  );
}

export default memo(BulkBar);

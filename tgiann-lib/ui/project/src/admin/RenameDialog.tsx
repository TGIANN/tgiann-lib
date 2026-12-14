import { useState } from "react";
import { useAdminSelector, useT } from "./store";
import { luaPatternToRegExp, type TabSpec } from "./types";
import { usePatch } from "./usePatch";
import { cn } from "./utils";
import Button from "./fields/Button";

const DEFAULT_PATTERN = "^[a-z0-9_]+$";

/** A new key for the record; the server moves it and re-points every reference (a refusal shows as a toast). */
export default function RenameBody({ tab, recordKey, onDone }: { tab: TabSpec; recordKey: string; onDone: () => void }) {
  const t = useT();
  const spec = useAdminSelector((s) => s.admin.schema?.files[tab.file]);
  const records = useAdminSelector((s) => s.admin.records[tab.file]) ?? {};
  const { send } = usePatch();
  const [key, setKey] = useState(recordKey);
  const pattern = spec?.keyPattern ?? DEFAULT_PATTERN;
  const keyRe = luaPatternToRegExp(pattern);
  const same = key === recordKey;
  const error = !key || same ? null : !keyRe.test(key) ? t("ADMIN_KEY_INVALID") : records[key] ? t("ADMIN_KEY_TAKEN") : null;
  const ready = !!key && !same && !error;

  const rename = () => {
    if (!ready) return;
    onDone();
    void send({ file: tab.file, action: "rename", key: recordKey, value: key });
  };

  return (
    <>
      <div className="flex flex-col gap-[0.8vh]">
        <span className="text-[1.9vh] font-semibold leading-[1.2] text-white">{t("ADMIN_RENAME_TITLE")}</span>
        <p className="text-[1.35vh] leading-[1.5] text-[#FFFFFF99]">{t("ADMIN_RENAME_DESC")}</p>
      </div>
      <label className="flex flex-col gap-[0.6vh]">
        <span className="text-[1.3vh] font-semibold text-[#FFFFFFCC]">{t("ADMIN_KEY")}</span>
        <input
          autoFocus
          className="h-[4.2vh] w-full rounded-[0.6vh] border border-[#FFFFFF14] bg-[#1c1c1c] px-[1.2vh] font-mono text-[1.45vh] text-white placeholder:text-[#FFFFFF4D]"
          value={key}
          maxLength={spec?.keyMax ?? 30}
          placeholder={recordKey}
          onChange={(e) => setKey(pattern === DEFAULT_PATTERN ? e.target.value.toLowerCase().replace(/\s/g, "_") : e.target.value)}
          onKeyDown={(e) => e.key === "Enter" && rename()}
        />
        {(error || same) && <span className={cn("text-[1.25vh]", error ? "text-[#F87171]" : "text-[#FFFFFF73]")}>{error ?? t("ADMIN_RENAME_SAME")}</span>}
      </label>
      {tab.rename?.hint && <p className="text-[1.3vh] leading-[1.45] text-[#FFFFFF99]">{t(tab.rename.hint)}</p>}
      <div className="flex justify-end gap-[0.8vh] pt-[0.4vh]">
        <Button onClick={onDone}>{t("ADMIN_CANCEL")}</Button>
        <Button variant="primary" disabled={!ready} onClick={rename}>
          {t("ADMIN_RENAME")}
        </Button>
      </div>
    </>
  );
}

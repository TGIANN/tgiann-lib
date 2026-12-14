import { useMemo, useRef, useState } from "react";
import { FaCheck, FaCopy } from "./icons";
import { useT } from "./store";
import type { Rec } from "./types";
import { stripEmpty } from "./utils";
import Button from "./fields/Button";

/** One record as JSON ({ key: record }) to copy, or many (records = { key: record }, the list's Export); the script's Import adds them back on any server. */
export default function ExportBody({ label, recordKey, record, records, value, onDone }: { label: string; recordKey?: string; record?: Rec; records?: Record<string, Rec>; value?: unknown; onDone: () => void }) {
  const t = useT();
  const box = useRef<HTMLTextAreaElement>(null);
  const [copied, setCopied] = useState(false);
  // value: one field's value as it is (a json field's Export)
  const text = useMemo(() => JSON.stringify(value !== undefined ? stripEmpty(value) : records ? stripEmpty(records) : { [recordKey ?? ""]: stripEmpty(record) }, null, 2), [recordKey, record, records, value]);

  const copy = () => {
    // the game CEF has no clipboard API: focus and select the box, then copy it (inside this click)
    const el = box.current;
    if (!el) return;
    el.focus();
    el.select();
    if (document.execCommand("copy")) setCopied(true);
  };

  return (
    <>
      <div className="flex flex-col gap-[0.8vh]">
        <span className="text-[1.9vh] font-semibold leading-[1.2] text-white">{records ? t("ADMIN_EXPORT_ALL_TITLE", Object.keys(records).length) : t("ADMIN_EXPORT_TITLE", label)}</span>
        <p className="text-[1.35vh] leading-[1.5] text-[#FFFFFF99]">{t("ADMIN_EXPORT_DESC")}</p>
      </div>
      <textarea
        ref={box}
        readOnly
        value={text}
        spellCheck={false}
        onFocus={(e) => e.target.select()}
        className="h-[40vh] w-full resize-none rounded-[0.6vh] border border-[#FFFFFF14] bg-[#1c1c1c] p-[1.2vh] font-mono text-[1.25vh] leading-[1.45] text-white"
      />
      <div className="flex justify-end gap-[0.8vh]">
        <Button onClick={onDone}>{t("ADMIN_CLOSE")}</Button>
        <Button variant="primary" icon={copied ? FaCheck : FaCopy} onClick={copy}>
          {t(copied ? "ADMIN_COPIED" : "ADMIN_COPY")}
        </Button>
      </div>
    </>
  );
}

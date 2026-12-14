import { useState } from "react";
import ExportBody from "../ExportDialog";
import { type FieldCtx } from "../fieldCtx";
import Button from "../fields/Button";
import { Modal } from "../fields/Dialogs";
import { FaFileExport, FaFileImport } from "../icons";
import { useT } from "../store";
import { type FieldSpec, type Rec } from "../types";

function parseJson(text: string): unknown {
  try {
    return JSON.parse(text);
  } catch {
    return undefined;
  }
}

/** A pasted JSON value of the field's kind: a list for a list field (rows pasted without the [ ] are wrapped, so
 *  copied debug lines work), an object otherwise; anything else is refused under the box. An object pasted on a
 *  list field would be saved as an empty list. */
function ImportJson({ title, list, onImport, onDone }: { title: string; list: boolean; onImport: (value: Rec | unknown[]) => void; onDone: () => void }) {
  const t = useT();
  const [text, setText] = useState("");
  const [error, setError] = useState(false);
  const run = () => {
    const trimmed = text.trim();
    let parsed = parseJson(trimmed);
    if (list && !Array.isArray(parsed) && trimmed.startsWith("{")) parsed = parseJson(`[${trimmed.replace(/,$/, "")}]`);
    if (!parsed || typeof parsed !== "object" || Array.isArray(parsed) !== list) return setError(true);
    onImport(parsed as Rec | unknown[]);
    onDone();
  };
  return (
    <>
      <div className="flex flex-col gap-[0.8vh]">
        <span className="text-[1.9vh] font-semibold leading-[1.2] text-white">{t("ADMIN_IMPORT_JSON_TITLE", title)}</span>
        <p className="text-[1.35vh] leading-[1.5] text-[#FFFFFF99]">{t(list ? "ADMIN_IMPORT_JSON_LIST_DESC" : "ADMIN_IMPORT_JSON_DESC")}</p>
      </div>
      <textarea
        autoFocus
        value={text}
        spellCheck={false}
        placeholder={t("ADMIN_IMPORT_JSON_PLACEHOLDER")}
        onChange={(e) => {
          setText(e.target.value);
          setError(false);
        }}
        onKeyDown={(e) => {
          // Esc closes the dialog; every other key stays in the box
          if (e.key !== "Escape") e.stopPropagation();
        }}
        className="h-[34vh] w-full resize-none rounded-[0.6vh] border border-[#FFFFFF14] bg-[#1c1c1c] p-[1.2vh] font-mono text-[1.3vh] leading-[1.45] text-white placeholder:text-[#FFFFFF4D]"
      />
      {error && <p className="text-[1.3vh] leading-[1.4] text-[#F87171]">{t(list ? "ADMIN_IMPORT_INVALID_LIST" : "ADMIN_IMPORT_INVALID")}</p>}
      <div className="flex justify-end gap-[0.8vh]">
        <Button onClick={onDone}>{t("ADMIN_CANCEL")}</Button>
        <Button variant="primary" disabled={!text.trim()} onClick={run}>
          {t("ADMIN_IMPORT")}
        </Button>
      </div>
    </>
  );
}

/** Export / Import of one value as JSON (a board's style to move between records or servers). */
export function JsonW({ spec, ctx }: { spec: Extract<FieldSpec, { widget: "json" }>; ctx: FieldCtx }) {
  const t = useT();
  const [open, setOpen] = useState<"export" | "import" | null>(null);
  const close = () => setOpen(null);
  const value = ctx.get(spec.path);
  const list = spec.list === true;
  const title = t(spec.title ?? spec.label ?? "ADMIN_EXPORT");
  return (
    <div className={ctx.row ? "flex items-center gap-[0.8vh]" : "flex items-center gap-[0.8vh] pb-[1vh]"}>
      <Button variant="ghost" icon={FaFileExport} disabled={value === undefined} onClick={() => setOpen("export")}>
        {t("ADMIN_EXPORT")}
      </Button>
      <Button variant="ghost" icon={FaFileImport} onClick={() => setOpen("import")}>
        {t("ADMIN_IMPORT")}
      </Button>
      <Modal open={open === "export"} onClose={close} width="76vh">
        <ExportBody label={title} value={value ?? (list ? [] : {})} onDone={close} />
      </Modal>
      <Modal open={open === "import"} onClose={close} width="76vh">
        <ImportJson
          title={title}
          list={list}
          onImport={(parsed) => ctx.set(spec.path, Array.isArray(parsed) ? parsed : { ...((value as Rec | undefined) ?? {}), ...parsed })}
          onDone={close}
        />
      </Modal>
    </div>
  );
}

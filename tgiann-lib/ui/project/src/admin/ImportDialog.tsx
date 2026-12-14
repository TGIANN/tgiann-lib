import { useState } from "react";
import { adminApi } from "./api";
import { pushToast, useAdminDispatch, useT } from "./store";
import type { Rec, TabSpec } from "./types";
import { getAt, setAt } from "./utils";
import { Field } from "./Field";
import type { FieldCtx } from "./fieldCtx";
import Button from "./fields/Button";
import ConflictChoice, { type DuplicateMode } from "./import/ConflictChoice";
import ConflictPick, { type DuplicateAction } from "./import/ConflictPick";
import { matches, type ImportConflict } from "./types";

/**
 * Pasted text the script turns into records (AdminPanel.OnAction(tab.import.action), data.values = { text, ...fields }).
 * When names already exist the action answers { conflicts } without writing; the admin picks replace all / skip all /
 * decide each, and the same action runs again with values.duplicates = "replace" | "skip" | { [key]: "replace" | "skip" | "both" }.
 * into: the editor's Import (TabSpec.importInto), values.into = that record's key.
 */
export default function ImportBody({ tab, onDone, into }: { tab: TabSpec; onDone: () => void; into?: { key: string; label: string } }) {
  const t = useT();
  const dispatch = useAdminDispatch();
  const spec = tab.import!;
  const [value, setValue] = useState<Rec>(spec.value ?? {});
  const [text, setText] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [conflicts, setConflicts] = useState<ImportConflict[] | null>(null);
  const [picking, setPicking] = useState(false);
  const ctx: FieldCtx = { file: tab.file, key: "", record: value, get: (p) => getAt(value, p), set: (p, v) => setValue((old) => setAt(old, p, v)) };

  // a script may ask for the text only for some choices (paste vs read from a resource)
  const needsText = !spec.textIf || matches(spec.textIf, value);
  const ready = !needsText || !!text.trim();

  const run = async (duplicates?: "replace" | "skip" | Record<string, DuplicateAction>) => {
    if (!ready) return;
    setBusy(true);
    setError(null);
    const res = await adminApi.action({ action: spec.action, file: tab.file, values: { ...value, text: needsText ? text : undefined, duplicates, into: into?.key } });
    setBusy(false);
    if (res?.conflicts?.length) {
      setConflicts(res.conflicts);
      return;
    }
    setConflicts(null);
    setPicking(false);
    const msg = res?.msgKey ?? res?.errKey ?? (res?.ok ? undefined : "ADMIN_ERR_INVALID");
    if (!res?.ok) return setError(t(msg ?? "ADMIN_ERR_INVALID", ...(res?.msgArgs ?? [])));
    if (msg) dispatch(pushToast(t(msg, ...(res?.msgArgs ?? [])), "info"));
    onDone();
  };

  const choose = (mode: DuplicateMode) => {
    if (mode === "pick") return setPicking(true);
    void run(mode);
  };

  if (conflicts && picking) return <ConflictPick conflicts={conflicts} onDone={(picks) => void run(picks)} onBack={() => setPicking(false)} />;
  if (conflicts) return <ConflictChoice conflicts={conflicts} onChoose={choose} onBack={() => setConflicts(null)} />;

  return (
    <>
      <div className="flex flex-col gap-[0.8vh]">
        <span className="text-[1.9vh] font-semibold leading-[1.2] text-white">{into ? t("ADMIN_IMPORT_INTO", into.label) : t(spec.title)}</span>
        <p className="text-[1.35vh] leading-[1.5] text-[#FFFFFF99]">{t(spec.desc)}</p>
      </div>
      {(spec.fields ?? []).map((f) => (
        <Field key={f.path} spec={f} ctx={ctx} />
      ))}
      {needsText && (
      <textarea
        autoFocus
        value={text}
        spellCheck={false}
        placeholder={spec.placeholder ? t(spec.placeholder) : undefined}
        onChange={(e) => setText(e.target.value)}
        onKeyDown={(e) => {
          // Esc closes the dialog; every other key stays in the box
          if (e.key !== "Escape") e.stopPropagation();
        }}
        className="h-[34vh] w-full resize-none rounded-[0.6vh] border border-[#FFFFFF14] bg-[#1c1c1c] p-[1.2vh] font-mono text-[1.3vh] leading-[1.45] text-white placeholder:text-[#FFFFFF4D]"
      />
      )}
      {error && <p className="text-[1.3vh] leading-[1.4] text-[#F87171]">{error}</p>}
      <div className="flex justify-end gap-[0.8vh]">
        <Button onClick={onDone}>{t("ADMIN_CANCEL")}</Button>
        <Button variant="primary" disabled={busy || !ready} onClick={() => void run()}>
          {t(spec.button)}
        </Button>
      </div>
    </>
  );
}

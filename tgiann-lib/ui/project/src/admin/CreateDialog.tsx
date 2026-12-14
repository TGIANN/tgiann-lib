import { useState } from "react";
import { adminApi } from "./api";
import { select, useAdminDispatch, useAdminSelector, useT } from "./store";
import { luaPatternToRegExp, type Rec, type TabSpec } from "./types";
import { usePatch } from "./usePatch";
import { cn, getAt, keyFromLabel, setAt } from "./utils";
import { Field } from "./Field";
import { visible, type FieldCtx } from "./fieldCtx";
import Button from "./fields/Button";
import { ItemPicker } from "./fields/Pickers";

const inputCls = "h-[4.2vh] w-full rounded-[0.6vh] border border-[#FFFFFF14] bg-[#1c1c1c] px-[1.2vh] text-[1.45vh] text-white placeholder:text-[#FFFFFF4D]";

/** The create dialog of a records tab: name + key, a key made from the values (create.key) or an item (create.item). */
export default function CreateBody({ tab, onDone }: { tab: TabSpec; onDone: () => void }) {
  const t = useT();
  const dispatch = useAdminDispatch();
  const schema = useAdminSelector((s) => s.admin.schema);
  const records = useAdminSelector((s) => s.admin.records[tab.file]) ?? {};
  const itemLabels = useAdminSelector((s) => s.admin.lookups.items);
  const { send } = usePatch();
  const spec = schema?.files[tab.file];
  const keyMax = spec?.keyMax ?? 30;
  const labelPath = spec?.labelPath ?? "label";
  const [label, setLabel] = useState("");
  const [key, setKey] = useState("");
  const [edited, setEdited] = useState(false);
  const createSpec = tab.create ?? { title: "", desc: "", value: {} };
  // an empty Lua table arrives as a JSON list ([]); a key set on a list is dropped when the patch is sent
  const [value, setValue] = useState<Rec>(Array.isArray(createSpec.value) ? {} : createSpec.value);
  // a templated key comes from the values ({path|upper} upper cases it, a plate); the name is then the value a field
  // set at labelPath
  const fromValues = createSpec.key !== undefined;
  // create.item: the key is the picked item's name, the label its item label
  const itemPath = createSpec.item;
  const item = itemPath ? String(getAt(value, itemPath) ?? "") : "";
  let templateMissing = false;
  const templateKey = fromValues
    ? createSpec.key!.replace(/\{([\w.]+)(\|upper)?\}/g, (_, p: string, upper?: string) => {
        const v = getAt(value, p);
        if (v === undefined || v === "") templateMissing = true;
        const s = String(v ?? "").trim();
        return upper ? s.toUpperCase() : s;
      })
    : "";
  const recordKey = itemPath ? item : fromValues ? (templateMissing ? "" : templateKey) : key;
  const recordLabel = itemPath ? (itemLabels.find((i) => i.name === item)?.label ?? item) : fromValues ? String(getAt(value, labelPath) ?? "") : label;

  const ctx: FieldCtx = { file: tab.file, key: "", record: value, get: (p) => getAt(value, p), set: (p, v) => setValue((old) => setAt(old, p, v)) };
  const keyRe = luaPatternToRegExp(spec?.keyPattern ?? "^[a-z0-9_]+$");
  const keyError = !recordKey ? null : !keyRe.test(recordKey) ? t("ADMIN_KEY_INVALID") : records[recordKey] ? t(fromValues ? "ADMIN_KEY_TAKEN_VALUES" : itemPath ? "ADMIN_ITEM_TAKEN" : "ADMIN_KEY_TAKEN") : null;
  const filled = (createSpec.fields ?? []).every((f) => {
    const v = getAt(value, f.path);
    return v !== undefined && v !== "";
  });
  const ready = recordLabel.trim().length > 0 && recordKey.length > 0 && !keyError && filled;

  const create = async () => {
    if (!ready) return;
    onDone();
    // an item record is named by its item (FileSpec.labelItem): no label is written
    let record = itemPath ? value : setAt(value, labelPath, recordLabel.trim());
    if (createSpec.playerPos) {
      const pos = await adminApi.playerPos();
      const r = (n: number) => Math.round(n * 100) / 100;
      if (pos) record = setAt(record, createSpec.playerPos, { x: r(pos.x), y: r(pos.y), z: r(pos.z), w: r(pos.w) });
    }
    if (await send({ file: tab.file, action: "create", key: recordKey, value: record })) dispatch(select({ tab: tab.id, key: recordKey }));
  };

  return (
    <>
      <div className="flex flex-col gap-[0.8vh]">
        <span className="text-[1.9vh] font-semibold leading-[1.2] text-white">{t(createSpec.title)}</span>
        <p className="text-[1.35vh] leading-[1.5] text-[#FFFFFF99]">{t(createSpec.desc)}</p>
      </div>
      {itemPath && <ItemPicker value={item} filter={createSpec.itemFilter} onChange={(v) => setValue((old) => setAt(old, itemPath, v))} />}
      {!fromValues && !itemPath && (
        <>
          <label className="flex flex-col gap-[0.6vh]">
            <span className="text-[1.3vh] font-semibold text-[#FFFFFFCC]">{t("ADMIN_NAME")}</span>
            <input
              autoFocus
              className={inputCls}
              value={label}
              maxLength={60}
              placeholder={createSpec.namePlaceholder ? t(createSpec.namePlaceholder) : undefined}
              onChange={(e) => {
                setLabel(e.target.value);
                if (!edited) setKey(keyFromLabel(e.target.value, keyMax));
              }}
              onKeyDown={(e) => e.key === "Enter" && void create()}
            />
          </label>
          <label className="flex flex-col gap-[0.6vh]">
            <span className="text-[1.3vh] font-semibold text-[#FFFFFFCC]">{t("ADMIN_KEY")}</span>
            <input
              className={cn(inputCls, "font-mono")}
              value={key}
              maxLength={keyMax}
              placeholder={t("ADMIN_KEY_PLACEHOLDER")}
              onChange={(e) => {
                setKey(e.target.value.toLowerCase());
                setEdited(true);
              }}
            />
            <span className={keyError ? "text-[1.25vh] text-[#F87171]" : "text-[1.25vh] text-[#FFFFFF73]"}>{keyError ?? t("ADMIN_KEY_HINT")}</span>
          </label>
        </>
      )}
      {(createSpec.fields ?? []).filter((f) => visible(f, ctx)).map((f) => (
        <Field key={f.path + f.widget} spec={f} ctx={ctx} />
      ))}
      {(fromValues || itemPath) && keyError && <p className="text-[1.25vh] text-[#F87171]">{keyError}</p>}
      <div className="flex justify-end gap-[0.8vh] pt-[0.4vh]">
        <Button onClick={onDone}>{t("ADMIN_CANCEL")}</Button>
        <Button variant="primary" disabled={!ready} onClick={() => void create()}>
          {t("ADMIN_CREATE")}
        </Button>
      </div>
    </>
  );
}

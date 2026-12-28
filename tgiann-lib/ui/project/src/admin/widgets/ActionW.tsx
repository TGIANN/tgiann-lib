import { useState } from "react";
import { adminApi } from "../api";
import { absPath, visible, type FieldCtx } from "../fieldCtx";
import Button from "../fields/Button";
import NumberField from "../fields/NumberField";
import { ConfirmDialog, Modal } from "../fields/Dialogs";
import { iconOf } from "../icons";
import { pushToast, useAdminDispatch, useAdminSelector, useT } from "../store";
import { type FieldSpec, type Rec } from "../types";
import { getAt, setAt } from "../utils";
import { Field } from "../Field";

type ActionSpec = Extract<FieldSpec, { widget: "action" }>;

/** The form of an action (spec.form): local fields, nothing is saved until the script runs the action with them. */
function ActionForm({ spec, ctx, onCancel, onRun }: { spec: ButtonSpec; ctx: FieldCtx; onCancel: () => void; onRun: (form: Rec) => void }) {
  const t = useT();
  const form = spec.form!;
  // an empty Lua table arrives as a JSON list ([])
  const [value, setValue] = useState<Rec>(() => (form.value && !Array.isArray(form.value) ? form.value : {}));
  const local: FieldCtx = { file: ctx.file, key: ctx.key, record: value, get: (p) => getAt(value, p), set: (p, v) => setValue((old) => setAt(old, p, v)) };
  const optional = new Set(form.optional ?? []);
  const shown = form.fields.filter((f) => visible(f, local));
  const ready = shown.every((f) => {
    if (optional.has(f.path)) return true;
    const v = getAt(value, f.path);
    return v !== undefined && v !== "";
  });
  return (
    <>
      <div className="flex flex-col gap-[0.8vh]">
        <span className="text-[1.9vh] font-semibold leading-[1.2] text-white">{t(form.title)}</span>
        {form.desc && <p className="text-[1.35vh] leading-[1.5] text-[#FFFFFF99]">{t(form.desc)}</p>}
      </div>
      {shown.map((f) => (
        <Field key={f.path + f.widget} spec={f} ctx={local} />
      ))}
      <div className="flex justify-end gap-[0.8vh] pt-[0.4vh]">
        <Button onClick={onCancel}>{t("ADMIN_CANCEL")}</Button>
        <Button variant={spec.tone === "danger" ? "danger" : "primary"} disabled={!ready} onClick={() => onRun(value)}>
          {t(spec.button)}
        </Button>
      </div>
    </>
  );
}

/** What one button runs: an `action` field, or one button of an `actions` row (path = the row's path). */
type ButtonSpec = Pick<ActionSpec, "path" | "action" | "button" | "icon" | "hide" | "confirm" | "form"> & { tone?: "primary" | "secondary" | "danger"; disabledTip?: string; disabled?: boolean };

/** A question the script answers an action with (result.choose): the action runs again with values.choice = the picked value. */
interface Choose {
  text: string;
  args?: (string | number)[];
  options: { value: string; label: string; icon?: string; tone?: "primary" | "secondary" | "danger" }[];
  /** the form values of the first run, sent again with the choice */
  form?: Rec;
}

/** One script action button with its confirm, form and choice dialogs. */
function ActionButton({ spec, ctx, onBusy }: { spec: ButtonSpec; ctx: FieldCtx; onBusy?: (busy: boolean) => void }) {
  const t = useT();
  const dispatch = useAdminDispatch();
  const [busy, setBusy] = useState(false);
  const [asking, setAsking] = useState(false);
  const [filling, setFilling] = useState(false);
  // kept after the dialog closes, so its text stays while it fades out
  const [choose, setChoose] = useState<Choose | null>(null);
  const [choosing, setChoosing] = useState(false);
  const run = async (form?: Rec, choice?: string) => {
    setBusy(true);
    onBusy?.(true);
    // the script knows which field the button belongs to: its path in the record, and the row inside a list row / sub editor
    const values = { path: absPath(ctx, spec.path), row: ctx.base ? ctx.record : undefined, form, choice };
    const res = await adminApi.action({ action: spec.action, file: ctx.file, key: ctx.key, values, hide: spec.hide });
    setBusy(false);
    onBusy?.(false);
    if (res?.ok && res.choose && Array.isArray(res.choose.options) && res.choose.options.length > 0) {
      setChoose({ ...res.choose, form });
      setChoosing(true);
      return;
    }
    if (res?.ok && res.value !== undefined && spec.path) ctx.set(spec.path, res.value);
    const msg = res?.msgKey ?? (res?.ok ? undefined : res?.errKey);
    if (msg) dispatch(pushToast(t(msg, ...(res?.msgArgs ?? [])), res?.ok ? "info" : "error"));
  };
  const press = () => {
    if (spec.form) return setFilling(true);
    if (spec.confirm) return setAsking(true);
    void run();
  };
  return (
    <>
      <Button variant={spec.tone ?? "primary"} icon={spec.icon ? iconOf(spec.icon) : undefined} busy={busy} disabled={spec.disabled} disabledTip={spec.disabledTip && t(spec.disabledTip)} onClick={press}>
        {t(spec.button)}
      </Button>
      {spec.confirm && (
        <ConfirmDialog
          open={asking}
          message={t(spec.confirm)}
          confirmLabel={t(spec.button)}
          onCancel={() => setAsking(false)}
          onConfirm={() => {
            setAsking(false);
            void run();
          }}
        />
      )}
      {spec.form && (
        <Modal open={filling} onClose={() => setFilling(false)}>
          {filling && (
            <ActionForm
              spec={spec}
              ctx={ctx}
              onCancel={() => setFilling(false)}
              onRun={(form) => {
                setFilling(false);
                void run(form);
              }}
            />
          )}
        </Modal>
      )}
      <Modal open={choosing} onClose={() => setChoosing(false)} width="60vh">
        {choose && (
          <>
            <span className="text-[1.9vh] font-semibold leading-[1.2] text-white">{t(spec.button)}</span>
            <p className="text-[1.45vh] leading-[1.5] text-[#FFFFFFCC]">{t(choose.text, ...(choose.args ?? []))}</p>
            <div className="flex flex-wrap justify-end gap-[0.8vh] pt-[0.6vh]">
              <Button onClick={() => setChoosing(false)}>{t("ADMIN_CANCEL")}</Button>
              {choose.options.map((o) => (
                <Button
                  key={o.value}
                  variant={o.tone ?? "primary"}
                  icon={o.icon ? iconOf(o.icon) : undefined}
                  onClick={() => {
                    setChoosing(false);
                    void run(choose.form, o.value);
                  }}
                >
                  {t(o.label)}
                </Button>
              ))}
            </div>
          </>
        )}
      </Modal>
    </>
  );
}

/** Runs a script action for the record (values = { path, row?, form?, choice? }); a returned value is saved at the field's path, a message is shown. */
export function ActionW({ spec, ctx }: { spec: ActionSpec; ctx: FieldCtx }) {
  const t = useT();
  const [busy, setBusy] = useState(false);
  return (
    <div className={ctx.row ? "flex items-center gap-[1vh]" : "flex items-center gap-[1vh] pb-[1vh]"}>
      <ActionButton spec={{ ...spec, tone: spec.tone === "danger" ? "danger" : "primary" }} ctx={ctx} onBusy={setBusy} />
      {busy && !spec.hide && <span className="text-[1.3vh] text-[#FFFFFF99]">{t("ADMIN_ACTION_BUSY")}</span>}
    </div>
  );
}

type ActionsSpec = Extract<FieldSpec, { widget: "actions" }>;
type ActionNumberSpec = NonNullable<ActionsSpec["number"]>;

/** A number of an `actions` row: shows a script lookup, a new value goes to the action as values.value. */
function ActionNumber({ spec, path, ctx }: { spec: ActionNumberSpec; path: string; ctx: FieldCtx }) {
  const t = useT();
  const dispatch = useAdminDispatch();
  const value = useAdminSelector((s) => s.admin.lookups.custom[spec.lookup]?.[ctx.key]);
  const commit = async (next: number) => {
    const res = await adminApi.action({ action: spec.action, file: ctx.file, key: ctx.key, values: { path: absPath(ctx, path), value: next } });
    const msg = res?.msgKey ?? (res?.ok ? undefined : res?.errKey);
    if (msg) dispatch(pushToast(t(msg, ...(res?.msgArgs ?? [])), res?.ok ? "info" : "error"));
  };
  return (
    <NumberField
      value={typeof value === "number" ? value : (spec.min ?? 0)}
      min={spec.min}
      max={spec.max}
      step={spec.step}
      decimals={spec.decimals ?? 0}
      unit={spec.unit && t(spec.unit)}
      onCommit={(v) => void commit(v)}
    />
  );
}

/** Several script actions of one thing on one row; a button with whenLookup / whenNoLookup shows only while the script
 *  lookup has / has no entry for the record (Start while stopped, Stop while running); with `off` it stays and is
 *  disabled then, with the reason as its tooltip. */
export function ActionsW({ spec, ctx }: { spec: ActionsSpec; ctx: FieldCtx }) {
  const custom = useAdminSelector((s) => s.admin.lookups.custom);
  const fits = (b: { whenLookup?: string; whenNoLookup?: string }) =>
    (!b.whenLookup || custom[b.whenLookup]?.[ctx.key] !== undefined) && (!b.whenNoLookup || custom[b.whenNoLookup]?.[ctx.key] === undefined);
  return (
    <div className="flex flex-wrap items-center gap-[0.8vh] pb-[0.4vh]">
      {spec.number && <ActionNumber spec={spec.number} path={spec.path} ctx={ctx} />}
      {spec.buttons
        .filter((b) => b.off || fits(b))
        .map((b) => (
          <ActionButton key={b.action} spec={{ ...b, path: spec.path, disabled: !fits(b), disabledTip: b.off }} ctx={ctx} />
        ))}
    </div>
  );
}

import { useState } from "react";
import { adminApi } from "../api";
import { absPath, type FieldCtx } from "../fieldCtx";
import Button from "../fields/Button";
import { ConfirmDialog } from "../fields/Dialogs";
import IconButton from "../fields/IconButton";
import NumberField from "../fields/NumberField";
import { FaTrash, FaUpDownLeftRight } from "../icons";
import { useT } from "../store";
import { type FieldSpec } from "../types";

/** Opens the script's editor in the world (the panel hides until it is confirmed or cancelled); compact inside list rows.
 *  clear: a bin removes the value after a confirm. */
export function WorldEditW({ spec, ctx }: { spec: Extract<FieldSpec, { widget: "worldEdit" }>; ctx: FieldCtx }) {
  const t = useT();
  const [busy, setBusy] = useState(false);
  const [confirm, setConfirm] = useState(false);
  const has = ctx.get(spec.path) !== undefined;
  return (
    <div className={ctx.row ? "flex items-center gap-[0.8vh]" : "flex items-center gap-[1vh] pb-[1vh]"}>
      <Button
        variant="primary"
        icon={FaUpDownLeftRight}
        disabled={busy}
        onClick={async () => {
          setBusy(true);
          const value = await adminApi.worldEdit({ file: ctx.file, key: ctx.key, path: absPath(ctx, spec.path), tool: spec.tool, value: ctx.get(spec.path) });
          setBusy(false);
          if (value !== null) ctx.set(spec.path, value);
        }}
      >
        {t(spec.button)}
      </Button>
      {spec.number && (
        <NumberField
          value={Number(ctx.get(spec.path) ?? spec.number.min ?? 0)}
          min={spec.number.min}
          max={spec.number.max}
          step={spec.number.step}
          decimals={spec.number.decimals ?? 2}
          unit={spec.number.unit}
          onCommit={(v) => ctx.set(spec.path, v)}
        />
      )}
      {spec.clear && has && (
        <>
          <IconButton icon={FaTrash} tone="danger" label={t("ADMIN_CLEAR")} onClick={() => setConfirm(true)} />
          <ConfirmDialog
            open={confirm}
            message={t("ADMIN_CLEAR_CONFIRM", spec.label ? t(spec.label) : t(spec.button))}
            confirmLabel={t("ADMIN_CLEAR")}
            onCancel={() => setConfirm(false)}
            onConfirm={() => {
              setConfirm(false);
              ctx.set(spec.path, undefined);
            }}
          />
        </>
      )}
    </div>
  );
}

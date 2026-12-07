import { adminApi } from "../api";
import { type FieldCtx } from "../fieldCtx";
import Button from "../fields/Button";
import FaPreview from "../fields/FaPreview";
import TextField from "../fields/TextField";
import { FaArrowUpRightFromSquare } from "../icons";
import { pushToast, setStatus, statusKey, useAdminDispatch, useT } from "../store";
import { type FieldSpec } from "../types";

/** Opens a page in the player's own browser (FiveM NUI). */
function openUrl(url: string) {
  const w = window as Window & { invokeNative?: (name: string, ...args: unknown[]) => void };
  if (w.invokeNative) w.invokeNative("openUrl", url);
  else window.open(url, "_blank");
}

const CHECK_ERRORS = { model: "ADMIN_ERR_MODEL_MISSING", animDict: "ADMIN_ERR_ANIM_DICT_MISSING" } as const;

/** A text box; with `check` the game first says whether the name exists and a missing one never reaches the server. */
export function TextW({ spec, ctx }: { spec: Extract<FieldSpec, { widget: "text" }>; ctx: FieldCtx }) {
  const t = useT();
  const dispatch = useAdminDispatch();
  const commit = async (raw: string) => {
    const value = raw.trim() === "" ? undefined : raw.trim();
    if (value !== undefined && spec.check) {
      const res = await adminApi.check(spec.check, value);
      if (!res?.ok) {
        const errKey = CHECK_ERRORS[spec.check];
        if (ctx.sectionFor && ctx.key) dispatch(setStatus({ id: statusKey(ctx.file, ctx.key, ctx.sectionFor(spec.path)), state: "error", errKey }));
        else dispatch(pushToast(t(errKey)));
        return;
      }
    }
    ctx.set(spec.path, value);
  };
  // a Font Awesome icon name (its field links fontawesome.com) shows the icon beside the box
  const iconPreview = spec.iconPreview ?? !!spec.link?.includes("fontawesome.com");
  const box = (
    <TextField
      className={spec.link || iconPreview ? "min-w-0 flex-1" : ctx.wide ? "w-full" : ctx.row ? "w-[20vh]" : undefined}
      mono={spec.mono}
      maxLength={spec.max}
      placeholder={spec.placeholder ? t(spec.placeholder) : undefined}
      value={String(ctx.get(spec.path) ?? "")}
      onCommit={(v) => void commit(v)}
    />
  );
  if (!spec.link && !iconPreview) return box;
  const link = spec.link;
  return (
    <div className={ctx.wide ? "flex w-full items-center gap-[0.8vh]" : "flex w-[34vh] items-center gap-[0.8vh]"}>
      {box}
      {/* an icon name shows its icon (Font Awesome) right of the box */}
      {iconPreview && <FaPreview name={String(ctx.get(spec.path) ?? "")} />}
      {link && (
        <Button icon={FaArrowUpRightFromSquare} variant="ghost" onClick={() => openUrl(link)}>
          {t("ADMIN_FIND")}
        </Button>
      )}
    </div>
  );
}

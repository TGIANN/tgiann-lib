import { useState } from "react";
import { adminApi } from "../api";
import { absPath, type FieldCtx } from "../fieldCtx";
import Button from "../fields/Button";
import { ConfirmDialog } from "../fields/Dialogs";
import { FaEye, FaTrash } from "../icons";
import { iconOf } from "../icons";
import { asRecord, pushToast, useAdminDispatch, useT } from "../store";
import { type FieldSpec } from "../types";

interface Part {
  collection: string;
  index: number;
  texture: number;
  textures?: number[];
}
type Kind = "components" | "props";
const GENDERS = ["male", "female"] as const;
type Gender = (typeof GENDERS)[number];

function partsOf(one: unknown, kind: Kind): [string, Part][] {
  return Object.entries(asRecord<Part>(asRecord<unknown>(one)[kind])).sort((a, b) => Number(a[0]) - Number(b[0]));
}

function isEmpty(one: unknown): boolean {
  return partsOf(one, "components").length === 0 && partsOf(one, "props").length === 0;
}

/** One worn piece: the slot, the collection with its index and the texture ("base" = the game's own clothes). */
function PartChip({ kind, id, part }: { kind: Kind; id: string; part: Part }) {
  const t = useT();
  const off = kind === "props" && part.index < 0;
  const textures = part.textures && part.textures.length > 0 ? part.textures.join("/") : String(part.texture);
  return (
    <span className="inline-flex items-center gap-[0.6vh] rounded-[0.5vh] bg-[#FFFFFF0D] px-[0.8vh] py-[0.4vh] text-[1.2vh] leading-[1.3]">
      <span className="text-[#FFFFFF99]">{t(`ADMIN_OUTFIT_${kind === "props" ? "P" : "C"}${id}`)}</span>
      {off ? (
        <span className="text-[#FFFFFF66]">{t("ADMIN_OUTFIT_NONE")}</span>
      ) : (
        <span className="font-mono text-white">
          {part.collection} #{part.index} <span className="text-[#FFFFFF66]">t{textures}</span>
        </span>
      )}
    </span>
  );
}

/** The clothes of a character per gender: taken from the admin's own character, tried on two peds, cleared. */
export function OutfitW({ spec, ctx }: { spec: Extract<FieldSpec, { widget: "outfit" }>; ctx: FieldCtx }) {
  const t = useT();
  const dispatch = useAdminDispatch();
  const [busy, setBusy] = useState(false);
  // taking the worn clothes replaces what is saved for that gender: asked first
  const [asking, setAsking] = useState<Gender | null>(null);
  const value = asRecord<unknown>(ctx.get(spec.path));
  const empty = GENDERS.every((g) => isEmpty(value[g]));

  const toast = (res: { ok?: boolean; msgKey?: string; errKey?: string; msgArgs?: (string | number)[] } | undefined) => {
    const msg = res?.msgKey ?? (res?.ok ? undefined : res?.errKey);
    if (msg) dispatch(pushToast(t(msg, ...(res?.msgArgs ?? [])), res?.ok ? "info" : "error"));
  };

  const capture = async (gender: Gender) => {
    setBusy(true);
    const values = { path: absPath(ctx, spec.path), gender, slots: spec.slots };
    const res = await adminApi.action({ action: "lib:outfitCapture", file: ctx.file, key: ctx.key, values });
    setBusy(false);
    if (res?.ok && res.value !== undefined) ctx.set(spec.path, { ...value, [gender]: res.value });
    toast(res);
  };

  // the other gender's row is refused at once (the admin's own character decides), only a match asks to replace
  const ask = async (gender: Gender) => {
    setBusy(true);
    const res = await adminApi.action({ action: "lib:outfitGender", file: ctx.file, key: ctx.key, values: { gender } });
    setBusy(false);
    if (res?.ok) setAsking(gender);
    else toast(res);
  };

  const tryOn = async () => {
    setBusy(true);
    const res = await adminApi.action({ action: "lib:outfitTry", file: ctx.file, key: ctx.key, values: { path: absPath(ctx, spec.path), value }, hide: true });
    setBusy(false);
    toast(res);
  };

  const clear = (gender: Gender) => {
    const next = { ...value };
    delete next[gender];
    ctx.set(spec.path, next);
  };

  return (
    <div className="flex flex-col gap-[1vh] pb-[1vh]">
      {GENDERS.map((gender) => {
        const one = value[gender];
        const parts = [...partsOf(one, "components").map(([id, p]) => ["components", id, p] as const), ...partsOf(one, "props").map(([id, p]) => ["props", id, p] as const)];
        return (
          <div key={gender} className="flex flex-col gap-[0.8vh] rounded-[0.6vh] bg-[#FFFFFF08] p-[1.2vh]">
            <div className="flex items-center gap-[0.8vh]">
              <span className="text-[1.4vh] font-semibold text-white">{t(gender === "male" ? "ADMIN_OUTFIT_MALE" : "ADMIN_OUTFIT_FEMALE")}</span>
              <span className="text-[1.25vh] text-[#FFFFFF66]">{parts.length > 0 ? t("ADMIN_OUTFIT_PARTS", parts.length) : t("ADMIN_OUTFIT_UNSET")}</span>
              <div className="ml-auto flex gap-[0.6vh]">
                <Button variant="primary" icon={iconOf("shirt")} disabled={busy} onClick={() => void ask(gender)}>
                  {t("ADMIN_OUTFIT_CAPTURE")}
                </Button>
                {parts.length > 0 && (
                  <Button variant="ghost" icon={FaTrash} disabled={busy} onClick={() => clear(gender)}>
                    {t("ADMIN_OUTFIT_CLEAR")}
                  </Button>
                )}
              </div>
            </div>
            {parts.length > 0 && (
              <div className="flex flex-wrap gap-[0.5vh]">
                {parts.map(([kind, id, part]) => (
                  <PartChip key={`${kind}${id}`} kind={kind} id={id} part={part} />
                ))}
              </div>
            )}
          </div>
        );
      })}
      <div>
        <Button icon={FaEye} disabled={busy || empty} onClick={() => void tryOn()}>
          {t("ADMIN_OUTFIT_TRY")}
        </Button>
      </div>
      <ConfirmDialog
        open={asking !== null}
        message={t(asking === "female" ? "ADMIN_OUTFIT_CAPTURE_CONFIRM_FEMALE" : "ADMIN_OUTFIT_CAPTURE_CONFIRM_MALE")}
        confirmLabel={t("ADMIN_OUTFIT_CAPTURE")}
        onCancel={() => setAsking(null)}
        onConfirm={() => {
          const gender = asking;
          setAsking(null);
          if (gender) void capture(gender);
        }}
      />
    </div>
  );
}

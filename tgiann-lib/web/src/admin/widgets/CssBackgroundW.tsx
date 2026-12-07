import { useState } from "react";
import { type FieldCtx } from "../fieldCtx";
import NumberField from "../fields/NumberField";
import SelectField from "../fields/SelectField";
import TextField from "../fields/TextField";
import { useT } from "../store";
import { type FieldSpec } from "../types";
import { CssColorInput } from "./CssColorW";

type Kind = "solid" | "linear" | "radial" | "image" | "custom";

const COLOR = /#[0-9a-f]{3,8}\b|rgba?\([^)]*\)/gi;

/** The parts of a stored background: its kind, two colours, the angle and an image url. */
function parse(css: string) {
  const s = css.trim();
  const colors = s.match(COLOR) ?? [];
  const kind: Kind = s.startsWith("linear-gradient(")
    ? "linear"
    : s.startsWith("radial-gradient(")
      ? "radial"
      : s.startsWith("url(")
        ? "image"
        : s === "" || (colors.length === 1 && colors[0] === s)
          ? "solid"
          : "custom";
  const angle = /(-?\d+(?:\.\d+)?)deg/.exec(s);
  const url = /url\(\s*["']?([^"')]*)["']?\s*\)/.exec(s);
  return { kind, c1: colors[0] ?? "#4a4a4a", c2: colors[1] ?? "#1c1c1c", angle: angle ? Number(angle[1]) : 180, url: url?.[1] ?? "" };
}

function compose(kind: Kind, p: ReturnType<typeof parse>, raw: string): string | undefined {
  if (kind === "solid") return p.c1;
  if (kind === "linear") return `linear-gradient(${p.angle}deg, ${p.c1}, ${p.c2})`;
  if (kind === "radial") return `radial-gradient(${p.c1}, ${p.c2})`;
  // an image without its url keeps the stored value until one is typed
  if (kind === "image") return p.url ? `url("${p.url}") center / cover no-repeat` : undefined;
  return raw;
}

const label = "text-[1.15vh] font-medium text-[#FFFFFF80]";

/** A CSS background: one colour, a linear / radial gradient of two, an image url or raw CSS, with a live swatch. */
export function CssBackgroundW({ spec, ctx }: { spec: Extract<FieldSpec, { widget: "cssBackground" }>; ctx: FieldCtx }) {
  const t = useT();
  const v = ctx.get(spec.path);
  const css = typeof v === "string" ? v : "";
  const p = parse(css);
  // image / custom picked before a value matches them stay shown (the stored string still says something else)
  const [picked, setPicked] = useState<Kind | null>(null);
  if (picked && picked === p.kind) setPicked(null);
  const kind = picked && picked !== p.kind ? picked : p.kind;
  const write = (next: string | undefined) => {
    if (next !== undefined && next !== css) ctx.set(spec.path, next);
  };
  const set = (part: Partial<ReturnType<typeof parse>>) => write(compose(kind, { ...p, ...part }, css));
  const kinds: Kind[] = ["solid", "linear", "radial", "image", "custom"];

  return (
    <div className="flex flex-col gap-[1vh] pb-[1vh]">
      <div className="flex items-center gap-[1vh]">
        <span className="size-[4vh] shrink-0 rounded-[0.6vh] shadow-[inset_0_0_0_0.1vh_rgba(255,255,255,0.16)]" style={{ background: css || "transparent" }} />
        <SelectField
          className="w-[24vh]"
          value={kind}
          options={kinds.map((k) => ({ value: k, label: t(`ADMIN_BG_${k.toUpperCase()}`) }))}
          onChange={(next) => {
            const k = next as Kind;
            setPicked(k);
            write(compose(k, p, css));
          }}
        />
      </div>
      {(kind === "solid" || kind === "linear" || kind === "radial") && (
        <div className="flex flex-wrap items-end gap-[1.2vh]">
          <label className="flex flex-col gap-[0.4vh]">
            <span className={label}>{t(kind === "solid" ? "ADMIN_BG_COLOR" : "ADMIN_BG_COLOR_1")}</span>
            <CssColorInput value={p.c1} onChange={(c1) => set({ c1 })} />
          </label>
          {kind !== "solid" && (
            <label className="flex flex-col gap-[0.4vh]">
              <span className={label}>{t("ADMIN_BG_COLOR_2")}</span>
              <CssColorInput value={p.c2} onChange={(c2) => set({ c2 })} />
            </label>
          )}
          {kind === "linear" && (
            <label className="flex flex-col gap-[0.4vh]">
              <span className={label}>{t("ADMIN_BG_ANGLE")}</span>
              <NumberField value={p.angle} min={0} max={360} step={15} decimals={0} unit="°" onCommit={(angle) => set({ angle })} />
            </label>
          )}
        </div>
      )}
      {kind === "image" && <TextField className="w-full" mono value={p.url} placeholder={t("ADMIN_BG_URL_PLACEHOLDER")} onCommit={(url) => set({ url: url.trim() })} />}
      {kind === "custom" && <TextField className="w-full" mono value={css} placeholder={t("ADMIN_BG_CUSTOM_PLACEHOLDER")} onCommit={(raw) => write(raw.trim() || undefined)} />}
    </div>
  );
}

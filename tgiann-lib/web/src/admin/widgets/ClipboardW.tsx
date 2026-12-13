import useLocalStorageState from "use-local-storage-state";
import { type FieldCtx } from "../fieldCtx";
import Button from "../fields/Button";
import { FaCopy, FaPaste } from "../icons";
import { useAdminSelector, useT } from "../store";
import { type FieldSpec, type Rec } from "../types";

const isRec = (v: unknown): v is Rec => !!v && typeof v === "object" && !Array.isArray(v);

/** a { r, g, b } colour as CSS */
function css(v: unknown): string | undefined {
  if (!isRec(v)) return undefined;
  return `rgb(${Number(v.r ?? 0)}, ${Number(v.g ?? 0)}, ${Number(v.b ?? 0)})`;
}

/** a text or a langText ({ en, tr }) in the panel's language */
function textOf(v: unknown, language: string | undefined): string {
  if (typeof v === "string") return v;
  if (!isRec(v)) return "";
  const own = language ? v[language] : undefined;
  if (typeof own === "string" && own) return own;
  const first = Object.values(v).find((x) => typeof x === "string" && x);
  return typeof first === "string" ? first : "";
}

/** Copy / Paste of a few keys of one object at once (a tag's text and colours, a channel's access rules): one clipboard
 *  for every field of every panel, kept in localStorage. A key the copied object lacks is kept as null, so Paste makes
 *  the target equal on every key (a rule switched off stays off); it is offered once the clipboard holds a value for
 *  one of the keys, and writes in one write. */
export function ClipboardW({ spec, ctx }: { spec: Extract<FieldSpec, { widget: "clipboard" }>; ctx: FieldCtx }) {
  const t = useT();
  const language = useAdminSelector((s) => s.admin.lookups.language);
  const [clip, setClip] = useLocalStorageState<Rec | null>("tgiAdminClipboard", { defaultValue: null });
  const current = (spec.path ? ctx.get(spec.path) : ctx.record) as Rec | undefined;
  const value = isRec(current) ? current : {};
  const pasted = spec.keys.filter((k) => isRec(clip) && k in clip);
  const canPaste = isRec(clip) && spec.keys.some((k) => clip[k] != null);

  const copy = () => {
    const out: Rec = {};
    for (const k of spec.keys) out[k] = value[k] ?? null;
    setClip(out);
  };
  const paste = () => {
    if (!isRec(clip)) return;
    const next: Rec = { ...value };
    for (const k of pasted) {
      if (clip[k] == null) delete next[k];
      else next[k] = clip[k];
    }
    ctx.set(spec.path, next);
  };

  const label = isRec(clip) ? textOf(clip.tag, language) : "";
  // the chip shows a copied look (text, colours); other copies show nothing but the enabled Paste
  const look = isRec(clip) && (label !== "" || [clip.bgColor, clip.textColor, clip.color].some((c) => css(c) !== undefined));
  return (
    <div className="flex flex-wrap items-center gap-[0.8vh]">
      <Button variant="ghost" icon={FaCopy} onClick={copy}>
        {t("ADMIN_CLIP_COPY")}
      </Button>
      <Button variant="ghost" icon={FaPaste} disabled={!canPaste} onClick={paste}>
        {t("ADMIN_CLIP_PASTE")}
      </Button>
      {look && (
        <span
          className="max-w-[20vh] truncate rounded-[0.4vh] px-[0.8vh] py-[0.3vh] text-[1.3vh] font-medium"
          style={{ backgroundColor: css(clip.bgColor) ?? "#FFFFFF1F", color: css(clip.textColor) ?? css(clip.color) ?? "#FFFFFF" }}
        >
          {label || "Aa"}
        </span>
      )}
    </div>
  );
}

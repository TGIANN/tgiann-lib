import { memo, useEffect, useState } from "react";
import { FaChevronDown, FaLock, iconOf } from "./icons";
import { useAdminSelector, useT } from "./store";
import { useText } from "./text";
import type { CardSpec, DefaultFrom, Rec } from "./types";
import { cn, getAt, sectionOf, setAt } from "./utils";
import { Field } from "./Field";
import { HoverArea } from "./hover";
import { visible, type FieldCtx } from "./fieldCtx";
import SectionCard from "./fields/SectionCard";
import Switch from "./fields/Switch";
import { SectionBody } from "./fields/FieldRow";
import { PointsW } from "./widgets/PointsW";

// storage can be missing (private / blocked): a pinned card is then just open
function readPinned(key: string) {
  try {
    return localStorage.getItem(key) !== "0";
  } catch {
    return true;
  }
}

function writePinned(key: string, open: boolean) {
  try {
    localStorage.setItem(key, open ? "1" : "0");
  } catch {
    // nothing to keep
  }
}

/**
 * One section of an editor; a toggle card owns an optional section (on = default value, off = removed).
 * Fields marked advanced stay closed under "Advanced settings" (one level, never deeper).
 * An inherit card shows a preset's section read only until it is overridden (copied into the record).
 */
function Card({ spec, ctx, anchor }: { spec: CardSpec; ctx: FieldCtx; anchor?: string }) {
  const t = useT();
  const { text, labelOf } = useText();
  const records = useAdminSelector((s) => s.admin.records);
  const schema = useAdminSelector((s) => s.admin.schema);
  // a pinned card (live preview) folds away; whether it is open is kept for the next records and panels
  const pinKey = spec.pinned ? `tgiAdminPinned:${spec.title}` : "";
  const [open, setOpen] = useState(() => (spec.pinned ? readPinned(pinKey) : !spec.collapsed));
  const toggleOpen = () => {
    setOpen(!open);
    if (spec.pinned) writePinned(pinKey, !open);
  };
  const args = (list?: CardSpec["titleArgs"]) => (list ?? []).map((a) => text(a, ctx.record, ctx.key));
  const toggle = spec.toggle;
  // draft toggles open their fields first (from toggle.default); the section is saved once it is complete
  const [draftOn, setDraftOn] = useState(false);
  const [draftValue, setDraftValue] = useState<unknown>(undefined);
  const [openAdvanced, setOpenAdvanced] = useState(false);
  // a link to this card (global search): it opens, and so does Advanced when that is where the field is
  const focus = useAdminSelector((s) => s.admin.focus);
  useEffect(() => {
    if (focus?.card !== spec.title) return;
    setOpen(true);
    if (spec.fields.some((f) => f.advanced && f.path === focus.field)) setOpenAdvanced(true);
  }, [focus, spec]);
  const custom = useAdminSelector((s) => s.admin.lookups.custom);
  const started = useAdminSelector((s) => (spec.ifResource ? s.admin.lookups.started[spec.ifResource] === true : true));
  const lock = spec.lock && custom[spec.lock.lookup]?.[spec.lock.key] === true ? spec.lock : null;
  // a record the script writes itself: its values are read, nothing here changes them
  const readOnly = !!ctx.readOnly;
  // inherit: the preset this record points at; while it exists the switch is "Override preset"
  const inherit = spec.inherit;
  const refKey = inherit ? ctx.get(inherit.keyPath) : undefined;
  const preset = inherit && typeof refKey === "string" ? records[inherit.file]?.[refKey] : undefined;
  const own = preset ? ctx.record[inherit!.section] !== undefined : false;
  const on = preset ? true : toggle ? ctx.record[toggle.section] !== undefined || draftOn : true;

  let desc = spec.desc;
  if (toggle) desc = on ? (toggle.descOn ?? spec.desc) : (toggle.descOff ?? spec.desc);

  // a toggled section starts from its default, or from the first source with a value: a referenced record (a preset's
  // own value) or, without file, a path of the same record / row
  const fromSource = (from: DefaultFrom) => {
    const value = sourceValue(from);
    if (!from.pick || !value || typeof value !== "object") return value;
    const out: Rec = {};
    for (const k of from.pick) if ((value as Rec)[k] !== undefined) out[k] = (value as Rec)[k];
    return out;
  };
  const sourceValue = (from: DefaultFrom) => {
    if (from.root) return getAt(ctx.root ?? ctx.record, from.path);
    if (!from.file) return ctx.get(from.path);
    const ref = ctx.get(from.keyPath ?? "");
    const record = typeof ref === "string" ? records[from.file]?.[ref] : undefined;
    return record ? getAt(record, from.path) : undefined;
  };
  const defaultValue = () => {
    const from = toggle?.defaultFrom;
    if (from) {
      for (const f of Array.isArray(from) ? from : [from]) {
        const v = fromSource(f);
        if (v !== undefined) return v;
      }
      return undefined;
    }
    return toggle?.default;
  };
  // the preset's values, read only
  const presetCtx: FieldCtx | null = preset && !own ? { ...ctx, record: preset, sectionFor: undefined, get: (p) => getAt(preset, p), set: () => undefined } : null;

  // the server validates an object section as a whole: keep it here until every required field is set
  const draftFields = toggle?.draft ? schema?.files[ctx.file]?.sections[toggle.section]?.fields : undefined;
  const complete = (v: unknown) =>
    draftFields ? Object.entries(draftFields).every(([k, f]) => f.optional || (v as Rec | undefined)?.[k] !== undefined) : v !== undefined;
  const drafting = !!toggle?.draft && draftOn && ctx.record[toggle.section] === undefined;
  const draftCtx: FieldCtx | null = drafting
    ? {
        ...ctx,
        get: (p) => (sectionOf(p) === toggle!.section ? getAt({ [toggle!.section]: draftValue }, p) : ctx.get(p)),
        set: (p, v) => {
          if (sectionOf(p) !== toggle!.section) return ctx.set(p, v);
          const next = (setAt({ [toggle!.section]: draftValue }, p, v) as Rec)[toggle!.section];
          setDraftValue(next);
          if (complete(next)) ctx.set(toggle!.section, next);
        },
      }
    : null;
  const viewCtx = presetCtx ?? draftCtx ?? ctx;

  const shown = spec.fields.filter((f) => visible(f, viewCtx));
  if (!visible(spec, ctx) || (spec.ifResource && !started)) return null;
  const fields = shown.filter((f) => !f.advanced);
  const advanced = shown.filter((f) => f.advanced);
  const empty = spec.warnWhenEmpty && !((ctx.get(spec.warnWhenEmpty.path) as unknown[] | undefined)?.length);
  // a closed card that only holds a points list: add / clear from its header
  const first = fields[0];
  const onlyPoints = spec.collapsed && !open && fields.length === 1 && first?.widget === "points" ? first : null;

  return (
    <SectionCard
      id={anchor}
      icon={iconOf(spec.icon)}
      title={t(spec.title, ...args(spec.titleArgs))}
      description={desc ? t(desc, ...args(spec.descArgs)) : undefined}
      open={open}
      onToggle={spec.collapsed || spec.pinned ? toggleOpen : undefined}
      action={
        onlyPoints ? (
          <PointsW spec={onlyPoints} ctx={ctx} compact />
        ) : preset ? (
          <label className="flex items-center gap-[0.8vh]">
            <span className="text-[1.3vh] font-medium text-[#FFFFFFB2]">{t(inherit!.label ?? "ADMIN_INHERIT_OVERRIDE")}</span>
            <Switch
              checked={own}
              disabled={readOnly}
              label={t(inherit!.label ?? "ADMIN_INHERIT_OVERRIDE")}
              onChange={(next) => ctx.set(inherit!.section, next ? (getAt(preset, inherit!.section) ?? toggle?.default) : undefined)}
            />
          </label>
        ) : toggle && (
          <Switch
            checked={on}
            label={t(spec.title, ...args(spec.titleArgs))}
            disabled={readOnly || (!on && !toggle.draft && defaultValue() === undefined)}
            onChange={(next) => {
              if (next && toggle.draft) {
                setDraftValue(defaultValue());
                return setDraftOn(true);
              }
              setDraftOn(false);
              setDraftValue(undefined);
              ctx.set(toggle.section, next ? defaultValue() : undefined);
            }}
          />
        )
      }
    >
      {lock && (
        <p className="flex items-center gap-[0.8vh] text-[1.3vh] leading-[1.4] text-[#FBBF24]">
          <FaLock className="h-[1.2vh] w-[1.2vh] shrink-0" aria-hidden="true" />
          {t(lock.text)}
        </p>
      )}
      {empty && <p className="text-[1.3vh] leading-[1.4] text-[#FBBF24]">{t(spec.warnWhenEmpty!.text)}</p>}
      {presetCtx && <p className="text-[1.3vh] leading-[1.4] text-[#FFFFFF80]">{t("ADMIN_INHERIT_FROM", labelOf(inherit!.file, refKey as string))}</p>}
      {drafting && draftFields && !complete(draftValue) && <p className="text-[1.3vh] leading-[1.4] text-[#FBBF24]">{t("ADMIN_DRAFT_FIELDS")}</p>}
      {on && fields.length > 0 && (
        <SectionBody inert={readOnly} className={presetCtx || lock || readOnly ? "pointer-events-none opacity-50" : undefined}>
          {fields.map((f) => (
            <HoverArea key={f.path + f.widget} ctx={viewCtx} path={f.path}>
              <Field spec={f} ctx={viewCtx} />
            </HoverArea>
          ))}
        </SectionBody>
      )}
      {on && !presetCtx && !lock && advanced.length > 0 && (
        <div className="flex flex-col gap-[1vh]">
          <button
            type="button"
            onClick={() => setOpenAdvanced(!openAdvanced)}
            aria-expanded={openAdvanced}
            className="flex h-[4vh] cursor-pointer items-center gap-[0.8vh] self-start rounded-[0.6vh] px-[1vh] text-[1.35vh] font-medium text-[#FFFFFFB2] transition-[background-color,color] duration-150 ease-out hover:bg-[#FFFFFF0D] hover:text-white"
          >
            <FaChevronDown className={cn("h-[1.1vh] w-[1.1vh] transition-[transform,translate,scale,rotate] duration-150", openAdvanced && "rotate-180")} aria-hidden="true" />
            {t(openAdvanced ? "ADMIN_ADVANCED_HIDE" : "ADMIN_ADVANCED_SHOW", advanced.length)}
          </button>
          {openAdvanced && (
            <SectionBody inert={readOnly} className={readOnly ? "opacity-50" : undefined}>
              {advanced.map((f) => (
                <HoverArea key={f.path + f.widget} ctx={draftCtx ?? ctx} path={f.path}>
                  <Field spec={f} ctx={draftCtx ?? ctx} />
                </HoverArea>
              ))}
            </SectionBody>
          )}
        </div>
      )}
      {!on && spec.offText && <p className="text-[1.3vh] leading-[1.45] text-[#FFFFFF80]">{t(spec.offText, ...args(spec.descArgs))}</p>}
    </SectionCard>
  );
}

export default memo(Card);

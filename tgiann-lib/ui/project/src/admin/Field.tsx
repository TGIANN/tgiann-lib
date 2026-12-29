import { memo, type ReactNode } from "react";
import { adminApi } from "./api";
import { absPath, type FieldCtx } from "./fieldCtx";
import BlipPicker, { type BlipValue } from "./fields/BlipPicker";
import FieldRow from "./fields/FieldRow";
import IconButton from "./fields/IconButton";
import { FieldError, FieldStatus } from "./fields/SaveStatus";
import Switch from "./fields/Switch";
import { FaPersonWalkingArrowRight } from "./icons";
import { statusKey, useT } from "./store";
import { useText } from "./text";
import { type FieldSpec } from "./types";
import { ActionsW, ActionW } from "./widgets/ActionW";
import { LinkW } from "./widgets/LinkW";
import { RangeW } from "./widgets/RangeW";
import { OutfitW } from "./widgets/OutfitW";
import { AmountW } from "./widgets/AmountW";
import { BackRefsW } from "./widgets/BackRefsW";
import { ChecklistW } from "./widgets/ChecklistW";
import { ChipsW } from "./widgets/ChipsW";
import { ColorW } from "./widgets/ColorW";
import { CssBackgroundW } from "./widgets/CssBackgroundW";
import { CssColorW } from "./widgets/CssColorW";
import { EmbedW } from "./widgets/EmbedW";
import { ItemW } from "./widgets/ItemW";
import { JsonW } from "./widgets/JsonW";
import { ClipboardW } from "./widgets/ClipboardW";
import { PointW } from "./widgets/PointW";
import { RecipesW } from "./widgets/RecipesW";
import { SetItemsW } from "./widgets/SetItemsW";
import { LangTextW } from "./widgets/LangTextW";
import { PlayerW } from "./widgets/PlayerW";
import { CoordsW } from "./widgets/CoordsW";
import { FlagW } from "./widgets/FlagW";
import { ImageW } from "./widgets/ImageW";
import { NoticeW } from "./widgets/NoticeW";
import { ListW } from "./widgets/ListW";
import { MapTilesW } from "./widgets/MapTilesW";
import { MarkerW } from "./widgets/MarkerW";
import { ModelW } from "./widgets/ModelW";
import { PickListW } from "./widgets/PickListW";
import { PicksW } from "./widgets/PicksW";
import { SlotsW } from "./widgets/SlotsW";
import { CostW } from "./widgets/CostW";
import { GradesW } from "./widgets/GradesW";
import { NumberW } from "./widgets/NumberW";
import { PointsW } from "./widgets/PointsW";
import { RefsW } from "./widgets/RefsW";
import { ScreenW } from "./widgets/ScreenW";
import { SelectW } from "./widgets/SelectW";
import { TagsW } from "./widgets/TagsW";
import { TextW } from "./widgets/TextW";
import { ToggleTreeW } from "./widgets/ToggleTreeW";
import { UsedByW } from "./widgets/UsedByW";
import { ValueSwitch } from "./widgets/ValueSwitch";
import { VariantW } from "./widgets/VariantW";
import { VecW } from "./widgets/VecW";
import { FactsW } from "./widgets/FactsW";
import { useHoverHandlers } from "./hover";
import { WorldEditW } from "./widgets/WorldEditW";

/** The control alone (list rows lay these out inline). */
export const FieldControl = memo(function FieldControl({ spec, ctx }: { spec: FieldSpec; ctx: FieldCtx }) {
  const t = useT();
  switch (spec.widget) {
    case "text":
      return <TextW spec={spec} ctx={ctx} />;
    case "number":
      return <NumberW spec={spec} ctx={ctx} />;
    case "switch": {
      // default-on flags are stored absent while on, false while off
      const control = spec.defaultOn ? (
        <Switch checked={ctx.get(spec.path) !== false} label={spec.label && t(spec.label)} onChange={(next) => ctx.set(spec.path, next ? undefined : false)} />
      ) : (
        <ValueSwitch spec={spec} ctx={ctx} />
      );
      if (!spec.teleport) return control;
      return (
        <span className="flex items-center gap-[1.2vh]">
          <IconButton icon={FaPersonWalkingArrowRight} label={t("ADMIN_TELEPORT")} onClick={() => void adminApi.teleport(ctx.file, ctx.key, absPath(ctx, spec.path))} />
          {control}
        </span>
      );
    }
    case "select":
      return <SelectW spec={spec} ctx={ctx} />;
    case "amount":
      return <AmountW spec={spec} ctx={ctx} />;
    case "flag":
      return <FlagW spec={spec} ctx={ctx} />;
    case "item":
      return <ItemW spec={spec} ctx={ctx} />;
    case "model":
      return <ModelW spec={spec} ctx={ctx} />;
    case "tags":
      return <TagsW spec={spec} ctx={ctx} />;
    case "chips":
      return <ChipsW spec={spec} ctx={ctx} />;
    case "cost":
      return <CostW spec={spec} ctx={ctx} />;
    case "grades":
      return <GradesW spec={spec} ctx={ctx} />;
    case "color":
      return spec.css ? <CssColorW spec={spec} ctx={ctx} /> : null;
    case "point":
      return <PointW spec={spec} ctx={ctx} />;
    case "worldEdit":
      return <WorldEditW spec={spec} ctx={ctx} />;
    case "action":
      return <ActionW spec={spec} ctx={ctx} />;
    case "json":
      return <JsonW spec={spec} ctx={ctx} />;
    default:
      return null;
  }
});

/** compact controls sit right of the label; text and select boxes go under it, full width */
const ROW_WIDGETS = new Set(["number", "switch", "point"]);

const WIDE_WIDGETS = new Set(["text", "select"]);

/** One field with its label, hint and control. */
export const Field = memo(function Field({ spec, ctx }: { spec: FieldSpec; ctx: FieldCtx }) {
  const t = useT();
  const { text } = useText();
  const label = spec.label ? t(spec.label) : "";
  const hint = spec.hint ? (spec.hintArgs ? t(spec.hint, ...spec.hintArgs.map((a) => text(a, ctx.record, ctx.key))) : t(spec.hint)) : undefined;
  // every write marks its section: the field shows saving / saved, a refusal under it
  const sid = ctx.sectionFor && ctx.key ? statusKey(ctx.file, ctx.key, ctx.sectionFor(spec.path)) : null;
  const status = sid ? <FieldStatus id={sid} /> : null;
  const error = sid ? <FieldError id={sid} /> : null;
  const hover = useHoverHandlers();
  if (ROW_WIDGETS.has(spec.widget)) return <FieldRow label={label} hint={hint} status={status} error={error} control={<FieldControl spec={spec} ctx={ctx} />} />;
  if (WIDE_WIDGETS.has(spec.widget)) {
    return (
      <FieldRow label={label} hint={hint} status={status} error={error}>
        <FieldControl spec={spec} ctx={{ ...ctx, row: false, wide: true }} />
      </FieldRow>
    );
  }
  let body: ReactNode = null;
  switch (spec.widget) {
    case "item":
    case "model":
    case "chips":
    case "tags":
    case "amount":
    case "flag":
    case "cost":
    case "grades":
      body = <FieldControl spec={spec} ctx={ctx} />;
      break;
    case "slots":
      body = <SlotsW spec={spec} ctx={ctx} />;
      break;
    case "coords":
      body = <CoordsW spec={spec} ctx={ctx} />;
      break;
    case "vec":
      body = <VecW spec={spec} ctx={ctx} />;
      break;
    case "screen":
      body = <ScreenW spec={spec} ctx={ctx} />;
      break;
    case "refs":
      body = <RefsW spec={spec} ctx={ctx} />;
      break;
    case "backrefs":
      return <BackRefsW spec={spec} ctx={ctx} />;
    case "usedBy":
      return <UsedByW spec={spec} ctx={ctx} />;
    case "checklist":
      body = <ChecklistW spec={spec} ctx={ctx} />;
      break;
    case "picks":
      body = <PicksW spec={spec} ctx={ctx} />;
      break;
    case "toggleTree":
      body = <ToggleTreeW spec={spec} ctx={ctx} />;
      break;
    case "mapTiles":
      body = <MapTilesW spec={spec} ctx={ctx} />;
      break;
    case "pickList":
      body = <PickListW spec={spec} ctx={ctx} />;
      break;
    case "points":
      body = <PointsW spec={spec} ctx={ctx} />;
      break;
    case "blip":
      body = <BlipPicker value={(ctx.get(spec.path) as BlipValue | undefined) ?? { sprite: 1, color: 0, scale: 0.8 }} onChange={(v) => ctx.set(spec.path, v)} />;
      break;
    case "marker":
      body = <MarkerW spec={spec} ctx={ctx} />;
      break;
    case "worldEdit":
      body = <WorldEditW spec={spec} ctx={ctx} />;
      break;
    case "color":
      body = spec.css ? <CssColorW spec={spec} ctx={ctx} /> : <ColorW spec={spec} ctx={ctx} />;
      break;
    case "cssBackground":
      body = <CssBackgroundW spec={spec} ctx={ctx} />;
      break;
    case "embed":
      body = <EmbedW spec={spec} ctx={ctx} />;
      break;
    case "recipes":
      body = <RecipesW spec={spec} ctx={ctx} />;
      break;
    case "setItems":
      body = <SetItemsW spec={spec} ctx={ctx} />;
      break;
    case "json":
      body = <JsonW spec={spec} ctx={ctx} />;
      break;
    case "clipboard":
      body = <ClipboardW spec={spec} ctx={ctx} />;
      break;
    case "player":
      body = <PlayerW spec={spec} ctx={ctx} />;
      break;
    case "langText":
      body = <LangTextW spec={spec} ctx={ctx} />;
      break;
    case "action":
      body = <ActionW spec={spec} ctx={ctx} />;
      break;
    case "actions":
      body = <ActionsW spec={spec} ctx={ctx} />;
      break;
    case "outfit":
      body = <OutfitW spec={spec} ctx={ctx} />;
      break;
    case "link":
      body = <LinkW spec={spec} ctx={ctx} />;
      break;
    case "range":
      body = <RangeW spec={spec} ctx={ctx} />;
      break;
    case "image":
      body = <ImageW spec={spec} ctx={ctx} />;
      break;
    case "notice":
      body = <NoticeW spec={spec} ctx={ctx} />;
      break;
    case "facts":
      body = <FactsW spec={spec} ctx={ctx} />;
      break;
    case "list":
      body = <ListW spec={spec} ctx={ctx} />;
      break;
    case "variant":
      body = <VariantW spec={spec} ctx={ctx} />;
      break;
  }
  if (!label)
    return (
      <div {...hover} className="flex flex-col gap-[0.8vh] py-[1.2vh]">
        {body}
        {error}
      </div>
    );
  return (
    <FieldRow label={label} hint={hint} status={status} error={error}>
      {body}
    </FieldRow>
  );
});

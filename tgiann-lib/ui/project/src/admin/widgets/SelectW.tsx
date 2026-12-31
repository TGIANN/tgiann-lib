import { type FieldCtx } from "../fieldCtx";
import IconButton from "../fields/IconButton";
import SelectField from "../fields/SelectField";
import { FaArrowUpRightFromSquare } from "../icons";
import { goTo, useAdminDispatch, useAdminSelector, useT } from "../store";
import { useText } from "../text";
import { type FieldSpec } from "../types";
import { getAt } from "../utils";
import { useOptions, withPlaceholder } from "../widgets/options";

export function SelectW({ spec, ctx }: { spec: Extract<FieldSpec, { widget: "select" }>; ctx: FieldCtx }) {
  const t = useT();
  const dispatch = useAdminDispatch();
  const { labelOf } = useText();
  const root = ctx.root ?? ctx.record;
  const job = spec.gradesOf ? String(ctx.get(spec.gradesOf) ?? "") : undefined;
  const listed = useOptions({ ...spec, record: root, job });
  const manage = spec.manage;
  const v = ctx.get(spec.path);
  const value = v === undefined || v === null ? "" : String(v);
  // a picked record of the panel opens in its own tab (the clothe list of a shop, the outfit of a room)
  const recordFile = spec.source?.startsWith("records:") && !spec.valuePath ? spec.source.slice(8) : "";
  const openTab = useAdminSelector((s) => {
    if (!recordFile || value === "" || !s.admin.records[recordFile]?.[value]) return undefined;
    const tabs = s.admin.schema?.tabs ?? [];
    return (tabs.find((x) => x.id === manage?.tab && x.file === recordFile) ?? tabs.find((x) => x.file === recordFile && !x.grid))?.id;
  });
  // a name typed earlier stays shown, the list does not know it
  const options = spec.custom && value !== "" && !listed.some((o) => o.value === value) ? [{ value, label: value }, ...listed] : listed;
  const uses = spec.uses;
  const counted = uses
    ? options.map((o) => ({ ...o, marks: uses.paths.filter((p) => String(getAt(root, p) ?? "") === o.value).length, markIcon: uses.icon }))
    : options;
  const select = (
    <SelectField
      className={openTab ? "min-w-0 flex-1" : ctx.wide ? "w-full" : ctx.row ? "w-[20vh]" : undefined}
      value={value}
      options={withPlaceholder(counted, value, !!spec.none, t("ADMIN_SELECT"))}
      searchPlaceholder={t("ADMIN_SELECT_SEARCH")}
      moreLabel={(count) => t("ADMIN_SELECT_MORE", count)}
      customLabel={spec.custom ? (typed) => t("ADMIN_PICK_CUSTOM", typed) : undefined}
      footer={manage ? { label: t(manage.label), onClick: () => dispatch(goTo({ tab: manage.tab, card: manage.card })) } : undefined}
      onChange={(next) => ctx.set(spec.path, next === "" ? undefined : (options.find((o) => o.value === next)?.raw ?? next))}
    />
  );
  if (!openTab) return select;
  return (
    <span className={ctx.row ? "flex w-[24vh] items-center gap-[0.4vh]" : "flex w-full items-center gap-[0.4vh]"}>
      {select}
      <IconButton icon={FaArrowUpRightFromSquare} label={t("ADMIN_SELECT_OPEN", labelOf(recordFile, value))} onClick={() => dispatch(goTo({ tab: openTab, key: value }))} />
    </span>
  );
}

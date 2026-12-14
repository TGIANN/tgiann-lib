import { useMemo } from "react";
import { type FieldCtx } from "../fieldCtx";
import FieldRow from "../fields/FieldRow";
import { ItemImg } from "../fields/Pickers";
import Switch from "../fields/Switch";
import { useAdminSelector, useT } from "../store";
import { useText } from "../text";
import { type FieldSpec } from "../types";
import { cn, compareTr, namesAt } from "../utils";

/** Records of another file that bring items (shared item sets): a switch per set, its items as chips; a click on an
 *  item leaves it out for this record (kept in the exclude list). Nothing shows while the file has no records. */
export function SetItemsW({ spec, ctx }: { spec: Extract<FieldSpec, { widget: "setItems" }>; ctx: FieldCtx }) {
  const t = useT();
  const records = useAdminSelector((s) => s.admin.records[spec.file]);
  const { labelOf, itemLabel } = useText();
  const picked = (ctx.get(spec.path) as string[] | undefined) ?? [];
  const excluded = (ctx.get(spec.exclude) as string[] | undefined) ?? [];
  const sets = useMemo(
    () =>
      Object.keys(records ?? {})
        .map((key) => ({ key, label: labelOf(spec.file, key), items: namesAt([records![key]], spec.items) }))
        .sort((a, b) => compareTr(a.label, b.label)),
    [records, labelOf, spec.file, spec.items],
  );
  if (sets.length === 0) return null;
  const toggleExclude = (item: string) => ctx.set(spec.exclude, excluded.includes(item) ? excluded.filter((x) => x !== item) : [...excluded, item]);

  return (
    <div className="flex flex-col divide-y divide-[#FFFFFF0F]">
      {sets.map((s) => {
        const on = picked.includes(s.key);
        return (
          <FieldRow
            key={s.key}
            className="py-[1vh]"
            label={s.label}
            hint={t("ADMIN_SET_ITEMS_COUNT", s.items.length)}
            control={<Switch checked={on} label={s.label} onChange={(next) => ctx.set(spec.path, next ? [...picked, s.key] : picked.filter((x) => x !== s.key))} />}
          >
            {on && s.items.length > 0 && (
              <div className="flex flex-col gap-[0.6vh]">
                <span className="text-[1.2vh] text-[#FFFFFF80]">{t("ADMIN_SET_ITEMS_HINT")}</span>
                <div className="flex flex-wrap gap-[0.6vh]">
                  {s.items.map((item) => {
                    const off = excluded.includes(item);
                    return (
                      <button
                        key={item}
                        type="button"
                        aria-pressed={!off}
                        onClick={() => toggleExclude(item)}
                        className={cn(
                          "inline-flex h-[3.2vh] cursor-pointer items-center gap-[0.6vh] rounded-full bg-[#FFFFFF14] pl-[0.4vh] pr-[1.2vh] text-[1.3vh] text-white transition-[background-color,opacity] duration-150 ease-out hover:bg-[#FFFFFF24]",
                          off && "opacity-40 line-through shadow-[inset_0_0_0_0.1vh_#F87171]",
                        )}
                      >
                        <ItemImg item={item} className="size-[2.4vh]" />
                        {itemLabel(item)}
                      </button>
                    );
                  })}
                </div>
              </div>
            )}
          </FieldRow>
        );
      })}
    </div>
  );
}

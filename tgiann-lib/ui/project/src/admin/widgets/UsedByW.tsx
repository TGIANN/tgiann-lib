import { adminApi } from "../api";
import { type FieldCtx } from "../fieldCtx";
import FieldRow from "../fields/FieldRow";
import IconButton from "../fields/IconButton";
import { FaCube, FaPersonWalkingArrowRight } from "../icons";
import { select, useAdminDispatch, useAdminSelector, useT } from "../store";
import { useText } from "../text";
import { type FieldSpec } from "../types";
import { valuesAt } from "../utils";

/** Records of another file that point at this one (stations using a bench preset). */
export function UsedByW({ spec, ctx }: { spec: Extract<FieldSpec, { widget: "usedBy" }>; ctx: FieldCtx }) {
  const t = useT();
  const dispatch = useAdminDispatch();
  const records = useAdminSelector((s) => s.admin.records[spec.file]) ?? {};
  const tabs = useAdminSelector((s) => s.admin.schema?.tabs ?? []);
  const { labelOf } = useText();
  // refPath may walk lists ("stations[].preset"); a list value counts when it holds the key
  const users = Object.keys(records).filter((k) => valuesAt(records[k], spec.refPath).some((v) => v === ctx.key || (Array.isArray(v) && v.includes(ctx.key))));
  const tab = tabs.find((x) => x.file === spec.file);
  if (users.length === 0) return <p className="py-[1.2vh] text-[1.3vh] text-[#FFFFFF80]">{t("ADMIN_USED_BY_NONE")}</p>;
  return (
    <div className="flex flex-col divide-y divide-[#FFFFFF0F]">
      {users.map((k) => (
        <FieldRow
          key={k}
          className="py-[1vh]"
          label={labelOf(spec.file, k)}
          hint={k}
          control={
            <>
              {tab && <IconButton icon={FaCube} label={t("ADMIN_OPEN")} onClick={() => dispatch(select({ tab: tab.id, key: k }))} />}
              {spec.teleportPath && <IconButton icon={FaPersonWalkingArrowRight} label={t("ADMIN_TELEPORT")} onClick={() => void adminApi.teleport(spec.file, k, spec.teleportPath)} />}
            </>
          }
        />
      ))}
    </div>
  );
}

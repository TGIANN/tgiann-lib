import { type FieldCtx } from "../fieldCtx";
import Button from "../fields/Button";
import { FaArrowRight, iconOf } from "../icons";
import { goTo, useAdminDispatch, useT } from "../store";
import { type FieldSpec } from "../types";

/** A button that opens another tab of the panel (and a card in it); gridList: that grid tab shows this record as its price list. */
export function LinkW({ spec, ctx }: { spec: Extract<FieldSpec, { widget: "link" }>; ctx: FieldCtx }) {
  const t = useT();
  const dispatch = useAdminDispatch();
  return (
    <div className={ctx.row ? undefined : "pb-[1vh]"}>
      <Button icon={spec.icon ? iconOf(spec.icon) : FaArrowRight} onClick={() => dispatch(goTo({ tab: spec.tab, card: spec.card, gridList: spec.gridList && ctx.key ? ctx.key : undefined }))}>
        {t(spec.button)}
      </Button>
    </div>
  );
}

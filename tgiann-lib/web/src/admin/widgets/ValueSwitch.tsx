import { useState } from "react";
import { type FieldCtx } from "../fieldCtx";
import Switch from "../fields/Switch";
import { useT } from "../store";
import { type FieldSpec } from "../types";

/** A switch between "off" and a value; turning it back on restores the value it had (a prop model), not the default.
 *  `clear`: off removes the value (a rule that is off has no entries in the data). */
export function ValueSwitch({ spec, ctx }: { spec: Extract<FieldSpec, { widget: "switch" }>; ctx: FieldCtx }) {
  const t = useT();
  const off = spec.clear ? undefined : "off" in spec ? spec.off : false;
  const v = ctx.get(spec.path);
  const [last, setLast] = useState<unknown>(v !== undefined && v !== off ? v : undefined);
  if (v !== undefined && v !== off && v !== last) setLast(v);
  const on = last ?? ("on" in spec ? spec.on : true);
  return <Switch checked={v !== undefined && v !== off} label={spec.label && t(spec.label)} onChange={(next) => ctx.set(spec.path, next ? on : off)} />;
}

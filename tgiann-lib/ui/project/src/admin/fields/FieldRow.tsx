import { memo, type ReactNode } from "react";
import { useHoverHandlers } from "../hover";
import { cn } from "../utils";
import RichText from "./RichText";

interface Props {
  label: string;
  hint?: string;
  control?: ReactNode;
  children?: ReactNode;
  /** save mark next to the label */
  status?: ReactNode;
  /** refusal message under the row */
  error?: ReactNode;
  className?: string;
}

/** One settings row: label + hint left, compact control right, wide content below. */
function FieldRow({ label, hint, control, children, status, error, className }: Props) {
  // a card field's row: hovering it tells an embed preview which setting is looked at
  const hover = useHoverHandlers();
  return (
    <div {...hover} className={cn("flex flex-col gap-[1vh] py-[1.3vh]", className)}>
      <div className="flex items-center justify-between gap-[1.6vh]">
        <span className="flex min-w-0 flex-1 flex-col gap-[0.4vh]">
          <span className="flex items-center gap-[0.8vh] text-[1.45vh] font-medium leading-[1.25] text-white">
            {label}
            {status}
          </span>
          {hint && (
            <span className="text-[1.25vh] leading-[1.4] text-[#FFFFFF80]">
              <RichText text={hint} />
            </span>
          )}
        </span>
        {control && <span className="flex shrink-0 items-center gap-[0.8vh]">{control}</span>}
      </div>
      {children}
      {error}
    </div>
  );
}

export default memo(FieldRow);

/** Inset row list of a card: rows separated by thin lines. */
/** inert: shown but not reachable by mouse or keyboard (a read only record) */
export function SectionBody({ children, className, inert }: { children: ReactNode; className?: string; inert?: boolean }) {
  return <div inert={inert} className={cn("flex flex-col divide-y divide-[#FFFFFF0F] rounded-[1vh] bg-[#00000033] px-[1.6vh]", className)}>{children}</div>;
}

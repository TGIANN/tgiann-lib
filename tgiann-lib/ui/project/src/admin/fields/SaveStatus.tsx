import { memo, useEffect, useState } from "react";
import { FaCheck, FaCircleNotch, FaTriangleExclamation } from "react-icons/fa6";
import { useAdminSelector, useT, type SaveStatus as Status } from "../store";
import { cn } from "../utils";

const SHOW_SAVED_MS = 2500;

/** "saved" shows for a moment after the write, then the mark goes away. */
function useVisible(status: Status | undefined) {
  const [, tick] = useState(0);
  const recent = !!status && (status.state !== "saved" || Date.now() - status.at < SHOW_SAVED_MS);
  useEffect(() => {
    if (!status || status.state !== "saved") return;
    const left = SHOW_SAVED_MS - (Date.now() - status.at);
    if (left <= 0) return;
    const timer = window.setTimeout(() => tick((n) => n + 1), left);
    return () => window.clearTimeout(timer);
  }, [status]);
  return recent;
}

/** Mark next to a field: saving / saved / not saved. */
export const FieldStatus = memo(function FieldStatus({ id }: { id: string }) {
  const t = useT();
  const status = useAdminSelector((s) => s.admin.status[id]);
  const visible = useVisible(status);
  if (!status || !visible) return null;
  if (status.state === "saving") return <FaCircleNotch className="h-[1.3vh] w-[1.3vh] animate-spin text-[#FFFFFF80]" aria-label={t("ADMIN_SAVING")} />;
  if (status.state === "saved") return <FaCheck className="h-[1.3vh] w-[1.3vh] text-accent" aria-label={t("ADMIN_SAVED")} />;
  return <FaTriangleExclamation className="h-[1.3vh] w-[1.3vh] text-[#F87171]" aria-label={t("ADMIN_NOT_SAVED")} />;
});

/** The refusal of the last write of a section, written under its field. */
export const FieldError = memo(function FieldError({ id }: { id: string }) {
  const t = useT();
  const status = useAdminSelector((s) => s.admin.status[id]);
  if (!status || status.state !== "error") return null;
  return (
    <span className="flex items-start gap-[0.6vh] rounded-[0.6vh] bg-[#EF44441A] px-[1vh] py-[0.7vh] text-[1.3vh] leading-[1.4] text-[#FCA5A5]">
      <FaTriangleExclamation className="mt-[0.2vh] h-[1.3vh] w-[1.3vh] shrink-0" aria-hidden="true" />
      {t(status.errKey || "ADMIN_ERR_INVALID")}
    </span>
  );
});

/** State of a whole record for the editor header: saving, saved, or not saved. */
export const RecordStatus = memo(function RecordStatus({ prefix }: { prefix: string }) {
  const t = useT();
  const latest = useAdminSelector((s) => {
    let pick: Status | undefined;
    for (const [id, st] of Object.entries(s.admin.status)) {
      if (!id.startsWith(prefix)) continue;
      // saving beats everything, then an error, then the newest save
      if (!pick || st.state === "saving" || (st.state === "error" && pick.state !== "saving") || (st.at > pick.at && pick.state === "saved")) pick = st;
    }
    return pick;
  });
  const visible = useVisible(latest);
  if (!latest || !visible) return null;
  const tone = latest.state === "error" ? "bg-[#EF444426] text-[#FCA5A5]" : latest.state === "saving" ? "bg-[#FFFFFF14] text-[#FFFFFFCC]" : "bg-accent-soft text-accent";
  return (
    <span className={cn("inline-flex h-[3vh] items-center gap-[0.6vh] rounded-full px-[1.2vh] text-[1.3vh] font-medium", tone)}>
      {latest.state === "saving" ? <FaCircleNotch className="h-[1.2vh] w-[1.2vh] animate-spin" /> : latest.state === "saved" ? <FaCheck className="h-[1.2vh] w-[1.2vh]" /> : <FaTriangleExclamation className="h-[1.2vh] w-[1.2vh]" />}
      {t(latest.state === "saving" ? "ADMIN_SAVING" : latest.state === "saved" ? "ADMIN_SAVED" : "ADMIN_NOT_SAVED")}
    </span>
  );
});

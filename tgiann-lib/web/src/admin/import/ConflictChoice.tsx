import type { IconType } from "react-icons";
import { FaArrowsRotate, FaForward, FaListCheck } from "../icons";
import { useT } from "../store";
import type { ImportConflict } from "../types";

export type DuplicateMode = "replace" | "skip" | "pick";

function Choice({ icon: Icon, title, desc, onClick }: { icon: IconType; title: string; desc: string; onClick: () => void }) {
  return (
    <button
      type="button"
      onClick={onClick}
      className="flex w-full cursor-pointer items-center gap-[1.4vh] rounded-[0.9vh] bg-[#181818] px-[1.6vh] py-[1.4vh] text-left shadow-[0_0_0_0.1vh_rgba(255,255,255,0.06)] transition-[background-color,transform,translate,scale,rotate] duration-150 ease-out hover:bg-[#222222] active:scale-99"
    >
      <span className="flex size-[4.4vh] shrink-0 items-center justify-center rounded-full bg-accent-soft text-accent-text">
        <Icon className="h-[1.8vh] w-[1.8vh]" aria-hidden="true" />
      </span>
      <span className="flex min-w-0 flex-col gap-[0.4vh]">
        <span className="text-[1.55vh] font-semibold leading-[1.2] text-white">{title}</span>
        <span className="text-[1.3vh] leading-[1.4] text-[#FFFFFF8C]">{desc}</span>
      </span>
    </button>
  );
}

/** First step when imported names already exist (like Windows' "Replace or skip files"). */
export default function ConflictChoice({ conflicts, onChoose, onBack }: { conflicts: ImportConflict[]; onChoose: (mode: DuplicateMode) => void; onBack: () => void }) {
  const t = useT();
  return (
    <>
      <div className="flex flex-col gap-[0.8vh]">
        <span className="text-[1.9vh] font-semibold leading-[1.2] text-white">{t("ADMIN_IMPORT_CONFLICT_TITLE", conflicts.length)}</span>
        <p className="text-[1.35vh] leading-[1.5] text-[#FFFFFF99]">{t("ADMIN_IMPORT_CONFLICT_DESC")}</p>
      </div>
      <div className="flex flex-col gap-[0.8vh]">
        <Choice icon={FaArrowsRotate} title={t("ADMIN_IMPORT_REPLACE_ALL")} desc={t("ADMIN_IMPORT_REPLACE_ALL_DESC", conflicts.length)} onClick={() => onChoose("replace")} />
        <Choice icon={FaForward} title={t("ADMIN_IMPORT_SKIP_ALL")} desc={t("ADMIN_IMPORT_SKIP_ALL_DESC", conflicts.length)} onClick={() => onChoose("skip")} />
        <Choice icon={FaListCheck} title={t("ADMIN_IMPORT_DECIDE")} desc={t("ADMIN_IMPORT_DECIDE_DESC")} onClick={() => onChoose("pick")} />
      </div>
      <div className="flex justify-start">
        <button type="button" onClick={onBack} className="cursor-pointer text-[1.35vh] text-[#FFFFFF8C] transition-[color] duration-150 hover:text-white">
          {t("ADMIN_IMPORT_BACK_TO_TEXT")}
        </button>
      </div>
    </>
  );
}

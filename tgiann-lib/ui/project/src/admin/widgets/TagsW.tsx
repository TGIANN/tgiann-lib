import { useState } from "react";
import { type FieldCtx } from "../fieldCtx";
import { FaXmark } from "../icons";
import { useT } from "../store";
import { type FieldSpec } from "../types";
import { cn } from "../utils";

/** Free names typed one by one (command names, vehicle models): Enter or comma adds, the chip's x removes. */
export function TagsW({ spec, ctx }: { spec: Extract<FieldSpec, { widget: "tags" }>; ctx: FieldCtx }) {
  const t = useT();
  const [draft, setDraft] = useState("");
  const list = ((ctx.get(spec.path) as unknown[] | undefined) ?? []).map(String);
  const max = spec.max ?? 50;
  const add = () => {
    const value = draft.trim().replace(/\s+/g, "");
    setDraft("");
    if (!value || list.includes(value) || list.length >= max) return;
    ctx.set(spec.path, [...list, value]);
  };
  return (
    <div className={cn("flex min-h-[4vh] flex-wrap items-center gap-[0.6vh] rounded-[0.6vh] border border-[#FFFFFF14] bg-[#1c1c1c] px-[0.6vh] py-[0.5vh]", ctx.row ? "w-[28vh]" : "w-full")}>
      {list.map((v) => (
        <span key={v} className={cn("inline-flex h-[2.8vh] items-center gap-[0.4vh] rounded-full bg-[#FFFFFF14] pl-[1vh] pr-[0.3vh] text-[1.3vh] text-white", spec.mono && "font-mono text-[1.2vh]")}>
          {v}
          <button
            type="button"
            aria-label={t("ADMIN_REMOVE")}
            onClick={() => ctx.set(spec.path, list.filter((x) => x !== v))}
            className="flex size-[2.1vh] cursor-pointer items-center justify-center rounded-full text-[#FFFFFF99] transition-[background-color,color] duration-150 ease-out hover:bg-[#FFFFFF26] hover:text-white"
          >
            <FaXmark className="h-[1vh] w-[1vh]" aria-hidden="true" />
          </button>
        </span>
      ))}
      {list.length < max && (
        <input
          value={draft}
          maxLength={spec.itemMax ?? 64}
          placeholder={t(spec.placeholder ?? "ADMIN_TAGS_PLACEHOLDER")}
          onChange={(e) => setDraft(e.target.value)}
          onBlur={add}
          onKeyDown={(e) => {
            if (e.key === "Enter" || e.key === ",") {
              e.preventDefault();
              add();
            } else if (e.key === "Backspace" && draft === "" && list.length > 0) {
              ctx.set(spec.path, list.slice(0, -1));
            }
          }}
          className={cn("min-w-[10vh] flex-1 px-[0.6vh] text-[1.4vh] text-white placeholder:text-[#FFFFFF4D]", spec.mono && "font-mono text-[1.3vh]")}
        />
      )}
    </div>
  );
}

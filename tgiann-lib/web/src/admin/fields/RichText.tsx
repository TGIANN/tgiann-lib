import { Fragment, memo, useState } from "react";
import { FaCheck, FaCopy } from "../icons";
import { setFilter, setTab, useAdminDispatch, useT } from "../store";
import { copyText } from "../../functions/copyText";

// [text](tab:<tab id>) or [text](tab:<tab id>/<sub list or settings group>), and `code` (a command to copy)
const TOKEN = /\[([^\]]+)\]\(tab:([\w-]+)(?:\/([\w-]+))?\)|`([^`]+)`/g;

type Part = string | { label: string; tab: string; group?: string } | { code: string };

/** A command in a hint: mono text with a copy button (a check for a moment after copying). */
function CodeChip({ code }: { code: string }) {
  const t = useT();
  const [copied, setCopied] = useState(false);
  return (
    <span className="mx-[0.2vh] inline-flex items-center gap-[0.4vh] rounded-[0.5vh] bg-[#FFFFFF14] py-[0.1vh] pl-[0.7vh] pr-[0.3vh] align-middle font-mono text-[1.2vh] text-white">
      {code}
      <button
        type="button"
        aria-label={t("ADMIN_COPY")}
        data-tip={t(copied ? "ADMIN_COPIED" : "ADMIN_COPY")}
        onClick={(e) => {
          e.stopPropagation();
          if (!copyText(code)) return;
          setCopied(true);
          window.setTimeout(() => setCopied(false), 1500);
        }}
        className="flex size-[2vh] cursor-pointer items-center justify-center rounded-[0.4vh] text-[#FFFFFF99] transition-[background-color,color] duration-150 ease-out hover:bg-[#FFFFFF26] hover:text-white"
      >
        {copied ? <FaCheck className="h-[1vh] w-[1vh] text-accent" aria-hidden="true" /> : <FaCopy className="h-[1vh] w-[1vh]" aria-hidden="true" />}
      </button>
    </span>
  );
}

/** Hint / description text: [text](tab:id) parts open that tab (and its group), `code` parts get a copy button. */
function RichText({ text }: { text: string }) {
  const dispatch = useAdminDispatch();
  const parts: Part[] = [];
  let last = 0;
  for (const m of text.matchAll(TOKEN)) {
    const at = m.index ?? 0;
    if (at > last) parts.push(text.slice(last, at));
    parts.push(m[4] !== undefined ? { code: m[4] } : { label: m[1], tab: m[2], group: m[3] });
    last = at + m[0].length;
  }
  if (last === 0) return <>{text}</>;
  if (last < text.length) parts.push(text.slice(last));
  return (
    <>
      {parts.map((p, i) =>
        typeof p === "string" ? (
          <Fragment key={i}>{p}</Fragment>
        ) : "code" in p ? (
          <CodeChip key={i} code={p.code} />
        ) : (
          <button
            key={i}
            type="button"
            onClick={() => dispatch(p.group ? setFilter({ tab: p.tab, value: p.group }) : setTab(p.tab))}
            className="cursor-pointer text-accent underline decoration-[#36ff9f66] underline-offset-[0.3vh] transition-[color] duration-150 ease-out hover:text-white"
          >
            {p.label}
          </button>
        ),
      )}
    </>
  );
}

export default memo(RichText);

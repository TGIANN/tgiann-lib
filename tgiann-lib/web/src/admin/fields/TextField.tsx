import { memo, useRef, useState } from "react";
import { FaMagnifyingGlass } from "../icons";
import { cn } from "../utils";

interface Props {
  value: string;
  onCommit: (value: string) => void;
  placeholder?: string;
  search?: boolean;
  /** commit every keystroke (search boxes) */
  live?: boolean;
  maxLength?: number;
  mono?: boolean;
  className?: string;
}

/** Commits on blur, Enter or after 800 ms of typing; Esc reverts. */
function TextField({ value, onCommit, placeholder, search, live, maxLength, mono, className }: Props) {
  const [local, setLocal] = useState(value);
  const [seen, setSeen] = useState(value);
  const timer = useRef<number | null>(null);

  if (seen !== value) {
    setSeen(value);
    setLocal(value);
  }

  const commit = (raw: string) => {
    if (timer.current) window.clearTimeout(timer.current);
    timer.current = null;
    if (raw !== value) onCommit(raw);
  };

  return (
    <div className={cn("flex h-[4vh] w-[28vh] items-center rounded-[0.6vh] border border-[#FFFFFF14] bg-[#1c1c1c] px-[1.2vh]", className)}>
      <input
        value={local}
        placeholder={placeholder}
        maxLength={maxLength}
        onChange={(e) => {
          setLocal(e.target.value);
          if (live) return onCommit(e.target.value);
          if (timer.current) window.clearTimeout(timer.current);
          const raw = e.target.value;
          timer.current = window.setTimeout(() => commit(raw), 800);
        }}
        onBlur={() => !live && commit(local)}
        onKeyDown={(e) => {
          if (e.key === "Enter" && !live) commit(local);
          if (e.key === "Escape" && local !== value) {
            e.preventDefault();
            e.stopPropagation();
            setLocal(value);
          }
        }}
        className={cn("w-full min-w-0 text-[1.4vh] text-white placeholder:text-[#FFFFFF4D]", mono && "font-mono text-[1.3vh]")}
      />
      {search && <FaMagnifyingGlass className="ml-[0.8vh] h-[1.4vh] w-[1.4vh] text-[#FFFFFF66]" aria-hidden="true" />}
    </div>
  );
}

export default memo(TextField);

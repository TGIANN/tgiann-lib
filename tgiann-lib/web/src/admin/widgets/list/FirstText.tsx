import { useRef, useState } from "react";
import { cn } from "../../utils";

/** The first text of a new row (a Discord role id): Enter or leaving the box with a value adds the row, Esc or an
 *  empty box cancels. The row never exists with an empty value the server would refuse. */
export default function FirstText({ placeholder, maxLength, mono, onDone }: { placeholder?: string; maxLength?: number; mono?: boolean; onDone: (value: string) => void }) {
  const [value, setValue] = useState("");
  const done = useRef(false);
  const finish = (v: string) => {
    if (done.current) return;
    done.current = true;
    onDone(v.trim());
  };
  return (
    <div className="flex h-[4vh] w-[28vh] items-center rounded-[0.6vh] border border-[#FFFFFF14] bg-[#1c1c1c] px-[1.2vh]">
      <input
        autoFocus
        value={value}
        placeholder={placeholder}
        maxLength={maxLength}
        onChange={(e) => setValue(e.target.value)}
        onBlur={() => finish(value)}
        onKeyDown={(e) => {
          if (e.key === "Enter") finish(value);
          if (e.key === "Escape") {
            e.preventDefault();
            e.stopPropagation();
            finish("");
          }
        }}
        className={cn("w-full min-w-0 text-[1.4vh] text-white placeholder:text-[#FFFFFF4D]", mono && "font-mono text-[1.3vh]")}
      />
    </div>
  );
}

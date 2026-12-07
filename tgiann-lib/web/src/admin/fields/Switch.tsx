import { memo } from "react";
import { cn } from "../utils";

interface Props {
  checked: boolean;
  onChange: (checked: boolean) => void;
  disabled?: boolean;
  label?: string;
  size?: "md" | "sm";
}

/** Thumb slides with translate (compositor, no layout per frame). */
function Switch({ checked, onChange, disabled, label, size = "md" }: Props) {
  const sm = size === "sm";
  return (
    <button
      type="button"
      role="switch"
      aria-checked={checked}
      aria-label={label}
      disabled={disabled}
      onClick={(e) => {
        e.stopPropagation();
        onChange(!checked);
      }}
      className={cn(
        "relative shrink-0 cursor-pointer rounded-full transition-[background-color] duration-150 ease-out disabled:cursor-not-allowed disabled:opacity-40",
        sm ? "h-[2.2vh] w-[4vh]" : "h-[2.8vh] w-[5vh]",
        checked ? "bg-accent" : "bg-[#3a3a3a]",
      )}
    >
      <span
        className={cn(
          "absolute rounded-full transition-[translate,background-color] duration-150 ease-out",
          sm ? "top-[0.3vh] left-[0.3vh] size-[1.6vh]" : "top-[0.4vh] left-[0.4vh] size-[2vh]",
          checked ? (sm ? "translate-x-[1.8vh]" : "translate-x-[2.2vh]") : "translate-x-0",
          checked ? "bg-accent-text" : "bg-[#FFFFFFCC]",
        )}
      />
    </button>
  );
}

export default memo(Switch);

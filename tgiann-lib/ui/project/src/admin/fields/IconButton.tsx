import { memo } from "react";
import type { IconType } from "react-icons";
import { cn } from "../utils";

interface Props {
  icon: IconType;
  label: string;
  onClick: () => void;
  tone?: "neutral" | "danger";
  disabled?: boolean;
  className?: string;
}

const tones = {
  neutral: "text-[#FFFFFFB2] hover:bg-[#FFFFFF1A] hover:text-white",
  danger: "text-[#FFFFFF99] hover:bg-[#EF444426] hover:text-[#F87171]",
};

/** Icon-only action; its name shows in the tooltip (data-tip, TooltipHost). */
function IconButton({ icon: Icon, label, onClick, tone = "neutral", disabled, className }: Props) {
  return (
    <button
      type="button"
      aria-label={label}
      data-tip={label}
      disabled={disabled}
      onClick={(e) => {
        e.stopPropagation();
        onClick();
      }}
      className={cn(
        "flex size-[4vh] shrink-0 cursor-pointer items-center justify-center rounded-[0.6vh] bg-[#FFFFFF0D] transition-[background-color,color,transform,translate,scale,rotate] duration-150 ease-out active:scale-94 disabled:cursor-not-allowed disabled:opacity-40",
        tones[tone],
        className,
      )}
    >
      <Icon className="h-[1.6vh] w-[1.6vh]" aria-hidden="true" />
    </button>
  );
}

export default memo(IconButton);

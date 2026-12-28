import { memo, type ReactNode } from "react";
import type { IconType } from "react-icons";
import { FaCircleNotch } from "react-icons/fa6";
import { cn } from "../utils";

interface Props {
  children: ReactNode;
  onClick: () => void;
  icon?: IconType;
  variant?: "primary" | "secondary" | "ghost" | "danger";
  disabled?: boolean;
  /** a running job: a turning ring replaces the icon and the button waits */
  busy?: boolean;
  /** why it cannot be pressed now, shown while disabled */
  disabledTip?: string;
  className?: string;
}

const variants = {
  primary: "bg-accent text-accent-text font-bold hover:bg-accent-hover",
  secondary: "bg-[#222222] text-white hover:bg-[#333333]",
  ghost: "bg-[#FFFFFF0F] text-[#FFFFFFCC] hover:bg-[#FFFFFF1F] hover:text-white",
  danger: "bg-[#DC2626] text-white font-semibold hover:bg-[#B91C1C]",
};

function Button({ children, onClick, icon: Icon, variant = "secondary", disabled, busy, disabledTip, className }: Props) {
  const button = (
    <button
      type="button"
      disabled={disabled || busy}
      aria-busy={busy || undefined}
      onClick={onClick}
      className={cn(
        "inline-flex h-[4vh] shrink-0 cursor-pointer items-center justify-center gap-[0.8vh] rounded-[0.6vh] px-[1.6vh] text-[1.4vh] font-medium",
        "transition-[background-color,color,transform,translate,scale,rotate] duration-150 ease-out active:scale-97",
        variants[variant],
        disabled && "cursor-not-allowed opacity-40 active:translate-none active:scale-none active:rotate-none",
        busy && "cursor-wait active:translate-none active:scale-none active:rotate-none",
        // a disabled button gets no mouse events: the tip hangs on what is around it
        disabled && disabledTip && "pointer-events-none",
        className,
      )}
    >
      {busy ? <FaCircleNotch className="h-[1.5vh] w-[1.5vh] animate-spin" aria-hidden="true" /> : Icon && <Icon className="h-[1.5vh] w-[1.5vh]" aria-hidden="true" />}
      <span className="whitespace-nowrap">{children}</span>
    </button>
  );
  return disabledTip ? (
    <span className="flex shrink-0 cursor-not-allowed" data-tip={disabled ? disabledTip : undefined}>
      {button}
    </span>
  ) : (
    button
  );
}

export default memo(Button);

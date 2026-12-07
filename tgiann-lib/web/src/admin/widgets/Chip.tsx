import { type ReactNode } from "react";
import { cn } from "../utils";

export function Chip({ active, onClick, children, tip, icon }: { active: boolean; onClick: () => void; children: ReactNode; tip?: string; icon?: ReactNode }) {
  return (
    <button
      type="button"
      data-tip={tip}
      onClick={onClick}
      className={cn(
        "inline-flex h-[3.2vh] cursor-pointer items-center gap-[0.6vh] rounded-full px-[1.2vh] text-[1.3vh] font-medium transition-[background-color,color] duration-150 ease-out",
        active ? "bg-accent-soft text-accent" : "bg-[#FFFFFF14] text-[#FFFFFFB2] hover:bg-[#FFFFFF24]",
      )}
    >
      {icon}
      {children}
    </button>
  );
}

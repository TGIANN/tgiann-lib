import { memo, type ReactNode } from "react";
import { cn } from "../utils";

const tones = {
  neutral: "bg-[#FFFFFF14] text-[#FFFFFFCC]",
  accent: "bg-accent-soft text-accent",
  bad: "bg-[#EF444426] text-[#F87171]",
};

function Badge({ children, tone = "neutral", className }: { children: ReactNode; tone?: keyof typeof tones; className?: string }) {
  return <span className={cn("inline-flex h-[2.4vh] items-center whitespace-nowrap rounded-full px-[1vh] text-[1.2vh] font-medium", tones[tone], className)}>{children}</span>;
}

export default memo(Badge);

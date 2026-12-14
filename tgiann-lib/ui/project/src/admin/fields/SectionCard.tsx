import { memo, type ReactNode } from "react";
import type { IconType } from "react-icons";
import { FaChevronDown } from "../icons";
import { cn } from "../utils";
import RichText from "./RichText";

interface Props {
  id?: string;
  icon: IconType;
  title: string;
  description?: string;
  action?: ReactNode;
  children?: ReactNode;
  className?: string;
  /** with onToggle the header opens / closes the body (a chevron shows the state) */
  open?: boolean;
  onToggle?: () => void;
}

/** Card with an icon box, the title and one sentence of what it does under it. */
function SectionCard({ id, icon: Icon, title, description, action, children, className, open = true, onToggle }: Props) {
  return (
    <section id={id} className={cn("flex flex-col gap-[1.4vh] rounded-[1.2vh] bg-[#181818] p-[1.6vh] shadow-[0_0_0_0.1vh_rgba(255,255,255,0.07)]", className)}>
      <header className={cn("flex items-center justify-between gap-[1.4vh]", onToggle && "cursor-pointer")} onClick={onToggle} aria-expanded={onToggle ? open : undefined}>
        <div className="flex min-w-0 items-center gap-[1.4vh]">
          <span className="flex size-[4.2vh] shrink-0 items-center justify-center rounded-[0.8vh] bg-accent-soft text-accent">
            <Icon className="h-[1.8vh] w-[1.8vh]" aria-hidden="true" />
          </span>
          <div className="flex min-w-0 flex-col justify-center gap-[0.5vh]">
            <span className="text-[1.6vh] font-semibold leading-none text-white">{title}</span>
            {description && (
              <span className="text-[1.3vh] leading-[1.4] text-[#FFFFFF80]">
                <RichText text={description} />
              </span>
            )}
          </div>
        </div>
        {(action || onToggle) && (
          <div className="flex shrink-0 items-center gap-[0.8vh]">
            {/* header actions (a switch) never open / close the card */}
            {action && (
              <div className="flex items-center gap-[0.8vh]" onClick={(e) => e.stopPropagation()}>
                {action}
              </div>
            )}
            {onToggle && <FaChevronDown className={cn("h-[1.3vh] w-[1.3vh] text-[#FFFFFF80] transition-[transform,translate,scale,rotate] duration-150", open && "rotate-180")} aria-hidden="true" />}
          </div>
        )}
      </header>
      {open && children}
    </section>
  );
}

export default memo(SectionCard);

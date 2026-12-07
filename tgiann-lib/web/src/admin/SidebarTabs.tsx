import { memo } from "react";
import { AnimatePresence, motion } from "framer-motion";
import { iconOf } from "./icons";
import { setTab, useAdminDispatch, useT } from "./store";
import type { TabSpec } from "./types";
import { cn } from "./utils";
import SidebarFilters, { SubRow, subListOpen } from "./SidebarFilters";

/** A main sidebar button: a tab, or a folder of tabs */
export function TabButton({ icon, label, active, onClick, badge }: { icon: string | undefined; label: string; active: boolean; onClick: () => void; badge?: number }) {
  const Icon = iconOf(icon);
  return (
    <button
      type="button"
      onClick={onClick}
      aria-current={active ? "page" : undefined}
      className={cn(
        "flex h-[5vh] cursor-pointer items-center gap-[1.2vh] rounded-[0.9vh] px-[1.4vh] text-left transition-[background-color,color] duration-150 ease-out",
        active ? "bg-accent-soft text-accent" : "text-[#FFFFFFB2] hover:bg-[#FFFFFF0D] hover:text-white",
      )}
    >
      <Icon className="h-[1.8vh] w-[1.8vh]" aria-hidden="true" />
      <span className={cn("min-w-0 flex-1 truncate text-[1.55vh] leading-[1.2]", active ? "font-semibold" : "font-medium")}>{label}</span>
      {!!badge && badge > 0 && (
        <span className="shrink-0 rounded-full bg-[#EF4444] px-[0.7vh] py-[0.15vh] font-mono text-[1.1vh] font-bold leading-[1.3] text-white">{badge > 99 ? "99+" : badge}</span>
      )}
    </button>
  );
}

/** Tabs sharing a folder: one button that opens the first of them, the tabs as sub rows while one of them is shown */
function SidebarFolder({ folder, tabs, activeId }: { folder: NonNullable<TabSpec["folder"]>; tabs: TabSpec[]; activeId: string }) {
  const t = useT();
  const dispatch = useAdminDispatch();
  const shown = tabs.some((x) => x.id === activeId);
  return (
    <div className="flex flex-col">
      <TabButton icon={folder.icon} label={t(folder.label)} active={shown} onClick={() => !shown && dispatch(setTab(tabs[0].id))} />
      <AnimatePresence initial={false}>
        {shown && (
          <motion.div key="tabs" {...subListOpen} className="overflow-hidden">
            <div className="ml-[2.3vh] flex flex-col gap-[0.2vh] border-l border-[#FFFFFF14] py-[0.4vh] pl-[1vh]">
              {tabs.map((x) => (
                <div key={x.id} className="flex flex-col">
                  <SubRow icon={x.icon} label={t(x.label)} active={x.id === activeId} onClick={() => dispatch(setTab(x.id))} />
                  <SidebarFilters tab={x} shown={x.id === activeId} />
                </div>
              ))}
            </div>
          </motion.div>
        )}
      </AnimatePresence>
    </div>
  );
}

export default memo(SidebarFolder);

import { memo } from "react";
import { AnimatePresence, motion } from "framer-motion";
import { iconOf } from "./icons";
import { setFilter, useAdminDispatch, useAdminSelector, useT } from "./store";
import { groupOf, groupParents, type TabSpec } from "./types";
import { cn } from "./utils";
import { useOptions } from "./widgets/options";

export const subListOpen = {
  initial: { height: 0, opacity: 0 },
  animate: { height: "auto", opacity: 1 },
  exit: { height: 0, opacity: 0 },
  transition: { duration: 0.18, ease: [0.2, 0, 0, 1] as const },
};

/** One row of a sidebar sub list (a filter, a settings group, a tab of a folder) */
export function SubRow({ icon, label, active, onClick }: { icon?: string; label: string; active: boolean; onClick: () => void }) {
  const Icon = icon ? iconOf(icon) : null;
  return (
    <button
      type="button"
      aria-current={active ? "true" : undefined}
      onClick={onClick}
      className={cn(
        "flex h-[3.4vh] w-full cursor-pointer items-center gap-[1vh] rounded-[0.7vh] px-[1vh] text-left transition-[background-color,color] duration-150 ease-out",
        active ? "bg-[#FFFFFF14] text-white" : "text-[#FFFFFF99] hover:bg-[#FFFFFF0D] hover:text-white",
      )}
    >
      {Icon && <Icon className={cn("h-[1.3vh] w-[1.3vh] shrink-0", active && "text-accent")} aria-hidden="true" />}
      <span className={cn("truncate text-[1.35vh] leading-[1.2]", active ? "font-semibold" : "font-medium")}>{label}</span>
    </button>
  );
}

/** A settings tab's groups under one parent ("" = the top); a group with groups under it opens them while it or one of
 *  them is picked. A group without cards of its own opens its first group instead. */
function GroupRows({ tab, parent, value }: { tab: TabSpec; parent: string; value: string | undefined }) {
  const t = useT();
  const dispatch = useAdminDispatch();
  const groups = tab.groups ?? [];
  const open = new Set([value, ...(value ? groupParents(tab, value).map((g) => g.id) : [])]);
  const pick = (id: string) => {
    const first = groups.find((g) => g.parent === id);
    const own = tab.cards.some((c) => c.group === id);
    dispatch(setFilter({ tab: tab.id, value: !own && first ? first.id : id }));
  };
  return (
    <div className="flex flex-col gap-[0.2vh]">
      {groups
        .filter((g) => (g.parent ?? "") === parent)
        .map((g) => {
          const nested = groups.some((x) => x.parent === g.id);
          return (
            <div key={g.id} className="flex flex-col">
              <SubRow icon={g.icon} label={t(g.label)} active={g.id === value} onClick={() => pick(g.id)} />
              {nested && (
                <AnimatePresence initial={false}>
                  {open.has(g.id) && (
                    <motion.div key="groups" {...subListOpen} className="overflow-hidden">
                      <div className="ml-[1.6vh] border-l border-[#FFFFFF14] py-[0.4vh] pl-[1vh]">
                        <GroupRows tab={tab} parent={g.id} value={value} />
                      </div>
                    </motion.div>
                  )}
                </AnimatePresence>
              )}
            </div>
          );
        })}
    </div>
  );
}

/** The sub lists of a tab (list.filter, or a settings tab's groups) under its sidebar button; they open while the tab is shown. */
function SidebarFilters({ tab, shown }: { tab: TabSpec; shown: boolean }) {
  const t = useT();
  const dispatch = useAdminDispatch();
  const filter = tab.list?.filter;
  const options = useOptions({ options: filter?.options, source: filter?.source });
  const picked = useAdminSelector((s) => s.admin.filter[tab.id]);
  // a records tab shows its groups in the editor header, not here
  const settings = useAdminSelector((s) => s.admin.schema?.files[tab.file]?.kind === "settings");
  const groups = settings ? tab.groups : undefined;
  if (!filter && !groups?.length) return null;

  const rows = [{ value: "", label: t("ADMIN_FILTER_ALL"), icon: undefined as string | undefined }, ...options];
  return (
    <AnimatePresence initial={false}>
      {shown && (
        <motion.div key="filters" {...subListOpen} className="overflow-hidden">
          <div className="ml-[2.3vh] flex flex-col gap-[0.2vh] border-l border-[#FFFFFF14] py-[0.4vh] pl-[1vh]">
            {groups?.length ? (
              <GroupRows tab={tab} parent="" value={groupOf(tab, picked)} />
            ) : (
              rows.map((o) => (
                <SubRow
                  key={o.value || "*"}
                  icon={o.icon}
                  label={o.label}
                  active={o.value === (picked ?? "")}
                  onClick={() => dispatch(setFilter({ tab: tab.id, value: o.value }))}
                />
              ))
            )}
          </div>
        </motion.div>
      )}
    </AnimatePresence>
  );
}

export default memo(SidebarFilters);

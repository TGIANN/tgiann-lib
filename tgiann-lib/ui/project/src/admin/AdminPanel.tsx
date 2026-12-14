import { useEffect, useRef, useState } from "react";
import { AnimatePresence, motion } from "framer-motion";
import "./admin.css";
import { adminApi } from "./api";
import { FaXmark, iconOf } from "./icons";
import { close, dropToast, setTab, switchResource, tFrom, useAdminDispatch, useAdminSelector, useT, type Slot } from "./store";
import type { Lookups, TabSpec } from "./types";
import { cn } from "./utils";
import TabView from "./TabView";
import { TooltipHost } from "./fields/Dialogs";
import SidebarFilters from "./SidebarFilters";
import SidebarFolder, { TabButton } from "./SidebarTabs";
import GlobalSearch from "./GlobalSearch";
import SidePreviewControls from "./SidePreviewControls";

const enter = {
  initial: { opacity: 0, y: "1vh" },
  animate: { opacity: 1, y: 0 },
  exit: { opacity: 0, y: "-0.6vh", transition: { duration: 0.18, ease: "easeOut" as const } },
  transition: { type: "spring" as const, duration: 0.4, bounce: 0 },
};

function Toasts() {
  const dispatch = useAdminDispatch();
  const toasts = useAdminSelector((s) => s.admin.toasts);
  useEffect(() => {
    if (toasts.length === 0) return;
    const id = toasts[0].id;
    const timer = window.setTimeout(() => dispatch(dropToast(id)), 4500);
    return () => window.clearTimeout(timer);
  }, [toasts, dispatch]);
  return (
    <div className="pointer-events-none absolute bottom-[3vh] left-1/2 flex flex-col items-center gap-[0.8vh]" style={{ transform: "translateX(-50%)" }}>
      <AnimatePresence>
        {toasts.map((x) => (
          <motion.div
            key={x.id}
            {...enter}
            className={cn(
              "rounded-[0.9vh] px-[1.8vh] py-[1.2vh] text-[1.45vh]",
              x.tone === "info" ? "bg-[#1c1c1c] text-white shadow-[0_0_0_0.1vh_rgba(255,255,255,0.14)]" : "bg-[#2a1414] text-[#FCA5A5] shadow-[0_0_0_0.1vh_rgba(239,68,68,0.4)]",
            )}
          >
            {x.text}
          </motion.div>
        ))}
      </AnimatePresence>
    </div>
  );
}

/** The panel covers the screen: while the cursor sits outside it (the frame around it), it fades so the game behind
 *  can be seen. Moving back onto the panel brings it back. */
const PEEK_OPACITY = 0.1;

/** width the panel leaves free on the right for a sidePreview tab, and where the middle of it is (0-1 of the screen) */
const SIDE_FREE_VH = 60;
function sidePreviewX() {
  return 1 - ((SIDE_FREE_VH + 1.5) / 2 / 100) * (window.innerHeight / window.innerWidth);
}

function usePeek(card: React.RefObject<HTMLDivElement | null>, off: boolean) {
  const [peek, setPeek] = useState(false);
  useEffect(() => {
    if (off) return setPeek(false);
    const onMove = (e: PointerEvent) => {
      const rect = card.current?.getBoundingClientRect();
      if (!rect) return;
      setPeek(e.clientX < rect.left || e.clientX > rect.right || e.clientY < rect.top || e.clientY > rect.bottom);
    };
    window.addEventListener("pointermove", onMove);
    return () => window.removeEventListener("pointermove", onMove);
  }, [card, off]);
  return peek;
}

/** The count pill of a tab (tab.badge): a number in a script lookup. */
function badgeOf(tab: TabSpec, lookups: Lookups) {
  if (!tab.badge) return undefined;
  const n = Number(lookups.custom[tab.badge.lookup]?.[tab.badge.key ?? tab.id] ?? 0);
  return Number.isFinite(n) ? n : undefined;
}

/** Tabs of a resource of the panel that is not on screen (a member, or the host while a member is): a click opens it. */
function OffscreenTabs({ slot, coreLang, onOpen }: { slot: Slot; coreLang: Record<string, string>; onOpen: (tab: string) => void }) {
  const lang = { ...coreLang, ...slot.scriptLang };
  return (
    <>
      {slot.schema.tabs.map((item) => {
        // a folder shows as its button, opening its first tab
        if (item.folder && slot.schema.tabs.find((x) => x.folder?.id === item.folder!.id) !== item) return null;
        const icon = item.folder?.icon ?? item.icon;
        const label = tFrom(lang, item.folder?.label ?? item.label);
        return <TabButton key={item.id} icon={icon} label={label} active={false} badge={badgeOf(item, slot.lookups)} onClick={() => onOpen(item.id)} />;
      })}
    </>
  );
}

/** A small title over the tabs of each member resource. */
function MemberHeader({ title, icon }: { title: string; icon?: string }) {
  const Icon = iconOf(icon);
  return (
    <div className="mt-[1.2vh] flex items-center gap-[0.8vh] border-t border-[#FFFFFF14] px-[1vh] pb-[0.4vh] pt-[1.4vh]">
      <Icon className="h-[1.3vh] w-[1.3vh] text-[#FFFFFF59]" aria-hidden="true" />
      <span className="truncate text-[1.15vh] font-semibold uppercase tracking-[0.08em] text-[#FFFFFF59]">{title}</span>
    </div>
  );
}

/** Admin lib panel of the script whose schema is loaded: always the large centered panel; world edits run in the world. */
export default function AdminPanel() {
  const t = useT();
  const dispatch = useAdminDispatch();
  const schema = useAdminSelector((s) => s.admin.schema);
  const tabId = useAdminSelector((s) => s.admin.tab);
  const minimized = useAdminSelector((s) => s.admin.minimized);
  const resource = useAdminSelector((s) => s.admin.resource);
  const host = useAdminSelector((s) => s.admin.host);
  const members = useAdminSelector((s) => s.admin.members);
  const order = useAdminSelector((s) => s.admin.order);
  const coreLang = useAdminSelector((s) => s.admin.coreLang);
  const lookups = useAdminSelector((s) => s.admin.lookups);
  const tabs = schema?.tabs ?? [];
  const tab = tabs.find((x) => x.id === tabId) ?? tabs[0];
  const card = useRef<HTMLDivElement>(null);
  const side = !!tab?.sidePreview;
  const peek = usePeek(card, side);
  const shownTab = schema && tab && !minimized ? tab.id : null;

  // the script learns which tab is on screen (a side preview ped stands right of the panel while one is); two resources
  // of one panel may both have a tab "settings", so a switch of resource tells the new script too
  useEffect(() => {
    void adminApi.tab(shownTab, shownTab && side ? sidePreviewX() : undefined);
  }, [shownTab, side, resource]);

  const shut = () => {
    dispatch(close());
    void adminApi.close();
  };

  // FiveM puts the frame that takes the NUI focus on top and renumbers the others below it: another resource's page
  // taking the focus would cover the panel, so the panel's frame goes back on top while it is on screen
  const open = !!schema;
  useEffect(() => {
    if (!open || minimized) return;
    const onBlur = () => void adminApi.raise();
    window.addEventListener("blur", onBlur);
    return () => window.removeEventListener("blur", onBlur);
  }, [open, minimized]);

  useEffect(() => {
    if (minimized) return;
    const onKey = (e: KeyboardEvent) => {
      // fields and dialogs take Esc first (revert, close a list) and mark it handled
      if (e.key !== "Escape" || e.defaultPrevented) return;
      e.preventDefault();
      dispatch(close());
      void adminApi.close();
    };
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, [dispatch, minimized]);

  if (!schema || !tab) return null;

  // a tab of another resource of the panel: the script on screen hears its tab is gone, calls go to the other one
  const openOther = async (r: string, tabId: string) => {
    await adminApi.tab(null);
    await adminApi.switchTo(r);
    dispatch(switchResource(r));
    dispatch(setTab(tabId));
  };

  // a folder takes the place of its first tab
  const tabButtons = tabs.map((item) => {
    const folder = item.folder;
    if (folder) {
      const inFolder = tabs.filter((x) => x.folder?.id === folder.id);
      if (inFolder[0] !== item) return null;
      return <SidebarFolder key={`folder:${folder.id}`} folder={folder} tabs={inFolder} activeId={tab.id} />;
    }
    const active = item.id === tab.id;
    return (
      <div key={item.id} className="flex flex-col">
        <TabButton icon={item.icon} label={t(item.label)} active={active} badge={badgeOf(item, lookups)} onClick={() => dispatch(setTab(item.id))} />
        <SidebarFilters tab={item} shown={active} />
      </div>
    );
  });

  const closeButton = (
    <button
      type="button"
      onClick={shut}
      aria-label={t("ADMIN_CLOSE")}
      data-tip={t("ADMIN_CLOSE")}
      className="flex size-[4vh] cursor-pointer items-center justify-center rounded-full text-[#FFFFFF99] transition-[background-color,color] duration-150 ease-out hover:bg-[#FFFFFF14] hover:text-white"
    >
      <FaXmark className="h-[2vh] w-[2vh]" aria-hidden="true" />
    </button>
  );

  // a panel of several resources: the host leads, every member follows under its own title
  const sections = [host, ...order].filter((r) => r === resource || members[r]).map((r) => {
    if (r === resource) return { r, title: t(schema.title), icon: schema.icon, body: tabButtons };
    const slot = members[r];
    return { r, title: tFrom({ ...coreLang, ...slot.scriptLang }, slot.schema.title), icon: slot.schema.icon, body: <OffscreenTabs slot={slot} coreLang={coreLang} onOpen={(id) => void openOther(r, id)} /> };
  });
  const multi = sections.length > 1;
  const hostSchema = resource === host ? schema : (members[host]?.schema ?? schema);

  // the script's icon, its panel name and the resource, on the same line height as the main header
  const BrandIcon = iconOf(hostSchema.icon);
  const brand = (
    <div className="flex h-[7.6vh] shrink-0 items-center gap-[1.2vh] border-b border-[#FFFFFF14] px-[1.8vh]">
      <span className="flex size-[4.4vh] shrink-0 items-center justify-center rounded-[1vh] bg-accent-soft text-accent">
        <BrandIcon className="h-[2vh] w-[2vh]" aria-hidden="true" />
      </span>
      <span className="flex min-w-0 flex-col gap-[0.4vh]">
        <span className="truncate text-[1.65vh] font-bold leading-[1.15] text-white">{resource === host ? t(hostSchema.title) : tFrom({ ...coreLang, ...(members[host]?.scriptLang ?? {}) }, hostSchema.title)}</span>
        <span className="truncate font-mono text-[1.15vh] leading-[1.2] text-[#FFFFFF66]">{host || resource}</span>
      </span>
    </div>
  );

  return (
    <div className={cn("tgi-admin absolute inset-0", minimized && "invisible")}>
      <AnimatePresence mode="wait">
        <motion.div key="large" {...enter} className="absolute inset-0 flex items-center justify-start pl-[1.5vh]">
            <div
              ref={card}
              style={{ opacity: peek ? PEEK_OPACITY : 1 }}
              className={cn("pointer-events-auto flex h-[calc(100vh-3vh)] overflow-hidden rounded-[1.8vh] bg-[rgba(14,14,14,0.97)] shadow-[0_0_0_0.1vh_rgba(255,255,255,0.08),0_2.4vh_6.4vh_rgba(0,0,0,0.6)] transition-[opacity,width] duration-150 ease-out", side ? "w-[calc(100vw-63vh)]" : "w-[calc(100vw-3vh)]")}
            >
              <aside className="flex w-[28vh] shrink-0 flex-col border-r border-[#FFFFFF14] bg-[#141414]">
                {brand}
                <GlobalSearch disabled={minimized} />
                <nav className="flex min-h-0 flex-1 flex-col gap-[0.6vh] overflow-y-auto p-[1.4vh] pt-[0.4vh]">
                  {multi
                    ? sections.map((x, i) => (
                        <div key={x.r} className="flex flex-col gap-[0.6vh]">
                          {i > 0 && <MemberHeader title={x.title} icon={x.icon} />}
                          {x.body}
                        </div>
                      ))
                    : tabButtons}
                </nav>
              </aside>
              <main className="flex min-w-0 flex-1 flex-col">
                <header className="flex h-[7.6vh] shrink-0 items-center justify-between gap-[1.6vh] border-b border-[#FFFFFF14] bg-[#141414] px-[2.2vh]">
                  <span className="flex min-w-0 flex-col gap-[0.4vh]">
                    <span className="text-[1.9vh] font-semibold leading-[1.2] text-white">{t(tab.label)}</span>
                    <span className="truncate text-[1.3vh] leading-[1.3] text-[#FFFFFF8C]">{t(tab.desc)}</span>
                  </span>
                  {closeButton}
                </header>
                <div className="min-h-0 flex-1 p-[2.2vh]">
                  <TabView key={`${resource}:${tab.id}`} tab={tab} />
                </div>
              </main>
            </div>
        </motion.div>
      </AnimatePresence>
      {side && tab.previewControls && !minimized && <SidePreviewControls key={resource} width={`${SIDE_FREE_VH + 1.5}vh`} />}
      <Toasts />
      <TooltipHost />
    </div>
  );
}

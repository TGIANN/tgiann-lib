import { memo, useCallback, useEffect, useLayoutEffect, useMemo, useRef, useState } from "react";
import { adminApi } from "./api";
import { FaFileExport, FaFileImport, FaLock, FaPen, FaPersonWalkingArrowRight, FaTrash, iconOf } from "./icons";
import { clearFocus, setGroup, statusKey, useAdminDispatch, useAdminSelector, useT } from "./store";
import { useText } from "./text";
import { groupOf, matches, type Rec, type TabSpec } from "./types";
import { usePatch } from "./usePatch";
import { cn } from "./utils";
import { useRecordCtx, visible } from "./fieldCtx";
import Card from "./Card";
import DetailView, { DetailContext, type DetailTarget } from "./detail";
import Button from "./fields/Button";
import IconButton from "./fields/IconButton";
import { ConfirmDialog, Modal } from "./fields/Dialogs";
import { RecordStatus } from "./fields/SaveStatus";
import ImportBody from "./ImportDialog";
import ExportBody from "./ExportDialog";
import RenameBody from "./RenameDialog";
import { EmbedW } from "./widgets/EmbedW";
import { FloatCard, FloatToggle } from "./float";

/** The editor groups of a records tab as a button row (icon + label); the pick stays while other records open. */
function GroupRow({ tab, value }: { tab: TabSpec; value: string }) {
  const t = useT();
  const dispatch = useAdminDispatch();
  return (
    <div className="flex flex-wrap gap-[0.4vh] self-start rounded-[0.9vh] bg-[#FFFFFF0A] p-[0.4vh]">
      {tab.groups!.map((g) => {
        const Icon = g.icon ? iconOf(g.icon) : null;
        const active = g.id === value;
        return (
          <button
            key={g.id}
            type="button"
            aria-pressed={active}
            onClick={() => dispatch(setGroup({ tab: tab.id, value: g.id }))}
            className={cn(
              "flex h-[3.4vh] cursor-pointer items-center gap-[0.8vh] rounded-[0.6vh] px-[1.2vh] text-[1.35vh] transition-[background-color,color] duration-150 ease-out",
              active ? "bg-accent-soft font-semibold text-accent" : "font-medium text-[#FFFFFFB2] hover:bg-[#FFFFFF0D] hover:text-white",
            )}
          >
            {Icon && <Icon className="h-[1.3vh] w-[1.3vh]" aria-hidden="true" />}
            {t(g.label)}
          </button>
        );
      })}
    </div>
  );
}

type Dialog = "export" | "import" | "rename" | "delete" | null;

/** One record (or a settings tab's object): header actions, section links, the cards or one list row's sub editor. */
function Editor({ tab, recordKey, record, settings, group }: { tab: TabSpec; recordKey: string; record: Rec; settings?: boolean; group?: string }) {
  const t = useT();
  const { labelOf, text } = useText();
  const { send } = usePatch();
  // a record the script writes itself (file readOnlyIf) is shown, not edited
  const readOnlyIf = useAdminSelector((s) => s.admin.schema?.files[tab.file]?.readOnlyIf);
  const readOnly = !settings && !!readOnlyIf && matches(readOnlyIf, record);
  const recordCtx = useRecordCtx(tab.file, recordKey, record);
  const ctx = useMemo(() => (readOnly ? { ...recordCtx, readOnly, set: () => undefined } : recordCtx), [recordCtx, readOnly]);
  const recordsGroup = groupOf(tab, useAdminSelector((s) => s.admin.group[tab.id]));
  const [dialog, setDialog] = useState<Dialog>(null);
  const [detail, setDetail] = useState<DetailTarget | null>(null);
  const scroller = useRef<HTMLDivElement>(null);
  const closeDialog = useCallback(() => setDialog(null), []);
  const back = useCallback(() => setDetail(null), []);
  // where the cards were scrolled when a row opened: Back returns there
  const cardsTop = useRef(0);
  const openDetail = useCallback((target: DetailTarget) => {
    cardsTop.current = scroller.current?.scrollTop ?? 0;
    setDetail(target);
  }, []);

  useEffect(() => {
    void adminApi.focus(tab.file, recordKey);
    return () => void adminApi.focus(null, null);
  }, [tab.file, recordKey]);

  // a sub editor opens at the top, Back goes to where the cards were
  useLayoutEffect(() => {
    if (scroller.current) scroller.current.scrollTop = detail ? 0 : cardsTop.current;
  }, [detail]);

  const label = settings ? t(tab.label) : labelOf(tab.file, recordKey);
  // settings: only the group's cards; records: the group's cards and the cards of every group
  const cards = settings ? (group ? tab.cards.filter((c) => c.group === group) : tab.cards) : recordsGroup ? tab.cards.filter((c) => !c.group || c.group === recordsGroup) : tab.cards;
  const anchor = (i: number) => `tgi-admin-card-${tab.id}-${i}`;
  const jump = (i: number) => {
    const el = document.getElementById(anchor(i));
    if (el && scroller.current) scroller.current.scrollTo({ top: el.offsetTop - scroller.current.offsetTop, behavior: "smooth" });
  };
  // a goTo link from another tab: scroll to its card once
  const focus = useAdminSelector((s) => s.admin.focus);
  const dispatch = useAdminDispatch();
  useEffect(() => {
    if (!focus || focus.tab !== tab.id) return;
    const i = cards.findIndex((c) => c.title === focus.card);
    // the card opens itself from the focus first, the scroll needs its final height
    window.setTimeout(() => {
      dispatch(clearFocus());
      if (i >= 0) jump(i);
    }, 80);
    // eslint-disable-next-line react-hooks/exhaustive-deps -- runs when a link asks
  }, [focus]);
  // a record the script keeps (another resource's data, or one it writes itself) is not deleted or renamed here
  const locked = readOnly || (!settings && !!tab.lockIf && matches(tab.lockIf, record));
  const canImport = !!tab.import && (settings || (tab.importInto && !readOnly));
  // a page card alone in view (the script's own tool) fills the tab, no card frame around it
  const fillCard = !detail && cards.length === 1 && cards[0].fill ? cards[0] : null;
  const fillField = fillCard?.fields.find((f) => f.widget === "embed");

  return (
    <div className="flex h-full min-h-0 flex-col">
      <div className="flex shrink-0 flex-col gap-[1.2vh] pb-[1.4vh]">
        <div className="flex items-center gap-[1.2vh]">
          {/* a settings tab is titled by the panel header already: only the save state here */}
          <span className="flex min-w-0 flex-1 flex-col gap-[0.4vh]">
            <span className="flex items-center gap-[1vh]">
              {!settings && <span className="truncate text-[2.1vh] font-semibold leading-[1.2] text-white">{label}</span>}
              <RecordStatus prefix={statusKey(tab.file, recordKey, "")} />
            </span>
            {!settings && (
              <span className="flex min-w-0 items-center gap-[0.6vh]">
                <span className="truncate font-mono text-[1.25vh] leading-[1.2] text-[#FFFFFF73]">{recordKey}</span>
                {tab.rename && !locked && <IconButton icon={FaPen} label={t("ADMIN_RENAME_TITLE")} onClick={() => setDialog("rename")} className="size-[2.6vh] bg-transparent [&_svg]:h-[1.1vh] [&_svg]:w-[1.1vh]" />}
                {locked && tab.lockText && (
                  <span className="flex min-w-0 items-center gap-[0.5vh] truncate text-[1.25vh] leading-[1.2] text-accent">
                    <FaLock className="h-[1vh] w-[1vh] shrink-0" aria-hidden="true" />
                    {t(tab.lockText)}
                  </span>
                )}
              </span>
            )}
          </span>
          {!detail && cards.map((c, i) => c.float && visible(c, ctx) && <FloatToggle key={`float${i}`} spec={c} />)}
          {!settings && tab.teleport && (
            <Button variant="ghost" icon={FaPersonWalkingArrowRight} onClick={() => void adminApi.teleport(tab.file, recordKey, tab.teleport)}>
              {t("ADMIN_TELEPORT")}
            </Button>
          )}
          {canImport && (
            <Button variant="ghost" icon={FaFileImport} onClick={() => setDialog("import")}>
              {t(tab.import!.button)}
            </Button>
          )}
          {tab.export && (
            <Button variant="ghost" icon={FaFileExport} onClick={() => setDialog("export")}>
              {t("ADMIN_EXPORT")}
            </Button>
          )}
          {!settings && !tab.noDelete && !locked && <IconButton icon={FaTrash} tone="danger" label={t(tab.deleteButton ?? "ADMIN_DELETE")} onClick={() => setDialog("delete")} />}
        </div>
        {!settings && recordsGroup && !detail && <GroupRow tab={tab} value={recordsGroup} />}
        {cards.length > 2 && !detail && (
          <nav className="flex flex-wrap gap-[0.6vh]">
            {cards.map((c, i) => visible(c, ctx) && !c.pinned && !c.float && (
              <button
                key={i}
                type="button"
                onClick={() => jump(i)}
                className="h-[3.2vh] cursor-pointer rounded-full bg-[#FFFFFF0D] px-[1.3vh] text-[1.3vh] font-medium text-[#FFFFFFB2] transition-[background-color,color] duration-150 ease-out hover:bg-[#FFFFFF1F] hover:text-white"
              >
                {t(c.title, ...(c.titleArgs ?? []).map((a) => text(a, record, recordKey)))}
              </button>
            ))}
          </nav>
        )}
        {/* pinned cards (live previews) stay in view while the cards below scroll */}
        {!detail && cards.map((c, i) => c.pinned && visible(c, ctx) && <Card key={`pin${i}`} spec={c} ctx={ctx} />)}
        {!detail && cards.map((c, i) => c.float && <FloatCard key={`float${i}`} spec={c} ctx={ctx} />)}
      </div>
      {fillField?.widget === "embed" ? (
        <>
          {fillCard?.desc && <p className="shrink-0 pb-[1.2vh] text-[1.35vh] leading-[1.45] text-[#FFFFFF8C]">{t(fillCard.desc)}</p>}
          <EmbedW spec={fillField} ctx={ctx} fill />
        </>
      ) : (
      <div ref={scroller} className="relative min-h-0 flex-1 overflow-y-auto pr-[0.8vh]">
        {detail && <DetailView target={detail} ctx={ctx} onBack={back} />}
        {/* the cards stay mounted under a row's sub editor: open cards and Advanced are as they were on Back */}
        <DetailContext.Provider value={openDetail}>
          <div key={recordsGroup} className={cn("flex flex-col gap-[1.6vh] pb-[4vh]", detail && "hidden")}>
            {cards.map((c, i) => !c.pinned && !c.float && <Card key={i} spec={c} ctx={ctx} anchor={anchor(i)} />)}
          </div>
        </DetailContext.Provider>
      </div>
      )}
      {tab.export && (
        <Modal open={dialog === "export"} onClose={closeDialog} width="76vh">
          <ExportBody label={label} recordKey={recordKey} record={record} onDone={closeDialog} />
        </Modal>
      )}
      {canImport && (
        <Modal open={dialog === "import"} onClose={closeDialog} width="76vh">
          <ImportBody tab={tab} onDone={closeDialog} into={settings ? undefined : { key: recordKey, label }} />
        </Modal>
      )}
      {tab.rename && (
        <Modal open={dialog === "rename"} onClose={closeDialog}>
          <RenameBody tab={tab} recordKey={recordKey} onDone={closeDialog} />
        </Modal>
      )}
      <ConfirmDialog
        open={dialog === "delete"}
        message={t(tab.deleteConfirm ?? "", label)}
        confirmLabel={t(tab.deleteButton ?? "ADMIN_DELETE")}
        onCancel={closeDialog}
        onConfirm={() => {
          setDialog(null);
          void send({ file: tab.file, action: "delete", key: recordKey });
        }}
      />
    </div>
  );
}

export default memo(Editor);

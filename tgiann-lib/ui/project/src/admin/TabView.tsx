import { memo, useState } from "react";
import { iconOf } from "./icons";
import { useAdminSelector, useT } from "./store";
import { groupOf, type TabSpec } from "./types";
import { Modal } from "./fields/Dialogs";
import RecordList from "./RecordList";
import ImportBody from "./ImportDialog";
import CreateBody from "./CreateDialog";
import Editor from "./Editor";
import GridTab from "./grid/GridTab";
import { useRemoteFetch } from "./remote";

// ---------------------------------------------------------------- tab

/** List left, editor right. */
function TabView({ tab }: { tab: TabSpec }) {
  const kind = useAdminSelector((s) => s.admin.schema?.files[tab.file]?.kind);
  const main = useAdminSelector((s) => s.admin.records[tab.file]?.main);
  const group = groupOf(tab, useAdminSelector((s) => s.admin.filter[tab.id]));
  if (tab.grid) return <GridTab tab={tab} />;
  // a settings tab is its one object: no list, no create, no delete; with groups, one group at a time (from the top)
  if (kind === "settings") return main ? <Editor key={group} tab={tab} recordKey="main" record={main} settings group={group} /> : null;
  return <RecordsTab tab={tab} />;
}

function RecordsTab({ tab }: { tab: TabSpec }) {
  const t = useT();
  const selected = useAdminSelector((s) => s.admin.selected[tab.id] ?? null);
  const record = useAdminSelector((s) => (selected ? s.admin.records[tab.file]?.[selected] : undefined));
  const [creating, setCreating] = useState(false);
  const [importing, setImporting] = useState(false);
  const Icon = iconOf(tab.icon);
  // a remote record is read again when it opens
  useRemoteFetch(tab.file, selected);

  const editor = selected && record ? <Editor key={selected} tab={tab} recordKey={selected} record={record} /> : null;
  const list = <RecordList tab={tab} selected={selected} onCreate={() => setCreating(true)} onImport={() => setImporting(true)} />;

  return (
    <>
        <div className="flex h-full min-h-0 gap-[2vh]">
          <div className="flex w-[46vh] shrink-0 flex-col">{list}</div>
          <div className="flex min-w-0 flex-1 flex-col border-l border-[#FFFFFF14] pl-[2vh]">
            {editor ?? (
              <div className="flex flex-1 flex-col items-center justify-center gap-[1.6vh] text-center">
                <span className="flex size-[7vh] items-center justify-center rounded-full bg-[#FFFFFF0D] text-[#FFFFFF59]">
                  <Icon className="h-[2.8vh] w-[2.8vh]" aria-hidden="true" />
                </span>
                <p className="max-w-[48vh] text-[1.55vh] leading-[1.5] text-[#FFFFFF8C]">{t(tab.emptyText ?? "")}</p>
              </div>
            )}
          </div>
        </div>
      <Modal open={creating} onClose={() => setCreating(false)}>
        <CreateBody tab={tab} onDone={() => setCreating(false)} />
      </Modal>
      {tab.import && (
        <Modal open={importing} onClose={() => setImporting(false)} width="76vh">
          <ImportBody tab={tab} onDone={() => setImporting(false)} />
        </Modal>
      )}
    </>
  );
}

export default memo(TabView);

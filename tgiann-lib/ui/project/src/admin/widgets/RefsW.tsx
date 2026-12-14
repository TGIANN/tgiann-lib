import { useMemo, useState } from "react";
import { type FieldCtx } from "../fieldCtx";
import IconButton from "../fields/IconButton";
import { ItemImg } from "../fields/Pickers";
import SearchDropdown from "../fields/SearchDropdown";
import TextField from "../fields/TextField";
import VirtualList from "../fields/VirtualList";
import { FaTrash } from "../icons";
import { useAdminSelector, useT } from "../store";
import { useText } from "../text";
import { type FieldSpec } from "../types";
import { cn, getAt, compareTr } from "../utils";

/** Records of another file this one lists (a station's recipes): the assigned ones, a search to add more. */
export function RefsW({ spec, ctx }: { spec: Extract<FieldSpec, { widget: "refs" }>; ctx: FieldCtx }) {
  const t = useT();
  const records = useAdminSelector((s) => s.admin.records[spec.file]) ?? {};
  const { labelOf } = useText();
  const [query, setQuery] = useState("");
  const list = (ctx.get(spec.path) as string[] | undefined) ?? [];
  const itemOf = (k: string) => {
    const v = records[k] ? getAt(records[k], "result.item") : undefined;
    return typeof v === "string" ? v : "";
  };
  const options = useMemo(
    () => Object.keys(records).map((k) => ({ value: k, label: labelOf(spec.file, k), sub: k })).sort((a, b) => compareTr(a.label, b.label)),
    [records, labelOf, spec.file],
  );
  const rows = useMemo(() => {
    const q = query.trim().toLocaleLowerCase("tr");
    return [...list]
      .filter((k) => !q || `${labelOf(spec.file, k)} ${k}`.toLocaleLowerCase("tr").includes(q))
      .sort((a, b) => compareTr(labelOf(spec.file, a), labelOf(spec.file, b)));
  }, [list, query, labelOf, spec.file]);
  const icon = (k: string) => (itemOf(k) ? <ItemImg item={itemOf(k)} /> : null);
  return (
    <div className="flex flex-col gap-[1vh] pb-[1vh]">
      <SearchDropdown
        className="w-full"
        options={options}
        exclude={list}
        onSelect={(k) => ctx.set(spec.path, [...list, k])}
        placeholder={t("ADMIN_REFS_ADD")}
        emptyText={t("ADMIN_PICK_EMPTY")}
        renderIcon={icon}
      />
      {list.length === 0 ? (
        <p className="rounded-[0.8vh] bg-[#00000033] px-[1.2vh] py-[1.2vh] text-[1.35vh] text-[#FFFFFF8C]">{t("ADMIN_REFS_EMPTY")}</p>
      ) : (
        <>
          {list.length > 8 && <TextField className="w-full" search live value={query} placeholder={t("ADMIN_REFS_FILTER", list.length)} onCommit={setQuery} />}
          <VirtualList
            className={cn("rounded-[0.8vh] bg-[#00000033] p-[0.5vh]", rows.length > 8 ? "h-[40vh]" : "")}
            items={rows}
            estimateSize={5}
            getItemKey={(k) => k}
            empty={<p className="px-[1vh] py-[1.2vh] text-[1.3vh] text-[#FFFFFF80]">{t("ADMIN_LIST_EMPTY")}</p>}
            renderItem={(k) => (
              <div className="flex h-[5vh] items-center gap-[1vh] rounded-[0.6vh] px-[1vh] transition-[background-color] duration-150 ease-out hover:bg-[#FFFFFF0D]">
                {icon(k)}
                <span className="flex min-w-0 flex-1 flex-col">
                  <span className="truncate text-[1.4vh] leading-[1.3] text-white">{labelOf(spec.file, k)}</span>
                  <span className="truncate font-mono text-[1.15vh] leading-[1.3] text-[#FFFFFF73]">{k}</span>
                </span>
                <IconButton icon={FaTrash} tone="danger" label={t("ADMIN_REMOVE")} onClick={() => ctx.set(spec.path, list.filter((x) => x !== k))} />
              </div>
            )}
          />
        </>
      )}
    </div>
  );
}

import { useMemo, useState } from "react";
import { FaCheck, FaXmark } from "react-icons/fa6";
import { adminApi } from "../api";
import { type FieldCtx } from "../fieldCtx";
import Button from "../fields/Button";
import { ConfirmDialog } from "../fields/Dialogs";
import TextField from "../fields/TextField";
import VirtualList from "../fields/VirtualList";
import { iconOf } from "../icons";
import { pushToast, useAdminDispatch, useAdminSelector, useT } from "../store";
import { type FieldSpec } from "../types";
import { cn } from "../utils";

type Spec = Extract<FieldSpec, { widget: "pickList" }>;
type Show = "all" | "open" | "done";

interface Row {
  key: string;
  label: string;
  sub?: string;
}

const NONE: Record<string, unknown> = {};
const COLUMNS = 3;

function toRow(key: string, value: unknown): Row {
  const v = (typeof value === "object" && value !== null ? value : {}) as { label?: unknown; sub?: unknown };
  return { key, label: typeof v.label === "string" ? v.label : key, sub: typeof v.sub === "string" ? v.sub : undefined };
}

/**
 * A long list the owner picks from to run an action on many entries at once (values.keys = the picked keys). `rows` is a
 * script lookup key -> { label, sub? }, `lookup` holds the keys that are done; keys the action returns stay picked.
 */
export function PickListW({ spec, ctx }: { spec: Spec; ctx: FieldCtx }) {
  const t = useT();
  const dispatch = useAdminDispatch();
  const source = useAdminSelector((s) => s.admin.lookups.custom[spec.rows]) ?? NONE;
  const done = useAdminSelector((s) => s.admin.lookups.custom[spec.lookup]) ?? NONE;
  const [picked, setPicked] = useState<ReadonlySet<string>>(new Set());
  const [search, setSearch] = useState("");
  const [show, setShow] = useState<Show>("all");
  const [busy, setBusy] = useState<string | null>(null);
  const [asking, setAsking] = useState<Spec["buttons"][number] | null>(null);

  const all = useMemo(() => Object.entries(source).map(([key, value]) => toRow(key, value)).sort((a, b) => a.label.localeCompare(b.label)), [source]);
  const doneCount = useMemo(() => all.filter((r) => done[r.key] !== undefined).length, [all, done]);
  const shown = useMemo(() => {
    const q = search.trim().toLowerCase();
    return all.filter((r) => (show === "all" || (done[r.key] !== undefined) === (show === "done")) && (!q || r.label.toLowerCase().includes(q) || r.sub?.toLowerCase().includes(q)));
  }, [all, done, show, search]);
  const lines = useMemo(() => Array.from({ length: Math.ceil(shown.length / COLUMNS) }, (_, i) => shown.slice(i * COLUMNS, (i + 1) * COLUMNS)), [shown]);

  const toggle = (key: string) => {
    const next = new Set(picked);
    if (!next.delete(key)) next.add(key);
    setPicked(next);
  };

  const run = async (button: Spec["buttons"][number]) => {
    setBusy(button.action);
    const res = await adminApi.action({ action: button.action, file: ctx.file, key: ctx.key, values: { keys: all.filter((r) => picked.has(r.key)).map((r) => r.key) }, hide: button.hide });
    setBusy(null);
    if (res?.ok) setPicked(new Set(Array.isArray(res.keys) ? res.keys : []));
    const msg = res?.msgKey ?? (res?.ok ? undefined : res?.errKey);
    if (msg) dispatch(pushToast(t(msg, ...(res?.msgArgs ?? [])), res?.ok ? "info" : "error"));
  };

  const minutes = Math.ceil((picked.size * (spec.seconds ?? 0)) / 60);
  const filters: { value: Show; label: string; count: number }[] = [
    { value: "all", label: t("ADMIN_PICK_ALL"), count: all.length },
    { value: "open", label: t(spec.openLabel), count: all.length - doneCount },
    { value: "done", label: t(spec.doneLabel), count: doneCount },
  ];

  return (
    <div className="flex flex-col gap-[1vh]">
      <div className="flex flex-wrap items-center gap-[0.8vh]">
        {filters.map((f) => (
          <button
            key={f.value}
            type="button"
            aria-pressed={show === f.value}
            onClick={() => setShow(f.value)}
            className={cn(
              "inline-flex h-[4vh] cursor-pointer items-center gap-[0.8vh] rounded-[0.6vh] px-[1.2vh] text-[1.35vh] transition-colors duration-150",
              show === f.value ? "bg-[#FFFFFF29] text-white" : "bg-[#FFFFFF0F] text-[#FFFFFFCC] hover:bg-[#FFFFFF1F] hover:text-white",
            )}
          >
            {f.label}
            <span className="tabular-nums text-[#FFFFFF80]">{f.count}</span>
          </button>
        ))}
        <TextField value={search} onCommit={setSearch} placeholder={t("ADMIN_SEARCH")} search live className="flex-1" />
      </div>
      <VirtualList
        items={lines}
        estimateSize={4.8}
        gap={0.6}
        getItemKey={(line) => line[0].key}
        className="h-[46vh] rounded-[0.8vh] bg-[#00000033] p-[0.8vh]"
        empty={<p className="py-[2vh] text-center text-[1.4vh] text-[#FFFFFF80]">{t("ADMIN_PICK_EMPTY")}</p>}
        renderItem={(line) => (
          <div className="grid grid-cols-3 gap-[0.6vh]">
            {line.map((row) => {
              const on = picked.has(row.key);
              const isDone = done[row.key] !== undefined;
              return (
                <button
                  key={row.key}
                  type="button"
                  aria-pressed={on}
                  disabled={busy !== null}
                  onClick={() => toggle(row.key)}
                  className={cn(
                    "flex h-[4.8vh] min-w-0 cursor-pointer items-center gap-[1vh] rounded-[0.6vh] px-[1.2vh] text-left transition-colors duration-150",
                    on ? "bg-accent/25 shadow-[inset_0_0_0_0.1vh_var(--color-accent)]" : "bg-[#FFFFFF0A] hover:bg-[#FFFFFF1A]",
                  )}
                >
                  <span className="min-w-0 flex-1">
                    <span className="block truncate text-[1.35vh] text-white">{row.label}</span>
                    {row.sub && <span className="block truncate text-[1.15vh] text-[#FFFFFF80]">{row.sub}</span>}
                  </span>
                  {isDone && <FaCheck className="size-[1.2vh] shrink-0 text-[#36FF9F]" aria-label={t(spec.doneLabel)} />}
                </button>
              );
            })}
          </div>
        )}
      />
      <div className="flex flex-wrap items-center justify-between gap-[1vh]">
        <div className="flex flex-wrap items-center gap-[0.8vh]">
          <Button disabled={shown.length === 0 || busy !== null} onClick={() => setPicked(new Set([...picked, ...shown.map((r) => r.key)]))}>
            {t("ADMIN_PICK_SHOWN", shown.length)}
          </Button>
          <Button variant="ghost" icon={FaXmark} disabled={picked.size === 0 || busy !== null} onClick={() => setPicked(new Set())}>
            {t("ADMIN_CLEAR")}
          </Button>
          <span className="text-[1.45vh] tabular-nums text-white">
            {t("ADMIN_PICK_PICKED", picked.size)}
            {minutes > 0 && <span className="text-[#FFFFFF80]"> · {t("ADMIN_MAP_TIME", minutes)}</span>}
          </span>
        </div>
        <div className="flex gap-[0.8vh]">
          {spec.buttons.map((b) => (
            <Button
              key={b.action}
              variant={b.tone ?? "primary"}
              icon={b.icon ? iconOf(b.icon) : undefined}
              disabled={picked.size === 0 || (busy !== null && busy !== b.action)}
              busy={busy === b.action}
              onClick={() => (b.confirm ? setAsking(b) : void run(b))}
            >
              {t(b.button)}
            </Button>
          ))}
        </div>
      </div>
      <ConfirmDialog
        open={asking !== null}
        message={asking?.confirm ? t(asking.confirm, picked.size) : ""}
        confirmLabel={asking ? t(asking.button) : ""}
        onCancel={() => setAsking(null)}
        onConfirm={() => {
          const button = asking;
          setAsking(null);
          if (button) void run(button);
        }}
      />
    </div>
  );
}

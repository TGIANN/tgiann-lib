import { useRef, useState } from "react";
import { useDebouncer } from "@tanstack/react-pacer/debouncer";
import { adminApi } from "../api";
import { type FieldCtx } from "../fieldCtx";
import { FaMagnifyingGlass, FaXmark } from "../icons";
import { useT } from "../store";
import { type FieldSpec } from "../types";
import { cn } from "../utils";

export interface Found {
  value: string;
  name: string;
  online: boolean;
  id?: number;
}

type Search =
  | { state: "idle" }
  | { state: "loading" }
  | { state: "done"; rows: Found[] }
  | { state: "error" };

function parseRows(value: unknown): Found[] {
  if (!Array.isArray(value)) return [];
  return value.flatMap((r): Found[] => {
    if (r === null || typeof r !== "object") return [];
    const o = r as Record<string, unknown>;
    if (typeof o.value !== "string") return [];
    return [
      {
        value: o.value,
        name: typeof o.name === "string" ? o.name.trim() : "",
        online: o.online === true,
        id: typeof o.id === "number" ? o.id : undefined,
      },
    ];
  });
}

const box =
  "flex h-[4.2vh] w-full items-center gap-[1vh] rounded-[0.6vh] border border-[#FFFFFF14] bg-[#1c1c1c] px-[1.2vh]";

function Status({ online, id }: { online: boolean; id?: number }) {
  const t = useT();
  return (
    <span
      className={cn(
        "shrink-0 rounded-full px-[0.9vh] py-[0.2vh] text-[1.15vh] font-medium",
        online
          ? "bg-[#36ff9f1f] text-[#36ff9f]"
          : "bg-[#FFFFFF0F] text-[#FFFFFF80]",
      )}
    >
      {online
        ? id !== undefined
          ? t("ADMIN_PLAYER_ONLINE_ID", id)
          : t("ADMIN_PLAYER_ONLINE")
        : t("ADMIN_PLAYER_OFFLINE")}
    </span>
  );
}

/** The character search of a player field (name, citizen id or server id), offline ones too; exclude hides values
 *  already picked (a list that starts its rows from a player). */
export function PlayerSearch({ onPick, exclude, autoFocus }: { onPick: (row: Found) => void; exclude?: string[]; autoFocus?: boolean }) {
  const t = useT();
  const [query, setQuery] = useState("");
  const [search, setSearch] = useState<Search>({ state: "idle" });
  // an answer to an older text arriving late is dropped
  const latest = useRef("");
  const runner = useDebouncer(
    async (text: string) => {
      const res = await adminApi.search<unknown>("players", text);
      if (text !== latest.current) return;
      setSearch(
        res?.ok
          ? { state: "done", rows: parseRows(res.value) }
          : { state: "error" },
      );
    },
    { wait: 300 },
  );

  const type = (text: string) => {
    setQuery(text);
    const trimmed = text.trim();
    latest.current = trimmed;
    if (trimmed.length < 2 && !/^\d+$/.test(trimmed)) {
      runner.cancel();
      setSearch({ state: "idle" });
      return;
    }
    setSearch({ state: "loading" });
    runner.maybeExecute(trimmed);
  };

  const pick = (row: Found) => {
    onPick(row);
    setQuery("");
    setSearch({ state: "idle" });
  };

  return (
    <div className="flex w-full flex-col gap-[0.6vh]">
      <div className={box}>
        <FaMagnifyingGlass
          className="h-[1.3vh] w-[1.3vh] shrink-0 text-[#FFFFFF66]"
          aria-hidden="true"
        />
        <input
          value={query}
          maxLength={60}
          autoFocus={autoFocus}
          placeholder={t("ADMIN_PLAYER_SEARCH")}
          onChange={(e) => type(e.target.value)}
          className="min-w-0 flex-1 text-[1.45vh] text-white placeholder:text-[#FFFFFF4D]"
        />
      </div>
      {search.state === "loading" && (
        <p className="px-[0.4vh] text-[1.25vh] text-[#FFFFFF73]">
          {t("ADMIN_PLAYER_SEARCHING")}
        </p>
      )}
      {search.state === "error" && (
        <p className="px-[0.4vh] text-[1.25vh] text-[#F87171]">
          {t("ADMIN_PLAYER_ERROR")}
        </p>
      )}
      {search.state === "done" && search.rows.length === 0 && (
        <p className="px-[0.4vh] text-[1.25vh] text-[#FFFFFF73]">
          {t("ADMIN_PLAYER_NONE")}
        </p>
      )}
      {search.state === "done" && search.rows.length > 0 && (
        <div className="flex flex-col overflow-hidden rounded-[0.6vh] border border-[#FFFFFF14] bg-[#1c1c1c]">
          {search.rows.filter((row) => !exclude?.includes(row.value)).map((row) => (
            <button
              key={row.value}
              type="button"
              onClick={() => pick(row)}
              className="flex h-[4.6vh] cursor-pointer items-center gap-[1vh] px-[1.2vh] text-left transition-[background-color] duration-150 ease-out hover:bg-[#FFFFFF0D]"
            >
              <span className="flex min-w-0 flex-1 flex-col">
                <span className="truncate text-[1.4vh] font-medium text-white">
                  {row.name || row.value}
                </span>
                <span className="truncate font-mono text-[1.15vh] text-[#FFFFFF73]">
                  {row.value}
                </span>
              </span>
              <Status online={row.online} id={row.id} />
            </button>
          ))}
        </div>
      )}
    </div>
  );
}

/** Finds a character on the server while typing (name, citizen id or server id), offline ones too. */
export function PlayerW({
  spec,
  ctx,
}: {
  spec: Extract<FieldSpec, { widget: "player" }>;
  ctx: FieldCtx;
}) {
  const t = useT();
  const picked = ctx.get(spec.path);
  const pickedName = spec.namePath ? ctx.get(spec.namePath) : undefined;

  if (typeof picked === "string" && picked !== "") {
    return (
      <div className={box}>
        <span className="flex min-w-0 flex-1 flex-col">
          <span className="truncate text-[1.45vh] font-medium text-white">
            {typeof pickedName === "string" && pickedName ? pickedName : picked}
          </span>
          <span className="truncate font-mono text-[1.15vh] text-[#FFFFFF73]">
            {picked}
          </span>
        </span>
        <button
          type="button"
          aria-label={t("ADMIN_PLAYER_CHANGE")}
          onClick={() => {
            ctx.set(spec.path, undefined);
            if (spec.namePath) ctx.set(spec.namePath, undefined);
          }}
          className="flex size-[2.6vh] shrink-0 cursor-pointer items-center justify-center rounded-full text-[#FFFFFF99] transition-[background-color,color] duration-150 ease-out hover:bg-[#FFFFFF1A] hover:text-white"
        >
          <FaXmark className="h-[1.2vh] w-[1.2vh]" aria-hidden="true" />
        </button>
      </div>
    );
  }

  return (
    <PlayerSearch
      onPick={(row) => {
        ctx.set(spec.path, row.value);
        if (spec.namePath) ctx.set(spec.namePath, row.name || row.value);
      }}
    />
  );
}

import { memo, useEffect, useState } from "react";
import SelectField, { type SelectOption } from "../fields/SelectField";
import IconButton from "../fields/IconButton";
import { FaPlay, FaShirt, FaStar, FaXmark } from "../icons";
import { useAdminSelector, useT, asRecord } from "../store";
import type { GridSpec, Rec } from "../types";
import { cn } from "../utils";
import { imageCandidates, isImageFormat, isImageMissing, markImageMissing, rememberLoaded } from "../../functions/imageFormats";
import type { Tile } from "./gridData";
import { formatMoney } from "../../functions/money";

/** A price typed into a tile: saved on Enter or when the box is left, empty = no price. */
export function PriceInput({ value, placeholder, onCommit }: { value: number | undefined; placeholder: string; onCommit: (v: number | undefined) => void }) {
  const [local, setLocal] = useState(value === undefined ? "" : String(value));
  useEffect(() => setLocal(value === undefined ? "" : String(value)), [value]);
  const commit = () => {
    const n = local.trim() === "" ? undefined : Math.max(0, Math.min(1000000000, Math.floor(Number(local))));
    if (n !== undefined && Number.isNaN(n)) return setLocal(value === undefined ? "" : String(value));
    if (n !== value) onCommit(n);
  };
  return (
    <input
      value={local}
      inputMode="numeric"
      placeholder={placeholder}
      onChange={(e) => setLocal(e.target.value.replace(/[^\d]/g, ""))}
      onBlur={commit}
      onKeyDown={(e) => {
        if (e.key === "Enter") (e.target as HTMLInputElement).blur();
        if (e.key === "Escape") {
          e.preventDefault();
          setLocal(value === undefined ? "" : String(value));
        }
        e.stopPropagation();
      }}
      className="h-[3.2vh] w-full min-w-0 rounded-[0.5vh] bg-[#00000059] px-[0.8vh] text-center font-mono text-[1.3vh] text-white placeholder:text-[#FFFFFF4D]"
    />
  );
}

export interface TileProps {
  grid: GridSpec;
  file: string;
  tile: Tile;
  /** price mode: the picked list ("" = default prices) */
  list: string;
  defaultPrice: number;
  /** price mode, a list picked: the tile only joins / leaves the list (GridSlot.priceless) */
  priceless?: boolean;
  picked: boolean;
  /** select mode: the options and the dropdown texts, made once by the tab */
  select?: { options: SelectOption[]; searchPlaceholder: string; moreLabel: (count: number) => string; footer?: { label: string; onClick: () => void }; play?: string };
  /** play: the value to play on the preview ped (select mode) */
  onPreview: (tile: Tile, play?: string) => void;
  onWrite: (tile: Tile, record: Rec | undefined, value: unknown) => void;
  onPick?: (tile: Tile) => void;
}

// The address's extension is the server's guess for the pack (the clothing pictures' usual format): used until this
// client has seen the folder
const photoCandidates = (url: string) => {
  const ext = /\.([a-z]+)(?:\?|$)/i.exec(url)?.[1]?.toLowerCase();
  const list = imageCandidates(url, isImageFormat(ext) ? ext : true);
  return { url, list, index: isImageMissing(url) ? list.length : 0 };
};

/** One drawable: its picture, "#index", and the control of the tab (a flag chip or a price). */
function GridTile({ grid, file, tile, list, defaultPrice, priceless, picked, select, onPreview, onWrite, onPick }: TileProps) {
  const t = useT();
  const record = useAdminSelector((s) => s.admin.records[file]?.[tile.key]);
  // the picture in every still format (WebP, AVIF, PNG), the likeliest first; past the last one = no picture, kept so a
  // tile scrolled back into view does not ask again
  const [photo, setPhoto] = useState(() => photoCandidates(tile.image));
  if (photo.url !== tile.image) setPhoto(photoCandidates(tile.image));
  const listPath = grid.price?.listPath ?? "lists";

  let active = false;
  let footer = null;
  if (grid.mode === "flag") {
    active = record?.[grid.path] === true;
    footer = (
      <button
        type="button"
        onClick={() => {
          onPreview(tile);
          onWrite(tile, record, !active);
        }}
        className={cn(
          "h-[3.2vh] w-full cursor-pointer truncate rounded-[0.5vh] px-[0.8vh] text-center text-[1.25vh] font-semibold transition-[background-color,color] duration-150 ease-out",
          active ? "bg-accent text-accent-text" : "bg-[#FFFFFF14] text-[#FFFFFFCC] hover:bg-[#FFFFFF24]",
        )}
      >
        {t(active ? (grid.flag?.on ?? "ADMIN_GRID_ON") : (grid.flag?.off ?? "ADMIN_GRID_OFF"))}
      </button>
    );
  } else if (grid.mode === "select") {
    const value = typeof record?.[grid.path] === "string" ? (record[grid.path] as string) : "";
    active = value !== "";
    const play = select?.play;
    footer = (
      <div className="flex w-full gap-[0.5vh]">
        <SelectField
          className="w-0 min-w-0 flex-1"
          value={value}
          options={select?.options ?? []}
          searchPlaceholder={select?.searchPlaceholder}
          moreLabel={select?.moreLabel}
          footer={select?.footer}
          onChange={(next) => {
            onPreview(tile, play && next !== "" ? next : undefined);
            onWrite(tile, record, next === "" ? undefined : next);
          }}
        />
        {play && active && <IconButton icon={FaPlay} label={play} onClick={() => onPreview(tile, value)} />}
      </div>
    );
  } else if (list === "") {
    const price = typeof record?.[grid.path] === "number" ? (record[grid.path] as number) : undefined;
    active = price !== undefined;
    footer = <PriceInput value={price} placeholder={formatMoney(defaultPrice)} onCommit={(v) => onWrite(tile, record, v)} />;
  } else {
    const price = asRecord<number>(record?.[listPath])[list];
    active = price !== undefined;
    footer = priceless ? (
      <button
        type="button"
        onClick={() => onWrite(tile, record, active ? undefined : 0)}
        className={cn(
          "h-[3.2vh] w-full cursor-pointer truncate rounded-[0.5vh] px-[0.8vh] text-center text-[1.25vh] font-semibold transition-[background-color,color] duration-150 ease-out",
          active ? "bg-accent text-accent-text" : "bg-[#FFFFFF14] text-[#FFFFFFCC] hover:bg-[#FFFFFF24]",
        )}
      >
        {t(active ? "ADMIN_GRID_IN_LIST" : "ADMIN_GRID_LIST_ADD")}
      </button>
    ) : active ? (
      <div className="flex gap-[0.4vh]">
        <PriceInput value={price} placeholder="0" onCommit={(v) => onWrite(tile, record, v ?? 0)} />
        <button
          type="button"
          aria-label={t("ADMIN_GRID_LIST_REMOVE")}
          data-tip={t("ADMIN_GRID_LIST_REMOVE")}
          onClick={() => onWrite(tile, record, undefined)}
          className="flex h-[3.2vh] w-[3.2vh] shrink-0 cursor-pointer items-center justify-center rounded-[0.5vh] bg-[#FFFFFF14] text-[#FFFFFFB2] hover:bg-[#DC2626] hover:text-white"
        >
          <FaXmark className="h-[1.3vh] w-[1.3vh]" aria-hidden="true" />
        </button>
      </div>
    ) : (
      <button
        type="button"
        onClick={() => onWrite(tile, record, defaultPrice)}
        className="h-[3.2vh] w-full cursor-pointer truncate rounded-[0.5vh] bg-[#FFFFFF14] px-[0.8vh] text-center text-[1.25vh] font-semibold text-[#FFFFFFCC] hover:bg-[#FFFFFF24]"
      >
        {t("ADMIN_GRID_LIST_ADD")}
      </button>
    );
  }

  return (
    <div
      className={cn(
        "flex flex-col gap-[0.6vh] rounded-[0.8vh] bg-[#1c1c1c] p-[0.6vh] transition-[box-shadow] duration-150 ease-out",
        active ? "shadow-[inset_0_0_0_0.15vh_rgba(54,255,159,0.7)]" : "shadow-[inset_0_0_0_0.1vh_rgba(255,255,255,0.06)]",
      )}
    >
      <button type="button" onClick={() => onPreview(tile)} className="relative aspect-square w-full cursor-pointer overflow-hidden rounded-[0.6vh] bg-[#FFFFFF0A]">
        {tile.image && photo.index < photo.list.length ? (
          <img
            src={photo.list[photo.index]}
            alt=""
            loading="lazy"
            onLoad={rememberLoaded}
            onError={() =>
              setPhoto((prev) => {
                if (prev.index + 1 >= prev.list.length) markImageMissing(prev.url);
                return { ...prev, index: prev.index + 1 };
              })
            }
            className="h-full w-full object-contain"
          />
        ) : (
          <span className="flex h-full w-full items-center justify-center text-[#FFFFFF33]">
            <FaShirt className="h-[3.4vh] w-[3.4vh]" aria-hidden="true" />
          </span>
        )}
        <span className="absolute left-[0.5vh] top-[0.5vh] rounded-[0.4vh] bg-[#000000A6] px-[0.6vh] py-[0.2vh] font-mono text-[1.15vh] text-white">#{tile.index}</span>
      </button>
      {onPick && grid.pick && (
        <button
          type="button"
          onClick={() => onPick(tile)}
          className={cn(
            "flex h-[3vh] cursor-pointer items-center justify-center gap-[0.6vh] rounded-[0.5vh] text-[1.2vh] font-medium",
            picked ? "bg-accent-soft text-accent" : "bg-[#FFFFFF0D] text-[#FFFFFF99] hover:bg-[#FFFFFF1A] hover:text-white",
          )}
        >
          <FaStar className="h-[1.2vh] w-[1.2vh]" aria-hidden="true" />
          {t(grid.pick.label)}
        </button>
      )}
      {footer}
    </div>
  );
}

export default memo(GridTile);

import { memo, useState } from "react";
import IconButton from "../../fields/IconButton";
import Switch from "../../fields/Switch";
import { FaArrowsRotate, FaChevronDown, FaGear } from "../../icons";
import { useT } from "../../store";
import { cn } from "../../utils";

interface Props {
  label: string;
  image?: string;
  /** tried when image is missing */
  fallback?: string;
  checked: boolean;
  /** a closed parent: the switch is locked off */
  disabled?: boolean;
  /** differs from the inherited state: shows a reset button */
  changed?: boolean;
  /** children of a parent tile (count chip + chevron) */
  count?: number;
  /** children switched off while the parent is on */
  closed?: number;
  expanded?: boolean;
  small?: boolean;
  onToggle: (next: boolean) => void;
  onReset: () => void;
  /** a click on the tile opens its children */
  onOpen?: () => void;
}

/** The picture on a white tile; the fallback picture, then a gear when both are missing. */
function TileImage({ image, fallback, small }: { image?: string; fallback?: string; small?: boolean }) {
  const [failed, setFailed] = useState(0);
  const src = failed === 0 ? image : failed === 1 ? fallback : undefined;
  return (
    <span className={cn("flex shrink-0 items-center justify-center rounded-[0.6vh] bg-white", small ? "size-[4.2vh]" : "size-[5vh]")}>
      {src ? (
        <img key={src} src={src} alt="" draggable={false} decoding="async" onError={() => setFailed((n) => (n === 0 && fallback ? 1 : 2))} className="h-[74%] w-[74%] object-contain" />
      ) : (
        <FaGear className="h-[50%] w-[50%] text-[#111111]" aria-hidden="true" />
      )}
    </span>
  );
}

/** One option of a toggle tree: picture, name, open / closed state and its switch. */
function ToggleTile({ label, image, fallback, checked, disabled, changed, count, closed, expanded, small, onToggle, onReset, onOpen }: Props) {
  const t = useT();
  return (
    <div
      onClick={onOpen}
      className={cn(
        "flex items-center gap-[0.8vh] rounded-[0.8vh] px-[0.8vh] transition-[background-color] duration-150 ease-out hover:bg-[#1B1B1B]",
        small ? "h-[5.6vh] bg-[#0F0F0F]" : "h-[6.4vh] bg-[#151515]",
        onOpen && "cursor-pointer",
        disabled && "opacity-50",
      )}
    >
      <TileImage image={image} fallback={fallback} small={small} />
      <span className="flex min-w-0 flex-1 flex-col gap-[0.3vh]">
        <span className="flex min-w-0 items-center gap-[0.6vh]">
          <span className={cn("truncate font-semibold leading-[1.2]", small ? "text-[1.3vh] text-[#FFFFFFCC]" : "text-[1.4vh] text-white")}>{label}</span>
          {!!count && (
            <span className="flex shrink-0 items-center gap-[0.3vh] rounded-[0.4vh] bg-[#FFFFFF0F] px-[0.5vh] py-[0.1vh] text-[1.1vh] font-semibold tabular-nums text-[#FFFFFF99]">
              {count}
              <FaChevronDown className={cn("h-[1vh] w-[1vh] transition-[transform,translate,scale,rotate] duration-150", expanded && "rotate-180")} aria-hidden="true" />
            </span>
          )}
          {!!closed && <span className="shrink-0 rounded-[0.4vh] bg-[#EF444426] px-[0.5vh] py-[0.1vh] text-[1.1vh] font-semibold tabular-nums text-[#F87171]">{t("ADMIN_TREE_CLOSED_COUNT", closed)}</span>}
        </span>
        <span className={cn("truncate text-[1.15vh] leading-[1.2]", checked ? "text-[#FFFFFF80]" : "text-[#F87171]")}>
          {disabled ? t("ADMIN_TREE_PARENT_OFF") : checked ? t("ADMIN_TREE_ON") : t("ADMIN_TREE_OFF")}
          {changed && <span className="text-accent"> · {t("ADMIN_TREE_CHANGED")}</span>}
        </span>
      </span>
      {changed && <IconButton icon={FaArrowsRotate} label={t("ADMIN_TREE_RESET")} onClick={onReset} className="size-[2.8vh] [&_svg]:h-[1.2vh] [&_svg]:w-[1.2vh]" />}
      <Switch checked={checked} disabled={disabled} label={label} size="sm" onChange={onToggle} />
    </div>
  );
}

export default memo(ToggleTile);

import { memo, useEffect, useLayoutEffect, useMemo, useRef, useState, type ReactNode } from "react";
import { createPortal } from "react-dom";
import { useVirtualizer } from "@tanstack/react-virtual";
import { FaMagnifyingGlass, FaPlus } from "../icons";
import { cn, dropPlace, vhPx } from "../utils";

export interface DropdownOption {
  value: string;
  label: string;
  /** small line under the label (key, resource) */
  sub?: string;
  /** small text at the right end of the row ("on 3") */
  note?: string;
}

interface Props {
  /** a group shown first under its own header, accent bordered (suggested items); its options leave the rest */
  lead?: { label: string; options: DropdownOption[] };
  /** focus the box on mount (a search opened by a button) */
  autoFocus?: boolean;
  /** the list closed without a pick (outside click, Esc) */
  onClose?: () => void;
  options: DropdownOption[];
  onSelect: (value: string) => void;
  placeholder: string;
  /** values already picked, hidden from the list */
  exclude?: string[];
  /** typed text offered as its own row (names the list does not know) */
  allowCustom?: (typed: string) => string | null;
  customLabel?: (value: string) => string;
  emptyText: string;
  renderIcon?: (value: string) => ReactNode;
  className?: string;
}

const ROW = 4.4;
const HEAD = 3;

type Entry = DropdownOption & { head?: boolean; lead?: boolean };

/** Search input with a virtualized list in a portal (scroll containers do not clip it). */
function SearchDropdown({ options, onSelect, placeholder, exclude, allowCustom, customLabel, emptyText, renderIcon, className, lead, autoFocus, onClose }: Props) {
  const [query, setQuery] = useState("");
  const [open, setOpen] = useState(!!autoFocus);
  const [rect, setRect] = useState<DOMRect | null>(null);
  const anchor = useRef<HTMLDivElement>(null);
  const listRef = useRef<HTMLDivElement>(null);

  const rows = useMemo(() => {
    const skip = new Set(exclude ?? []);
    const q = query.trim().toLocaleLowerCase("tr");
    const hit = (o: DropdownOption) => !skip.has(o.value) && (!q || o.label.toLocaleLowerCase("tr").includes(q) || o.value.toLowerCase().includes(q));
    const first = (lead?.options ?? []).filter(hit);
    const firstSet = new Set(first.map((o) => o.value));
    const out: Entry[] = options.filter((o) => hit(o) && !firstSet.has(o.value));
    const custom = allowCustom?.(query.trim());
    if (custom && !skip.has(custom) && !options.some((o) => o.value === custom) && !firstSet.has(custom)) out.push({ value: custom, label: customLabel ? customLabel(custom) : custom });
    if (first.length === 0) return out;
    const leadRows: Entry[] = [{ value: "\u0000lead", label: lead!.label, head: true }, ...first.map((o) => ({ ...o, lead: true }))];
    return [...leadRows, ...out];
  }, [options, exclude, query, allowCustom, customLabel, lead]);

  const virtualizer = useVirtualizer({
    count: rows.length,
    getScrollElement: () => listRef.current,
    estimateSize: (i) => (rows[i]?.head ? HEAD : ROW) * vhPx(),
    overscan: 6,
  });

  const shut = () => {
    setOpen(false);
    onClose?.();
  };

  useLayoutEffect(() => {
    if (open && anchor.current) setRect(anchor.current.getBoundingClientRect());
  }, [open, query]);

  useEffect(() => {
    if (!open) return;
    const down = (e: MouseEvent) => {
      const target = e.target as Node;
      if (anchor.current?.contains(target) || listRef.current?.contains(target)) return;
      shut();
    };
    const scroll = (e: Event) => {
      if (listRef.current?.contains(e.target as Node)) return;
      shut();
    };
    document.addEventListener("mousedown", down, true);
    document.addEventListener("scroll", scroll, true);
    return () => {
      document.removeEventListener("mousedown", down, true);
      document.removeEventListener("scroll", scroll, true);
    };
  }, [open]);

  const pick = (value: string) => {
    onSelect(value);
    setQuery("");
    setOpen(false);
  };

  return (
    <div ref={anchor} className={cn("relative w-[28vh]", className)}>
      <div className="flex h-[4vh] items-center rounded-[0.6vh] border border-[#FFFFFF14] bg-[#1c1c1c] px-[1.2vh]">
        <input
          autoFocus={autoFocus}
          value={query}
          placeholder={placeholder}
          onFocus={() => setOpen(true)}
          onChange={(e) => {
            setQuery(e.target.value);
            setOpen(true);
          }}
          onKeyDown={(e) => {
            const top = rows.find((r) => !r.head);
            if (e.key === "Enter" && top) pick(top.value);
            if (e.key === "Escape") {
              e.preventDefault();
              e.stopPropagation();
              shut();
              (e.target as HTMLInputElement).blur();
            }
          }}
          className="w-full min-w-0 text-[1.4vh] text-white placeholder:text-[#FFFFFF4D]"
        />
        <FaMagnifyingGlass className="ml-[0.8vh] h-[1.4vh] w-[1.4vh] text-[#FFFFFF66]" aria-hidden="true" />
      </div>
      {open &&
        rect &&
        createPortal(
          <div
            ref={listRef}
            className="tgi-admin pointer-events-auto fixed z-[80] overflow-y-auto rounded-[0.8vh] bg-[#1c1c1c] p-[0.5vh] shadow-[0_0_0_0.1vh_rgba(255,255,255,0.12),0_1.6vh_4vh_rgba(0,0,0,0.6)]"
            style={dropPlace(rect, 32 * vhPx(), Math.max(rect.width, 30 * vhPx()))}
          >
            {rows.length === 0 ? (
              <div className="px-[1.2vh] py-[1.2vh] text-[1.3vh] text-[#FFFFFF80]">{emptyText}</div>
            ) : (
              <div className="relative w-full" style={{ height: virtualizer.getTotalSize() }}>
                {virtualizer.getVirtualItems().map((v) => {
                  const o = rows[v.index];
                  if (o.head) {
                    return (
                      <span key={o.value} className="absolute left-0 top-0 flex w-full items-end px-[1vh] pb-[0.5vh] text-[1.1vh] font-semibold uppercase tracking-[0.08em] text-accent" style={{ height: HEAD * vhPx(), transform: `translateY(${v.start}px)` }}>
                        {o.label}
                      </span>
                    );
                  }
                  const custom = !o.lead && !options.some((x) => x.value === o.value);
                  return (
                    <button
                      key={o.value}
                      type="button"
                      onClick={() => pick(o.value)}
                      className={cn(
                        "absolute left-0 top-0 flex w-full cursor-pointer items-center gap-[1vh] rounded-[0.6vh] px-[1vh] transition-[background-color] duration-150 ease-out hover:bg-[#FFFFFF14]",
                        o.lead && "[box-shadow:inset_0.3vh_0_0_var(--green,#36ff9f)]",
                      )}
                      style={{ height: ROW * vhPx(), transform: `translateY(${v.start}px)` }}
                    >
                      {custom ? <FaPlus className="h-[1.3vh] w-[1.3vh] text-accent" aria-hidden="true" /> : renderIcon?.(o.value)}
                      <span className="flex min-w-0 flex-col">
                        <span className={cn("truncate text-[1.35vh] leading-[1.3]", custom ? "text-accent" : "text-white")}>{o.label}</span>
                        {(o.sub ?? o.value) !== o.label && <span className="truncate font-mono text-[1.15vh] leading-[1.3] text-[#FFFFFF73]">{o.sub ?? o.value}</span>}
                      </span>
                      {o.note && <span className="ml-auto shrink-0 pl-[1vh] text-[1.15vh] text-[#FFFFFF80]">{o.note}</span>}
                    </button>
                  );
                })}
              </div>
            )}
          </div>,
          document.body,
        )}
    </div>
  );
}

export default memo(SearchDropdown);

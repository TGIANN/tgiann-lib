import { memo, useEffect, useLayoutEffect, useMemo, useRef, useState, type KeyboardEvent } from "react";
import { createPortal } from "react-dom";
import { FaArrowRight, FaCheck, FaChevronDown, FaMagnifyingGlass, iconOf } from "../icons";
import { cn, dropPlace, vhPx } from "../utils";

export interface SelectOption {
  value: string;
  label: string;
  /** icon name (icons.ts) */
  icon?: string;
  /** how many of markIcon stand at the right of the row */
  marks?: number;
  markIcon?: string;
}

interface Props {
  value: string;
  options: SelectOption[];
  onChange: (value: string) => void;
  className?: string;
  /** placeholder of the search box (shown when the list is long) */
  searchPlaceholder?: string;
  /** a link under the list (where its options are made) */
  footer?: { label: string; onClick: () => void };
  /** a typed name the list lacks can be picked; the text of its row */
  customLabel?: (typed: string) => string;
  /** the line under a list cut at MAX_ROWS: how many more the search would find */
  moreLabel?: (count: number) => string;
}

/** a list longer than this gets a search box */
const SEARCH_FROM = 7;
/** rows drawn at once: a catalog of thousands (tattoos) stays quick in the game's browser, the search narrows it */
const MAX_ROWS = 200;

/** more than this many marks become one icon and the number: the label keeps its room */
const MAX_MARKS = 5;

/** Small icons at the right of a row, one for each place the option is used in. */
function Marks({ option }: { option?: SelectOption }) {
  if (!option?.marks || !option.markIcon) return null;
  const Mark = iconOf(option.markIcon);
  const many = option.marks > MAX_MARKS;
  return (
    <span className="flex shrink-0 items-center gap-[0.45vh] text-accent">
      {many && <span className="text-[1.25vh] tabular-nums">{option.marks}</span>}
      {Array.from({ length: many ? 1 : option.marks }, (_, i) => (
        <Mark key={i} className="h-[1.25vh] w-[1.25vh]" aria-hidden="true" />
      ))}
    </span>
  );
}

/** Dropdown with icons, a search box for long lists and keyboard control, in a portal (scroll containers do not clip it). */
function SelectField({ value, options, onChange, className, searchPlaceholder, footer, customLabel, moreLabel }: Props) {
  const [open, setOpen] = useState(false);
  const [query, setQuery] = useState("");
  const [active, setActive] = useState(0);
  const [rect, setRect] = useState<DOMRect | null>(null);
  const trigger = useRef<HTMLButtonElement>(null);
  const list = useRef<HTMLDivElement>(null);
  const current = options.find((o) => o.value === value);
  const searchable = options.length > SEARCH_FROM || !!customLabel;

  const rows = useMemo(() => {
    const q = query.trim().toLocaleLowerCase("tr");
    const hits = q ? options.filter((o) => o.label.toLocaleLowerCase("tr").includes(q) || o.value.toLowerCase().includes(q)) : options;
    const typed = customLabel ? query.trim().replace(/[^\w.:-]/g, "") : "";
    if (!typed || options.some((o) => o.value === typed)) return hits;
    return [...hits, { value: typed, label: customLabel!(typed) }];
  }, [options, query, customLabel]);
  const shown = useMemo(() => (rows.length > MAX_ROWS ? rows.slice(0, MAX_ROWS) : rows), [rows]);

  useLayoutEffect(() => {
    if (open && trigger.current) setRect(trigger.current.getBoundingClientRect());
  }, [open]);

  useEffect(() => {
    if (!open) return;
    const down = (e: MouseEvent) => {
      const target = e.target as Node;
      if (trigger.current?.contains(target) || list.current?.contains(target)) return;
      setOpen(false);
    };
    const scroll = (e: Event) => {
      if (list.current?.contains(e.target as Node)) return;
      setOpen(false);
    };
    document.addEventListener("mousedown", down, true);
    document.addEventListener("scroll", scroll, true);
    return () => {
      document.removeEventListener("mousedown", down, true);
      document.removeEventListener("scroll", scroll, true);
    };
  }, [open]);

  const show = () => {
    setQuery("");
    setActive(Math.max(0, options.findIndex((o) => o.value === value)));
    setOpen(true);
  };

  const pick = (v: string) => {
    setOpen(false);
    if (v !== value) onChange(v);
    trigger.current?.focus();
  };

  const onKey = (e: KeyboardEvent) => {
    if (e.key === "ArrowDown" || e.key === "ArrowUp") {
      e.preventDefault();
      if (!open) return show();
      const step = e.key === "ArrowDown" ? 1 : -1;
      setActive((i) => (shown.length ? (i + step + shown.length) % shown.length : 0));
    } else if (e.key === "Enter") {
      e.preventDefault();
      if (!open) return show();
      if (shown[active]) pick(shown[active].value);
    } else if (e.key === "Escape" && open) {
      // closes the list, never the panel
      e.preventDefault();
      e.stopPropagation();
      setOpen(false);
    }
  };

  useEffect(() => {
    if (!open) return;
    list.current?.querySelector(`[data-row="${active}"]`)?.scrollIntoView({ block: "nearest" });
  }, [active, open]);

  const Icon = current?.icon ? iconOf(current.icon) : null;

  return (
    <>
      <button
        ref={trigger}
        type="button"
        aria-haspopup="listbox"
        aria-expanded={open}
        onClick={() => (open ? setOpen(false) : show())}
        onKeyDown={onKey}
        className={cn(
          "flex h-[4vh] w-[28vh] cursor-pointer items-center gap-[0.9vh] rounded-[0.6vh] border bg-[#1c1c1c] pl-[1.2vh] pr-[1.1vh] text-left transition-[border-color,background-color] duration-150 ease-out hover:bg-[#222222]",
          open ? "border-accent" : "border-[#FFFFFF14]",
          className,
        )}
      >
        {Icon && <Icon className="h-[1.4vh] w-[1.4vh] shrink-0 text-accent" aria-hidden="true" />}
        <span className={cn("min-w-0 flex-1 truncate text-[1.4vh]", current ? "text-white" : "text-[#FFFFFF66]")}>{current?.label ?? ""}</span>
        <FaChevronDown className={cn("h-[1.1vh] w-[1.1vh] shrink-0 text-[#FFFFFF80] transition-[transform,translate,scale,rotate] duration-150", open && "rotate-180")} aria-hidden="true" />
      </button>
      {open &&
        rect &&
        createPortal(
          <div
            ref={list}
            role="listbox"
            onKeyDown={onKey}
            className="tgi-admin pointer-events-auto fixed z-[80] flex flex-col overflow-hidden rounded-[0.8vh] bg-[#1c1c1c] shadow-[0_0_0_0.1vh_rgba(255,255,255,0.12),0_1.6vh_4vh_rgba(0,0,0,0.6)]"
            style={dropPlace(rect, ((searchable ? 4.2 : 0) + (footer ? 4.2 : 0) + 31) * vhPx(), Math.max(rect.width, 24 * vhPx()))}
          >
            {searchable && (
              <div className="flex h-[4.2vh] shrink-0 items-center gap-[0.9vh] border-b border-[#FFFFFF14] px-[1.2vh]">
                <FaMagnifyingGlass className="h-[1.3vh] w-[1.3vh] shrink-0 text-[#FFFFFF66]" aria-hidden="true" />
                <input
                  autoFocus
                  value={query}
                  placeholder={searchPlaceholder}
                  onChange={(e) => {
                    setQuery(e.target.value);
                    setActive(0);
                  }}
                  className="w-full min-w-0 text-[1.4vh] text-white placeholder:text-[#FFFFFF4D]"
                />
              </div>
            )}
            <div className="max-h-[30vh] min-h-0 overflow-y-auto p-[0.5vh]">
              {shown.map((o, i) => {
                const RowIcon = o.icon ? iconOf(o.icon) : null;
                const selected = o.value === value;
                return (
                  <button
                    key={o.value}
                    type="button"
                    role="option"
                    aria-selected={selected}
                    data-row={i}
                    onMouseEnter={() => setActive(i)}
                    onClick={() => pick(o.value)}
                    className={cn(
                      "flex h-[3.8vh] w-full cursor-pointer items-center gap-[1vh] rounded-[0.6vh] px-[1vh] text-left transition-[background-color] duration-100",
                      i === active ? "bg-[#FFFFFF14]" : "bg-transparent",
                    )}
                  >
                    {RowIcon && <RowIcon className={cn("h-[1.4vh] w-[1.4vh] shrink-0", selected ? "text-accent" : "text-[#FFFFFFA6]")} aria-hidden="true" />}
                    <span className={cn("min-w-0 flex-1 truncate text-[1.35vh]", selected ? "font-semibold text-white" : "text-[#FFFFFFD9]")}>{o.label}</span>
                    <Marks option={o} />
                    {selected && <FaCheck className="h-[1.2vh] w-[1.2vh] shrink-0 text-accent" aria-hidden="true" />}
                  </button>
                );
              })}
              {rows.length > shown.length && moreLabel && (
                <p className="px-[1vh] py-[0.8vh] text-[1.25vh] text-[#FFFFFF66]">{moreLabel(rows.length - shown.length)}</p>
              )}
            </div>
            {footer && (
              <button
                type="button"
                onClick={() => {
                  setOpen(false);
                  footer.onClick();
                }}
                className="flex h-[4.2vh] shrink-0 cursor-pointer items-center gap-[0.9vh] border-t border-[#FFFFFF14] px-[1.5vh] text-left text-[1.3vh] font-medium text-accent transition-[background-color] duration-150 ease-out hover:bg-[#FFFFFF0A]"
              >
                <span className="min-w-0 flex-1 truncate">{footer.label}</span>
                <FaArrowRight className="h-[1.1vh] w-[1.1vh] shrink-0" aria-hidden="true" />
              </button>
            )}
          </div>,
          document.body,
        )}
    </>
  );
}

export default memo(SelectField);

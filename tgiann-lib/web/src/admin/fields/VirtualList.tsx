import { useEffect, useRef, type ReactNode } from "react";
import { useVirtualizer } from "@tanstack/react-virtual";
import { cn, vhPx } from "../utils";

interface Props<T> {
  items: T[];
  renderItem: (item: T, index: number) => ReactNode;
  /** estimated row height in vh; rows measure themselves after mount */
  estimateSize: number;
  gap?: number;
  getItemKey: (item: T, index: number) => string | number;
  empty?: ReactNode;
  className?: string;
  /** scroll to this row (a new object on every request) and focus its first input */
  reveal?: { key: string | number } | null;
}

/** The row in view (the list and every scrolling parent) with its first input focused. */
export function revealElement(el: Element | null | undefined) {
  if (!el) return;
  el.scrollIntoView({ block: "nearest" });
  el.querySelector<HTMLInputElement>("input:not([disabled])")?.focus({ preventScroll: true });
}

export default function VirtualList<T>({ items, renderItem, estimateSize, gap = 0, getItemKey, empty, className, reveal }: Props<T>) {
  const scrollRef = useRef<HTMLDivElement>(null);
  const virtualizer = useVirtualizer({
    count: items.length,
    getScrollElement: () => scrollRef.current,
    estimateSize: () => estimateSize * vhPx(),
    overscan: 6,
    gap: gap * vhPx(),
    getItemKey: (index) => getItemKey(items[index], index),
  });

  // a row added at the end of a long list: scroll there, then the row renders and is brought into view
  useEffect(() => {
    if (!reveal) return;
    const index = items.findIndex((item, i) => getItemKey(item, i) === reveal.key);
    if (index < 0) return;
    virtualizer.scrollToIndex(index, { align: "end" });
    const frame = requestAnimationFrame(() => revealElement(scrollRef.current?.querySelector(`[data-index="${index}"]`)));
    return () => cancelAnimationFrame(frame);
    // only a new reveal request scrolls, not every change of the rows
  }, [reveal]);

  return (
    <div ref={scrollRef} className={cn("overflow-y-auto", className)}>
      {items.length === 0 ? (
        empty
      ) : (
        <div className="relative w-full" style={{ height: virtualizer.getTotalSize() }}>
          {virtualizer.getVirtualItems().map((row) => (
            <div
              key={row.key}
              data-index={row.index}
              ref={virtualizer.measureElement}
              className="absolute left-0 top-0 w-full"
              style={{ transform: `translateY(${Math.round(row.start)}px)` }}
            >
              {renderItem(items[row.index], row.index)}
            </div>
          ))}
        </div>
      )}
    </div>
  );
}

import { createContext, type ReactNode, useContext, useMemo, useSyncExternalStore } from "react";
import { absPath, type FieldCtx } from "./fieldCtx";

/** The field under the mouse or holding the focus, as a record path: an embed preview of the same record shows
 *  what that field changes (tgiAdminEmbedFocus). */
export interface HoverField {
  file: string;
  key: string;
  path: string;
}

let current: HoverField | null = null;
const listeners = new Set<() => void>();

function set(next: HoverField | null) {
  if (current === next || (current && next && current.file === next.file && current.key === next.key && current.path === next.path)) return;
  current = next;
  for (const fn of listeners) fn();
}

function subscribe(fn: () => void) {
  listeners.add(fn);
  return () => void listeners.delete(fn);
}

export function useHoverField(): HoverField | null {
  return useSyncExternalStore(subscribe, () => current);
}

interface Handlers {
  onMouseEnter: () => void;
  onMouseLeave: () => void;
  onFocus: () => void;
}

const HoverContext = createContext<Handlers | null>(null);

/** Gives one card field its hover handlers; the field's own root element (FieldRow, the bare field box) takes them,
 *  so no wrapper element sits between the card's rows (their divider lines stay as they are). */
export function HoverArea({ ctx, path, children }: { ctx: FieldCtx; path: string; children: ReactNode }) {
  const handlers = useMemo<Handlers>(() => {
    const field = { file: ctx.file, key: ctx.key, path: absPath(ctx, path) };
    const mark = () => set(field);
    return {
      onMouseEnter: mark,
      onFocus: mark,
      onMouseLeave: () => {
        if (current && current.file === field.file && current.key === field.key && current.path === field.path) set(null);
      },
    };
  }, [ctx, path]);
  return <HoverContext.Provider value={handlers}>{children}</HoverContext.Provider>;
}

/** The hover handlers of the card field this element is the root of (none outside a card field). */
export function useHoverHandlers(): Partial<Handlers> {
  return useContext(HoverContext) ?? {};
}

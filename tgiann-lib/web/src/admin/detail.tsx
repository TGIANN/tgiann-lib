import { createContext, memo, useEffect, useMemo } from "react";
import { FaArrowLeft } from "./icons";
import { useAdminSelector, useT } from "./store";
import { useText } from "./text";
import type { FieldSpec, Rec } from "./types";
import { getAt, sectionOf, setAt } from "./utils";
import { type FieldCtx } from "./fieldCtx";
import Card from "./Card";
import Button from "./fields/Button";
import { FloatCard, FloatToggle } from "./float";

export type ListSpec = Extract<FieldSpec, { widget: "list" }>;

/** A list row opened in the editor: the list's path in the record, the row index (0-based) and the list spec. */
export interface DetailTarget {
  path: string;
  index: number;
  spec: ListSpec;
}

/** Lets a list of the editor open one of its rows as a sub editor; null inside a sub editor (one level only). */
export const DetailContext = createContext<((target: DetailTarget) => void) | null>(null);

/** The sub editor of one list row: Back + the row's title, the detail cards writing into the row. */
function DetailView({ target, ctx, onBack }: { target: DetailTarget; ctx: FieldCtx; onBack: () => void }) {
  const t = useT();
  const { text } = useText();
  const list = getAt(ctx.record, target.path);
  const row = Array.isArray(list) ? (list[target.index] as Rec | undefined) : undefined;

  // the row went away (the list shrank, another admin removed it): back to the record
  useEffect(() => {
    if (!row) onBack();
  }, [row, onBack]);

  // Esc goes back first; fields and dialogs that handle Esc themselves mark it handled. Not while the panel is
  // hidden behind a world tool: that tool's Esc is not for the panel.
  const minimized = useAdminSelector((s) => s.admin.minimized);
  useEffect(() => {
    if (minimized) return;
    const onKey = (e: KeyboardEvent) => {
      if (e.key !== "Escape" || e.defaultPrevented) return;
      e.preventDefault();
      onBack();
    };
    document.addEventListener("keydown", onKey);
    return () => document.removeEventListener("keydown", onKey);
  }, [onBack, minimized]);

  const rowCtx = useMemo<FieldCtx | null>(() => {
    if (!row) return null;
    const { path, index } = target;
    return {
      file: ctx.file,
      key: ctx.key,
      record: row,
      root: ctx.record,
      base: `${path}.${index + 1}`,
      sectionFor: () => sectionOf(path),
      get: (p) => getAt(row, p),
      set: (p, v) => {
        const rows = (getAt(ctx.record, path) as Rec[] | undefined) ?? [];
        // "" replaces the whole row (a clipboard paste)
        ctx.set(path, rows.map((x, j) => (j === index ? (p ? setAt(x, p, v) : v) : x)));
      },
    };
  }, [row, target, ctx]);

  if (!rowCtx || !row) return null;
  const detail = target.spec.detail!;
  return (
    <DetailContext.Provider value={null}>
      <div className="flex flex-col gap-[1.6vh] pb-[4vh]">
        {/* Back, the title and the pinned cards (live previews) stick to the top while the cards below scroll */}
        <div className="sticky top-0 z-10 flex flex-col gap-[1.6vh] bg-[#0e0e0e] pb-[0.4vh]">
          <div className="flex items-center gap-[1.2vh]">
            <Button variant="ghost" icon={FaArrowLeft} onClick={onBack}>
              {t("ADMIN_BACK")}
            </Button>
            <span className="min-w-0 flex-1 truncate text-[1.8vh] font-semibold leading-[1.2] text-white">{text(detail.title, row, ctx.key)}</span>
            {detail.cards.map((c, i) => c.float && <FloatToggle key={`float${i}`} spec={c} />)}
          </div>
          {detail.cards.map((c, i) => c.pinned && <Card key={`pin${i}`} spec={c} ctx={rowCtx} />)}
        </div>
        {detail.cards.map((c, i) => !c.pinned && !c.float && <Card key={i} spec={c} ctx={rowCtx} />)}
        {detail.cards.map((c, i) => c.float && <FloatCard key={`float${i}`} spec={c} ctx={rowCtx} />)}
      </div>
    </DetailContext.Provider>
  );
}

export default memo(DetailView);

import "../../css/keyHints.css";
import { useState } from "react";
import { AnimatePresence, motion } from "framer-motion";
import { useNuiEvent } from "fivem-nui-react";
import KeyGlyph from "./KeyGlyph";

type Part = { keys?: string[]; label?: string; hint?: string };
type Row = Part & { active?: boolean; parts?: Part[] };
type Item = { label: string; group?: string; chosen?: boolean; italic?: boolean };
type HintSet = { key: string; order: number; rows: Row[] };
type HintList = { key: string; items: Item[]; index: number };

const enter = {
  initial: { opacity: 0, y: "1.2vh" },
  animate: { opacity: 1, y: "0vh" },
  exit: { opacity: 0, y: "1vh", transition: { duration: 0.15, ease: "easeOut" } },
  transition: { type: "spring", bounce: 0, duration: 0.3 },
} as const;

// rows shown around the selected one; the wheel wraps
const AROUND = 3;
const FADE: Record<number, string> = { 2: "key_hints_fade_2", 3: "key_hints_fade_3" };

function PartView({ part, active }: { part: Part; active?: boolean }) {
  return (
    <span className="key_hints_part">
      {part.keys && part.keys.length > 0 && (
        <span className="key_hints_keys">
          {part.keys.map((glyph, i) => (
            <KeyGlyph key={i} glyph={glyph} active={active} />
          ))}
        </span>
      )}
      {part.label && <span className="key_hints_label">{part.label}</span>}
      {part.hint && <span className="key_hints_muted">{part.hint}</span>}
    </span>
  );
}

function ListView({ list }: { list: HintList }) {
  const { items } = list;
  const selected = list.index - 1;
  const size = AROUND * 2 + 1;
  const from = Math.max(0, Math.min(selected - AROUND, items.length - size));
  const rows = items.slice(from, from + size).map((item, i) => ({ item, at: from + i }));

  return (
    <div className="key_hints_list">
      <div className="key_hints_list_head">
        <KeyGlyph glyph="b_115" />
      </div>
      {rows.map(({ item, at }) => {
        const active = at === selected;
        const newGroup = item.group !== undefined && (at === from || items[at - 1].group !== item.group);
        const cls = ["key_hints_item", active ? "key_hints_item_active" : FADE[Math.min(Math.abs(at - selected), 3)] ?? "", item.italic && !active ? "key_hints_italic" : ""];
        return (
          <div key={at} className="key_hints_item_wrap">
            {newGroup && <span className={at === from ? "key_hints_group key_hints_group_first" : "key_hints_group"}>{item.group}</span>}
            <div className={cls.join(" ")}>
              {item.chosen && <span className="key_hints_check" aria-hidden />}
              <span className="key_hints_item_label">{item.label}</span>
            </div>
          </div>
        );
      })}
    </div>
  );
}

// Bottom right: the keys of every script that shows some, one set under the other in the order they came. A held key
// can open a list above its set; the client moves the selection with the mouse wheel.
function KeyHints() {
  const [sets, setSets] = useState<Record<string, HintSet>>({});
  const [list, setList] = useState<HintList | null>(null);

  useNuiEvent<{ key: string; order?: number; rows: Row[] | false }>("keyHintsSet", (data) => {
    setSets((old) => {
      const next = { ...old };
      if (data.rows) next[data.key] = { key: data.key, order: data.order ?? 0, rows: data.rows };
      else delete next[data.key];
      return next;
    });
  });
  useNuiEvent<{ key: string; items: Item[] | false; index?: number }>("keyHintsList", (data) => {
    setList(data.items ? { key: data.key, items: data.items, index: data.index ?? 1 } : null);
  });
  useNuiEvent<{ key: string; index: number }>("keyHintsIndex", (data) => {
    setList((old) => (old && old.key === data.key ? { ...old, index: data.index } : old));
  });

  const ordered = Object.values(sets).sort((a, b) => a.order - b.order);

  return (
    <div className="key_hints">
      <AnimatePresence>
        {ordered.map((set) => (
          <motion.div key={set.key} {...enter} className="key_hints_set">
            {list && list.key === set.key && <ListView list={list} />}
            {set.rows.map((row, i) => (
              <div key={i} className="key_hints_pill">
                {(row.parts ?? [row]).map((part, j) => (
                  <PartView key={j} part={part} active={row.active} />
                ))}
              </div>
            ))}
          </motion.div>
        ))}
      </AnimatePresence>
    </div>
  );
}

export default KeyHints;

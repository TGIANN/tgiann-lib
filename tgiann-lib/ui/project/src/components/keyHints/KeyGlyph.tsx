const KEY_URLS = import.meta.glob<string>("../../svg/keys/*.svg", { eager: true, import: "default" });
const MOUSE_URLS = import.meta.glob<string>("../../svg/mouseButtons/*.svg", { eager: true, import: "default" });

const SPECIAL_KEYS: Record<string, string> = {
  b_100: "mouseLeftClick",
  b_101: "mouseRightClick",
  b_115: "mouseScroll",
  b_116: "mouseScroll",
  b_117: "mouseScroll",
  b_194: "arrowUpKey",
  b_195: "arrowDownKey",
  b_196: "arrowLeftKey",
  b_197: "arrowRightKey",
  b_198: "deleteKey",
  b_199: "escKey",
  b_200: "insertKey",
  b_201: "endKey",
  b_1000: "shiftKey",
  b_1001: "shiftKey",
  b_1002: "tabKey",
  b_1003: "enterKey",
  b_1004: "backspaceKey",
  b_1008: "homeKey",
  b_1009: "pageUpKey",
  b_1010: "pageDownKey",
  b_1012: "capsLockKey",
  b_1013: "ctrlKey",
  b_1014: "ctrlKey",
  b_1015: "altKey",
  b_1016: "altKey",
  b_2000: "spaceKey",
};

function iconName(glyph: string) {
  if (glyph.startsWith("t_")) {
    const key = glyph.slice(2);
    if (/^[A-Za-z]$/.test(key)) return `${key.toLowerCase()}Key`;
    if (/^[0-9]$/.test(key)) return `num${key}Key`;
    return null;
  }
  if (SPECIAL_KEYS[glyph]) return SPECIAL_KEYS[glyph];
  const code = Number(glyph.slice(2));
  if (code >= 170 && code <= 181) return `f${code - 169}Key`;
  if (code >= 136 && code <= 145) return `num${code - 136}Key`;
  return null;
}

function iconUrl(name: string) {
  return KEY_URLS[`../../svg/keys/${name}.svg`] ?? MOUSE_URLS[`../../svg/mouseButtons/${name}.svg`];
}

// One key from a control glyph (GetControlInstructionalButton). The icon is a mask so it takes the text color:
// white, or the accent while active. A key without an icon is drawn as a key cap with its name.
export default function KeyGlyph({ glyph, active = false }: { glyph: string; active?: boolean }) {
  const name = iconName(glyph);
  const url = name ? iconUrl(name) : undefined;
  const color = active ? "key_hints_accent" : "";

  if (!url) {
    return <span className={`key_hints_cap ${color}`}>{glyph.startsWith("t_") ? glyph.slice(2) : "?"}</span>;
  }
  return <span className={`key_hints_icon ${color}`} style={{ maskImage: `url("${url}")` }} aria-hidden />;
}

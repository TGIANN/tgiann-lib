import { useEffect, useRef, useState } from "react";
import { AnimatePresence, motion } from "framer-motion";
import { fetchNui, useNuiEvent } from "fivem-nui-react";
import { useSelector } from "react-redux";
import "../../css/inputMenu.css";
import { GameRender } from "../../GameRender";
import { copyText } from "../../functions/copyText";
import { RootState } from "../../types";

const FOCUS_WAIT = 500; // ms the silent attempt waits for the keyboard focus Lua just gave

type CopyRequest = { id: number; text: string };

function parseRequest(data: unknown): CopyRequest | null {
  if (typeof data !== "object" || data === null) return null;
  if (!("id" in data) || typeof data.id !== "number") return null;
  if (!("text" in data) || typeof data.text !== "string") return null;
  return { id: data.id, text: data.text };
}

function parseId(data: unknown): number | null {
  if (typeof data !== "object" || data === null || !("id" in data) || typeof data.id !== "number") return null;
  return data.id;
}

/** Resolves once the page has focus, or after `ms`. */
function waitForFocus(ms: number): Promise<void> {
  if (document.hasFocus()) return Promise.resolve();
  return new Promise((resolve) => {
    const done = () => {
      window.clearTimeout(timer);
      window.removeEventListener("focus", done);
      resolve();
    };
    const timer = window.setTimeout(done, ms);
    window.addEventListener("focus", done);
  });
}

/** Asks Lua whether the request is still current; the window opens only on a yes. */
async function askToOpen(id: number): Promise<boolean> {
  try {
    const res: unknown = await fetchNui("copyText:silent", { id, copied: false });
    return typeof res === "object" && res !== null && "open" in res && res.open === true;
  } catch {
    return false;
  }
}

/**
 * tgiLib.CopyText: Lua asks for a copy, the page tries it silently; the browser only copies inside a real click or
 * key press, so when it refuses, this window shows the text and its button / Enter / Ctrl+C does the copy. Every
 * message carries the request id, so a late answer or a cancelled request never opens or closes the wrong window.
 */
function CopyWindow() {
  const lang = useSelector((state: RootState) => state.lang);
  const [shown, setShown] = useState<CopyRequest | null>(null);
  const currentId = useRef<number | null>(null);
  const box = useRef<HTMLTextAreaElement>(null);

  useNuiEvent<unknown>("copyText", (data) => {
    const request = parseRequest(data);
    if (!request) return;
    currentId.current = request.id;
    void waitForFocus(FOCUS_WAIT).then(async () => {
      if (currentId.current !== request.id) return;
      if (copyText(request.text)) {
        fetchNui("copyText:silent", { id: request.id, copied: true }).catch(() => undefined);
        return;
      }
      if ((await askToOpen(request.id)) && currentId.current === request.id) setShown(request);
    });
  });

  // Lua ended the request itself (timeout, focus lost)
  useNuiEvent<unknown>("copyText:cancel", (data) => {
    if (parseId(data) !== currentId.current) return;
    currentId.current = null;
    setShown(null);
  });

  // the one way a request ends from the page: the first call wins, later ones find no current id
  const close = (copied: boolean) => {
    const id = currentId.current;
    if (id === null) return;
    currentId.current = null;
    setShown(null);
    fetchNui("copyText:close", { id, copied }).catch(() => undefined);
  };

  const copy = () => {
    const el = box.current;
    if (!el) return;
    el.focus();
    el.select();
    // the copy event below closes the window; this only covers a browser that copies without firing it
    if (document.execCommand("copy")) close(true);
  };

  useEffect(() => {
    if (!shown) return;
    box.current?.focus();
    box.current?.select();
    // capture phase on window: the keys must not also reach a core menu / admin panel underneath
    const onKeyDown = (e: KeyboardEvent) => {
      if (e.key !== "Escape" && e.key !== "Enter") return;
      e.preventDefault();
      e.stopImmediatePropagation();
      if (e.key === "Escape") close(false);
      else if (!e.repeat) copy();
    };
    // button, Enter (execCommand) and Ctrl+C all fire this; writing the text here makes a collapsed or partial
    // selection copy the whole text
    const onCopy = (e: ClipboardEvent) => {
      if (!e.clipboardData) return;
      e.preventDefault();
      e.clipboardData.setData("text/plain", shown.text);
      close(true);
    };
    window.addEventListener("keydown", onKeyDown, true);
    document.addEventListener("copy", onCopy);
    return () => {
      window.removeEventListener("keydown", onKeyDown, true);
      document.removeEventListener("copy", onCopy);
    };
  }, [shown]);

  return (
    <AnimatePresence>
      {shown ? (
        <motion.div
          className="input_menu_main_container"
          initial={{ opacity: 0 }}
          animate={{ opacity: 1 }}
          exit={{ opacity: 0 }}
          transition={{ duration: 0.15, ease: "easeOut" }}
        >
          <div className="input_menu_container">
            <GameRender />
            <div className="input_menu_header">
              <div className="input_menu_header_label">{lang.COPY_WINDOW_TITLE}</div>
              <div className="menu_bottom_divider" style={{ margin: 0 }}></div>
              <div className="input_menu_header_desc">{lang.COPY_WINDOW_DESC}</div>
            </div>
            <textarea
              ref={box}
              readOnly
              value={shown.text}
              spellCheck={false}
              onFocus={(e) => e.target.select()}
              className="copy_window_text"
            />
            <div className="input_menu_buttons">
              <div className="input_menu_button input_cancel_button" onClick={() => close(false)}>
                {lang.CANCEL}
              </div>
              <div className="input_menu_button input_done_button" onClick={copy}>
                {lang.COPY_WINDOW_COPY}
              </div>
            </div>
          </div>
        </motion.div>
      ) : undefined}
    </AnimatePresence>
  );
}

export default CopyWindow;

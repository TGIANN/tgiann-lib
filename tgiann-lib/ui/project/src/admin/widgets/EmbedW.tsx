import { useCallback, useEffect, useLayoutEffect, useMemo, useRef, useState } from "react";
import { isEnvBrowser } from "fivem-nui-react";
import { adminApi } from "../api";
import { type FieldCtx } from "../fieldCtx";
import { useAdminSelector, useT } from "../store";
import { type FieldSpec } from "../types";
import { useHoverField } from "../hover";

/** A record path as a path inside the row at base ("" = outside it). */
function relPath(base: string | undefined, path: string): string {
  if (!base) return path;
  return path.startsWith(`${base}.`) ? path.slice(base.length + 1) : "";
}

/** A page of the script's own NUI inside the card (a live preview, a tool): it gets the value, the row, the record and
 *  the listed files' records with every change, and draws what it wants. It may ask for a script action
 *  (AdminPanel.OnAction) with { type: "tgiAdminEmbedAction", id, action, values?, hide? } and gets
 *  { type: "tgiAdminEmbedActionResult", id, result } back (hide: the panel hides while the action runs).
 *  { type: "tgiAdminEmbedFocus", path } names the field under the mouse (a path of the row, "" = none). */
export function EmbedW({ spec, ctx, fill, fit }: { spec: Extract<FieldSpec, { widget: "embed" }>; ctx: FieldCtx; fill?: boolean; fit?: boolean }) {
  const t = useT();
  const resource = useAdminSelector((s) => s.admin.resource);
  const allRecords = useAdminSelector((s) => s.admin.records);
  const lookups = useAdminSelector((s) => s.admin.lookups);
  const frame = useRef<HTMLIFrameElement>(null);
  // fill: the visible height in vh, measured once from the space the tab leaves (the page sizes its body to it)
  const box = useRef<HTMLDivElement>(null);
  const [fillVh, setFillVh] = useState<number | null>(null);
  useLayoutEffect(() => {
    if (!fill || !box.current) return;
    setFillVh(Math.floor((box.current.clientHeight / (window.innerHeight / 100)) * 10) / 10);
  }, [fill]);
  const value = ctx.get(spec.path);
  const root = ctx.root ?? ctx.record;
  const records = useMemo(() => Object.fromEntries((spec.files ?? []).map((f) => [f, allRecords[f] ?? {}])), [spec.files, allRecords]);

  const post = useCallback(() => {
    frame.current?.contentWindow?.postMessage(
      {
        type: "tgiAdminEmbed",
        value,
        row: ctx.record,
        root,
        key: ctx.key,
        records,
        lookups: { items: lookups.items, itemImages: lookups.itemImages, language: lookups.language, custom: lookups.custom },
      },
      "*",
    );
  }, [value, ctx.record, root, ctx.key, records, lookups]);

  useEffect(post, [post]);

  // the field under the mouse in the same record, as a path of this embed's row ("" when none): the page may
  // outline what that field changes. A message of its own, the data above is not posted again for a hover.
  const hover = useHoverField();
  const focus = hover && hover.file === ctx.file && hover.key === ctx.key ? relPath(ctx.base, hover.path) : "";
  const postFocus = useCallback(() => frame.current?.contentWindow?.postMessage({ type: "tgiAdminEmbedFocus", path: focus }, "*"), [focus]);
  useEffect(postFocus, [postFocus]);
  const onLoad = useCallback(() => {
    post();
    postFocus();
  }, [post, postFocus]);

  useEffect(() => {
    const onMessage = (e: MessageEvent) => {
      const msg = e.data as { type?: string; id?: unknown; action?: unknown; values?: unknown; hide?: unknown } | null;
      if (!msg || msg.type !== "tgiAdminEmbedAction" || typeof msg.action !== "string") return;
      const source = frame.current?.contentWindow;
      if (!source || e.source !== source) return;
      void adminApi.action({ action: msg.action, file: ctx.file, key: ctx.key, values: msg.values, hide: msg.hide === true }).then((result) => {
        source.postMessage({ type: "tgiAdminEmbedActionResult", id: msg.id, result }, "*");
      });
    };
    window.addEventListener("message", onMessage);
    return () => window.removeEventListener("message", onMessage);
  }, [ctx.file, ctx.key]);

  const height = `${spec.height ?? 50}vh`;
  // fit: as big as the box it sits in (a float card window the admin resizes), the page follows its own size
  // the browser preview has no cfx-nui pages
  if (isEnvBrowser()) {
    return (
      <div className={fill || fit ? "flex min-h-0 flex-1 items-center justify-center rounded-[0.8vh] bg-[#00000033] text-[1.3vh] text-[#FFFFFF66]" : "flex items-center justify-center rounded-[0.8vh] bg-[#00000033] text-[1.3vh] text-[#FFFFFF66]"} style={fill || fit ? undefined : { height }}>
        {t("ADMIN_EMBED_PREVIEW", spec.page)}
      </div>
    );
  }
  const src = `https://cfx-nui-${resource}/${spec.page}`;
  if (fill) {
    return (
      <div ref={box} className="min-h-0 flex-1 overflow-hidden">
        {fillVh !== null && <iframe ref={frame} title={spec.page} src={`${src}${src.includes("?") ? "&" : "?"}h=${fillVh}`} onLoad={onLoad} className="block h-[100vh] w-full border-0" />}
      </div>
    );
  }
  if (fit) {
    return <iframe ref={frame} title={spec.page} src={src} onLoad={onLoad} className="block min-h-0 w-full flex-1 rounded-[0.8vh] border-0 bg-[#00000033]" />;
  }
  // viewport "screen": the page is as tall as the screen, so its vh sizes match the game, and only its top shows
  if (spec.viewport === "screen") {
    return (
      <div className="w-full overflow-hidden rounded-[0.8vh] bg-[#00000033]" style={{ height }}>
        <iframe ref={frame} title={spec.page} src={src} onLoad={onLoad} className="block h-[100vh] w-full border-0" />
      </div>
    );
  }
  return <iframe ref={frame} title={spec.page} src={src} onLoad={onLoad} className="w-full rounded-[0.8vh] border-0 bg-[#00000033]" style={{ height }} />;
}

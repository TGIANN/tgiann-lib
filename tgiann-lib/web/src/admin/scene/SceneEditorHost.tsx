import { lazy, Suspense, useCallback, useEffect, useState } from "react";
import { isEnvBrowser, useNuiEvent } from "fivem-nui-react";
import { parseHint, parseLang, parseRequest, parseState, parseToast, type SceneLang, type SceneRequest, type SceneState, type SceneToast } from "./types";

// the editor's screen and the admin styles load the first time a scene editor opens
const SceneEditor = lazy(() => import("./SceneEditor"));

/** Mounted once in App: the screen of the admin lib scene editor (toolbar, selection panel, lists, hint line). */
export default function SceneEditorHost() {
  const [open, setOpen] = useState(false);
  const [lang, setLang] = useState<SceneLang>({});
  const [state, setState] = useState<SceneState | null>(null);
  const [request, setRequest] = useState<SceneRequest | null>(null);
  const [toast, setToast] = useState<SceneToast | null>(null);

  useNuiEvent<unknown>("sceneEditor:open", (data) => {
    setLang(parseLang(data));
    setState(null);
    setRequest(null);
    setToast(null);
    setOpen(true);
  });
  useNuiEvent<unknown>("sceneEditor:state", (data) => setState(parseState(data)));
  useNuiEvent<unknown>("sceneEditor:hint", (data) => setState((s) => (s ? { ...s, hint: parseHint(data) } : s)));
  useNuiEvent<unknown>("sceneEditor:menu", (data) => setRequest(parseRequest("menu", data)));
  useNuiEvent<unknown>("sceneEditor:input", (data) => setRequest(parseRequest("input", data)));
  useNuiEvent<unknown>("sceneEditor:catalog", (data) => setRequest(parseRequest("catalog", data)));
  useNuiEvent<{ id?: unknown }>("sceneEditor:dismiss", (data) => setRequest((r) => (r && r.id === data?.id ? null : r)));
  useNuiEvent<unknown>("sceneEditor:toast", (data) => setToast(parseToast(data)));
  useNuiEvent("sceneEditor:close", () => setOpen(false));

  const closeRequest = useCallback(() => setRequest(null), []);

  useEffect(() => {
    // dev server only: ?scene opens the sample editor in the browser
    if (!import.meta.env.DEV || !isEnvBrowser()) return;
    const params = new URLSearchParams(window.location.search);
    if (!params.has("scene")) return;
    void import("./mock").then((m) => {
      setLang(m.mockLang);
      setState(m.mockState);
      if (params.get("scene") === "catalog") {
        setRequest(m.mockRequest);
        setToast(m.mockToast);
      }
      setOpen(true);
    });
  }, []);

  if (!open) return null;
  return (
    <Suspense fallback={null}>
      <SceneEditor lang={lang} state={state} request={request} toast={toast} onRequestClosed={closeRequest} />
    </Suspense>
  );
}

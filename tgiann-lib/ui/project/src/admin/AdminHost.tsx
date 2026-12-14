import { lazy, Suspense, useEffect } from "react";
import { Provider, useSelector } from "react-redux";
import { isEnvBrowser, useNuiEvent } from "fivem-nui-react";
import { adminStore, applyPatchFrom, close, memberGone, pushToast, setCoreLang, setLookup, setMember, setMinimized, setSnapshot, useAdminDispatch, useAdminSelector } from "./store";
import type { Patch, Snapshot } from "./types";
import type { RootState } from "../types";
import { adminApi } from "./api";
import PanelErrorBoundary from "./PanelErrorBoundary";

// the panel and its styles load the first time a panel opens
const AdminPanel = lazy(() => import("./AdminPanel"));

function Host({ coreLang }: { coreLang: Record<string, string> }) {
  const dispatch = useAdminDispatch();
  const open = useAdminSelector((s) => s.admin.open);

  useEffect(() => {
    dispatch(setCoreLang(coreLang));
  }, [coreLang, dispatch]);

  useNuiEvent<Snapshot>("adminPanel:open", (data) => dispatch(setSnapshot(data)));
  // a panel may show several resources (schema.host members): patches and lookups name the one they belong to
  useNuiEvent<{ resource?: string; patch: Patch }>("adminPanel:patch", (data) => dispatch(applyPatchFrom(data)));
  useNuiEvent<{ resource?: string; name: string; key: string; value?: unknown }>("adminPanel:lookup", (data) => dispatch(setLookup(data)));
  useNuiEvent<Snapshot>("adminPanel:member", (data) => dispatch(setMember(data)));
  useNuiEvent<string>("adminPanel:memberGone", (resource) => dispatch(memberGone(resource)));
  useNuiEvent<boolean>("adminPanel:minimize", (on) => dispatch(setMinimized(on)));
  useNuiEvent("adminPanel:close", () => dispatch(close()));
  // a notification of the script while its panel covers the screen (AdminPanel.Toast)
  useNuiEvent<{ text: string; tone?: "error" | "info" }>("adminPanel:toast", (data) => dispatch(pushToast(data.text, data.tone === "error" ? "error" : "info")));

  useEffect(() => {
    // dev server only: the sample data never ships in the build
    if (!import.meta.env.DEV || !isEnvBrowser()) return;
    // browser preview: ?admin opens the sample panel
    const params = new URLSearchParams(window.location.search);
    if (!params.has("admin")) return;
    void import("./mock").then((m) => m.openMock(dispatch, params));
  }, [dispatch]);

  if (!open) return null;
  return (
    <PanelErrorBoundary
      onClose={() => {
        void adminApi.close();
        dispatch(close());
      }}
    >
      <Suspense fallback={null}>
        <AdminPanel />
      </Suspense>
    </PanelErrorBoundary>
  );
}

/** Mounted once in App: listens for "adminPanel:*" messages from client/adminPanel/bridge.lua. */
export default function AdminHost() {
  // core language from the core store (outside the admin store's Provider)
  const coreLang = useSelector((s: RootState) => s.lang) as unknown as Record<string, string>;
  return (
    <Provider store={adminStore}>
      <Host coreLang={coreLang} />
    </Provider>
  );
}

import { fetchNui } from "fivem-nui-react";
import type { CallResult, Patch, PreviewView, Rec } from "./types";
import { adminStore } from "./store";

/** Every call goes to tgiann-lib, which relays it to the script on screen when the call was made (a panel of several
 *  resources: a save that lands after the admin opened another resource still reaches its own script). */
/** Browser preview: the mock "ask" action answers with a question until an option is picked. */
function mockAction(data: { action: string; values?: unknown }): CallResult {
  const choice = typeof data.values === "object" && data.values !== null ? (data.values as { choice?: unknown }).choice : undefined;
  if (data.action !== "ask" || choice !== undefined) return { ok: true };
  return {
    ok: true,
    choose: {
      text: "2 players are inside the hide radius, the closest 35 m away. Built now, the scene appears in front of them.",
      options: [
        { value: "now", label: "Build now", icon: "bolt", tone: "secondary" },
        { value: "wait", label: "Build when they leave", icon: "hourglass" },
      ],
    },
  };
}

function call<T = CallResult>(action: string, data?: unknown, mock?: T, to?: string) {
  const resource = to ?? adminStore.getState().admin.resource;
  return fetchNui<T>("adminPanel:call", { action, data, resource }, { mockData: mock ?? ({ ok: true } as T), mockDelay: 100 });
}

export const adminApi = {
  close: () => fetchNui<CallResult>("adminPanel:close", undefined, { mockData: { ok: true } }),
  /** the panel's frame goes back above the other resources' pages */
  raise: () => fetchNui<CallResult>("adminPanel:raise", undefined, { mockData: { ok: true } }),
  patch: (patch: Patch) => call("patch", patch),
  /** many patches of one file as one write (one save, one broadcast on the server) */
  patches: (file: string, patches: Patch[]) => call("patches", { file, patches }),
  /** to = the resource to reload (the one that refused a write), else the one on screen */
  refresh: (to?: string) => call("refresh", undefined, undefined, to),
  /** a panel of several resources (schema.host): calls go to this resource from now on */
  switchTo: (resource: string) => fetchNui<CallResult>("adminPanel:switch", { resource }, { mockData: { ok: true } }),
  /** store = "remote": one page of rows (cursor = what the previous page returned) */
  query: (file: string, query: { search: string; filter: string; cursor?: unknown }) =>
    call<CallResult & { rows?: { key: string; record: Rec }[]; cursor?: unknown }>("query", { file, query }, { ok: true, rows: [{ key: "mock_row", record: { name: "Mock Row" } }] }),
  /** store = "remote": the record as it is now (false = gone) */
  fetch: (file: string, key: string) => call<CallResult & { record?: Rec | false }>("fetch", { file, key }, { ok: true, record: { name: "Mock Row", note: "fresh" } }),
  /** the tab on screen (null = none: closed or hidden); previewX = screen x (0-1) where a sidePreview tab leaves room for a ped */
  tab: (tab: string | null, previewX?: number) => call("tab", { tab, previewX }),
  /** the whole view of the side preview (tab previewControls); the script places its ped from the last one */
  previewView: (view: PreviewView) => call("previewView", view),
  focus: (file: string | null, key: string | null) => call("focus", file && key ? { file, key } : {}),
  teleport: (file: string, key: string, path?: string) => call("teleport", { file, key, path }),
  playerPos: () => fetchNui<{ x: number; y: number; z: number; w: number }>("adminPanel:playerPos", undefined, { mockData: { x: 330.12, y: -218.4, z: 54.09, w: 219.6 } }),
  /** Interactive editor of the script in the world (move a screen, a point). null = cancelled. */
  /** last: what this tool returned the last time (a new point starts from the last model) */
  worldEdit: async (data: { file: string; key: string; path: string; tool: string; value?: unknown; last?: unknown }) => {
    const res = await fetchNui<CallResult & { value?: unknown }>("adminPanel:worldEdit", data, { mockData: { ok: false } });
    return res?.ok && res.value !== undefined ? res.value : null;
  },
  /** Script action (AdminPanel.OnAction). hide = the panel hides while it runs (world work). */
  action: (data: { action: string; file: string; key?: string; keys?: string[]; values?: unknown; hide?: boolean }) =>
    fetchNui<CallResult & { value?: unknown }>("adminPanel:action", data, { mockData: mockAction(data), mockDelay: 300 }),
  /** A search the script's server answers (source "players": characters by name, citizen id or server id). */
  search: <T,>(source: string, query: string) => call<CallResult & { value?: T }>("search", { source, query }, { ok: true, value: [{ value: "ABC123", name: "Mock Player", online: true, id: 3 }, { value: "XYZ789", name: "Offline Person", online: false }] } as CallResult & { value?: T }),
  /** Asks the game whether a name exists (a model, an anim dict). */
  check: (kind: string, value: string) => fetchNui<CallResult>("adminPanel:check", { kind, value }, { mockData: { ok: !value.includes("yok") }, mockDelay: 50 }),
  /** Freecam placement. null = cancelled or unavailable. */
  /** marker: the point's ground marker, drawn live; the answer then carries its size */
  pick: async (data: { file: string; key?: string; path: string; mode: string; value?: unknown; record?: unknown; marker?: unknown; ped?: unknown; player?: boolean; prop?: string }) => {
    const res = await fetchNui<CallResult & { value?: { x: number; y: number; z: number; w?: number; size?: number } }>("adminPanel:pick", data, { mockData: { ok: false } });
    return res?.ok && res.value ? res.value : null;
  },
};

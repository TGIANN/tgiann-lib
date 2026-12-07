import { MotionGlobalConfig } from "framer-motion";
import { select, setLookup, setMember, setSnapshot, type AdminDispatch } from "./store";
import type { Snapshot } from "./types";
import data from "./mockData.json";

/**
 * Browser preview only (never loaded in game): the blueprint-craft panel with its real schema.
 * ?admin opens it, &tab=recipes&sel=maymuncuk opens an editor,
 * &card=3 scrolls that editor card into view, &shot skips animations for headless screenshots,
 * &member adds a second resource to the panel (schema.host: a database list, a tab badge, an action with a form,
 * a list whose Add starts from a player search).
 */
const memberMock = {
  resource: "mock-member",
  schema: {
    title: "Member script",
    icon: "users",
    host: "tgiann-blueprint-craft",
    files: {
      writers: { kind: "settings", sync: "admin", path: "data/writers.json", sections: { writers: { type: "list", of: { type: "object", fields: { citizenid: { type: "name" }, name: { type: "text", optional: true } } } } } },
      people: { kind: "records", sync: "admin", store: "remote", keyMax: 64, sections: { name: { type: "string" }, note: { type: "string", optional: true } } },
    },
    tabs: [
      {
        id: "writers",
        file: "writers",
        icon: "user-pen",
        label: "Writers",
        desc: "A list whose Add starts from a player search.",
        cards: [{ icon: "user-pen", title: "Writers", fields: [{ widget: "list", path: "writers", addLabel: "Add writer", newRow: {}, firstPlayer: { path: "citizenid", namePath: "name" }, rows: [{ widget: "text", path: "name", label: "Name" }] }] }],
      },
      {
        id: "people",
        file: "people",
        icon: "users",
        label: "People",
        desc: "Rows read from the database one page at a time.",
        badge: { lookup: "counts" },
        list: { minSearch: 0, sub: ["{name}"] },
        cards: [
          { icon: "id-card", title: "Facts", fields: [{ path: "", widget: "facts", rows: [{ label: "Name", path: "name" }, { label: "Created", path: "created", format: "date" }] }, { path: "note", widget: "actions", label: "Start or stop", hint: "A row of actions; Stop shows only while the counts lookup has this record.", buttons: [{ action: "ask", button: "Start", icon: "play" }, { action: "stop", button: "Stop", icon: "ban", tone: "secondary", whenLookup: "counts" }, { action: "auto", button: "Back to schedule", icon: "arrows-rotate", tone: "secondary", whenNoLookup: "counts" }] }, { path: "", widget: "action", action: "ban", button: "Ban", tone: "danger", form: { title: "Ban", desc: "How long and why.", fields: [{ path: "days", widget: "number", label: "Days", min: 0, max: 365, integer: true }, { path: "reason", widget: "text", label: "Reason" }], value: { days: 7 } } }] },
          { icon: "note-sticky", title: "Note", fields: [{ path: "note", widget: "text", label: "Note" }] },
        ],
      },
    ],
  },
  records: { writers: { main: { writers: [{ citizenid: "ABC123", name: "Mock Player" }] } } },
  lookups: { custom: { counts: { people: 3 } } },
  lang: {},
};

export function openMock(dispatch: AdminDispatch, params: URLSearchParams) {
  if (params.has("shot")) MotionGlobalConfig.skipAnimations = true;
  document.body.style.background = "radial-gradient(70vh 60vh at 72% 45%, #2a2a2a 0%, #121212 55%, #050505 100%)";
  dispatch(setSnapshot(data as unknown as Snapshot));
  if (params.has("member")) {
    dispatch(setMember(memberMock as unknown as Snapshot));
    dispatch(setLookup({ resource: "mock-member", name: "counts", key: "people", value: 4 }));
  }
  const tab = params.get("tab");
  if (tab) dispatch(select({ tab, key: params.get("sel") }));
  const card = params.get("card");
  // the panel chunk loads lazily: wait for the card
  const scroll = (tries: number) => {
    const el = document.getElementById(`tgi-admin-card-${tab}-${card}`);
    if (el) el.scrollIntoView();
    else if (tries > 0) setTimeout(() => scroll(tries - 1), 100);
  };
  if (tab && card) scroll(50);
}

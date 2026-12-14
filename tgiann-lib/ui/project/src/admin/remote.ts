import { useCallback, useEffect, useRef, useState } from "react";
import { adminApi } from "./api";
import { adminStore, dropRecord, putRecords, useAdminDispatch, useAdminSelector } from "./store";
import type { TabSpec } from "./types";

/** how long the search box waits after the last key before it asks the server */
const SEARCH_DELAY_MS = 350;

export interface RemoteRows {
  /** true when the tab's file is store = "remote" */
  on: boolean;
  /** keys of the rows the server sent, in its order */
  keys: string[];
  loading: boolean;
  /** the server has more rows after these */
  more: boolean;
  loadMore: () => void;
  reload: () => void;
  /** the search is shorter than list.minSearch: nothing was asked */
  tooShort: boolean;
}

/** The list of a store = "remote" tab: pages of rows from the script's AdminPanel.OnQuery for the search box and the
 *  sidebar sub list; every new search starts from the first page. */
export function useRemoteRows(tab: TabSpec, query: string, filter: string): RemoteRows {
  const dispatch = useAdminDispatch();
  const on = useAdminSelector((s) => s.admin.schema?.files[tab.file]?.store === "remote");
  const [keys, setKeys] = useState<string[]>([]);
  const [cursor, setCursor] = useState<unknown>(undefined);
  const [more, setMore] = useState(false);
  const [loading, setLoading] = useState(false);
  const [tick, setTick] = useState(0);
  // answers of an older search are dropped
  const run = useRef(0);
  const search = query.trim();
  const tooShort = on && search.length < (tab.list?.minSearch ?? 0);

  const page = useCallback(
    async (from: unknown, append: boolean) => {
      const id = ++run.current;
      setLoading(true);
      const resource = adminStore.getState().admin.resource;
      const res = await adminApi.query(tab.file, { search, filter, cursor: from });
      if (id !== run.current) return;
      setLoading(false);
      if (!res?.ok) return;
      const rows = Array.isArray(res.rows) ? res.rows : [];
      dispatch(putRecords({ resource, file: tab.file, rows }));
      setKeys((old) => {
        const next = append ? [...old] : [];
        for (const row of rows) if (!next.includes(row.key)) next.push(row.key);
        return next;
      });
      setCursor(res.cursor);
      setMore(res.cursor !== undefined && res.cursor !== null && rows.length > 0);
    },
    [dispatch, tab.file, search, filter],
  );

  useEffect(() => {
    if (!on) return;
    if (tooShort) {
      run.current++;
      setKeys([]);
      setMore(false);
      setLoading(false);
      return;
    }
    const timer = window.setTimeout(() => void page(undefined, false), search ? SEARCH_DELAY_MS : 0);
    return () => window.clearTimeout(timer);
  }, [on, tooShort, page, search, tick]);

  return {
    on,
    keys,
    loading,
    more,
    tooShort,
    loadMore: () => void page(cursor, true),
    reload: () => setTick((x) => x + 1),
  };
}

/** A remote record opened in the editor is read again from the server (the list row may be old). */
export function useRemoteFetch(file: string, key: string | null) {
  const dispatch = useAdminDispatch();
  const on = useAdminSelector((s) => s.admin.schema?.files[file]?.store === "remote");
  useEffect(() => {
    if (!on || !key) return;
    let alive = true;
    const resource = adminStore.getState().admin.resource;
    void adminApi.fetch(file, key).then((res) => {
      if (!alive || !res?.ok) return;
      if (res.record) dispatch(putRecords({ resource, file, rows: [{ key, record: res.record }] }));
      else dispatch(dropRecord({ resource, file, key }));
    });
    return () => {
      alive = false;
    };
  }, [on, file, key, dispatch]);
}

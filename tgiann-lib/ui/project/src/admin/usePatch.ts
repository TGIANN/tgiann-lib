import { useCallback } from "react";
import { adminApi } from "./api";
import { adminStore, applyPatchFrom, pushToast, setStatus, statusKey, useAdminDispatch, useT } from "./store";
import type { Patch } from "./types";
import { stripEmpty } from "./utils";

/**
 * Live save: optimistic local apply, the script's server decides. Every write marks its section
 * saving -> saved / error, so the field and the editor header show what happened; a refusal also
 * reloads the server's data.
 */
export function usePatch() {
  const dispatch = useAdminDispatch();
  const t = useT();

  const send = useCallback(
    async (raw: Patch) => {
      const patch = "value" in raw ? ({ ...raw, value: stripEmpty(raw.value) } as Patch) : raw;
      const id = statusKey(patch.file, patch.key, "section" in patch ? patch.section : "*");
      const resource = adminStore.getState().admin.resource;
      dispatch(applyPatchFrom({ resource, patch }));
      dispatch(setStatus({ id, state: "saving" }));
      const res = await adminApi.patch(patch);
      if (res?.ok) {
        dispatch(setStatus({ id, state: "saved" }));
        return true;
      }
      const errKey = res?.errKey || "ADMIN_ERR_INVALID";
      dispatch(setStatus({ id, state: "error", errKey }));
      // create / delete have no field to show the message next to
      if (!("section" in patch)) dispatch(pushToast(t(errKey)));
      void adminApi.refresh(resource);
      return false;
    },
    [dispatch, t],
  );

  /** Many patches of one file in one write (a bulk on a grid header): applied here at once, one answer. */
  const sendMany = useCallback(
    async (file: string, raws: Patch[]) => {
      if (raws.length === 0) return true;
      const patches = raws.map((raw) => ("value" in raw ? ({ ...raw, value: stripEmpty(raw.value) } as Patch) : raw));
      const resource = adminStore.getState().admin.resource;
      for (const patch of patches) dispatch(applyPatchFrom({ resource, patch }));
      const res = await adminApi.patches(file, patches);
      if (res?.ok) return true;
      dispatch(pushToast(t(res?.errKey || "ADMIN_ERR_INVALID")));
      void adminApi.refresh(resource);
      return false;
    },
    [dispatch, t],
  );

  /** Replaces one section; undefined drops an optional section. */
  const setSection = useCallback(
    (file: string, key: string, section: string, value: unknown) =>
      send(value === undefined ? { file, action: "remove", key, section } : { file, action: "set", key, section, value }),
    [send],
  );

  return { send, sendMany, setSection };
}

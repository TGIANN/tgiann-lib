import { useEffect, useState } from "react";
import { useNuiEvent, fetchNui } from "fivem-nui-react";
import useLocalStorageState from "use-local-storage-state";
import GizmoCanvas from "./GizmoCanvas";

export interface GizmoVector {
  x: number;
  y: number;
  z: number;
}

export interface GizmoEntity {
  handle: number;
  position: GizmoVector;
  rotation: GizmoVector;
  rotationOrder?: number;
  // The caller only lets the object be moved, the swap key is dead then
  disableRotation?: boolean;
}

function Gizmo() {
  const [entity, setEntity] = useState<GizmoEntity | null>(null);
  // Keep the canvas (and its WebGL context) alive once it has been created the
  // first time, so toggling the gizmo on/off doesn't churn GL contexts.
  const [everActivated, setEverActivated] = useState(false);
  // Persisted gizmo mode preference (survives a full game restart).
  const [uiModePref, setUiModePref] = useLocalStorageState<boolean>(
    "gizmoUiMode",
    { defaultValue: false },
  );

  // Push the stored preference to the client once the UI loads.
  useEffect(() => {
    fetchNui("gizmoSetPreferredMode", { uiMode: uiModePref });
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  // Mirror the in-game toggle (F11) back into localStorage.
  useNuiEvent<{ uiMode: boolean }>("gizmoMode", (data) => {
    setUiModePref(!!data.uiMode);
  });

  useNuiEvent<GizmoEntity | { handle: null }>("setGizmoEntity", (data) => {
    if (!data || data.handle == null) {
      setEntity(null);
      return;
    }
    setEntity(data as GizmoEntity);
    setEverActivated(true);
  });

  if (!everActivated) return null;

  return <GizmoCanvas entity={entity} />;
}

export default Gizmo;

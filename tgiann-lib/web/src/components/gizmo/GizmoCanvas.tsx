import { Canvas } from "@react-three/fiber";
import GizmoCamera from "./GizmoCamera";
import GizmoTransform from "./GizmoTransform";
import { GizmoEntity } from "./Gizmo";

function GizmoCanvas({ entity }: { entity: GizmoEntity | null }) {
  return (
    <div
      style={{
        position: "fixed",
        inset: 0,
        width: "100vw",
        height: "100vh",
        zIndex: 50,
        display: entity ? "block" : "none",
      }}
    >
      <Canvas frameloop={entity ? "always" : "never"}>
        <GizmoCamera />
        {entity && <GizmoTransform entity={entity} />}
      </Canvas>
    </div>
  );
}

export default GizmoCanvas;

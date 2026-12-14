import { Suspense, useEffect, useState } from "react";
import { TransformControls } from "@react-three/drei";
import { fetchNui } from "fivem-nui-react";
import { Mesh, MathUtils, EulerOrder } from "three";
import { GizmoEntity } from "./Gizmo";

// Game rotation order -> three.js rotation order.
// Derived from the axis remap: three.x = game.x, three.y = game.z, three.z = -game.y
const GAME_TO_THREE_ORDER: Record<number, EulerOrder> = {
  0: "YZX",
  1: "ZYX",
  2: "YXZ",
  3: "XYZ",
  4: "ZXY",
  5: "XZY",
};

function GizmoTransform({ entity }: { entity: GizmoEntity }) {
  const [target, setTarget] = useState<Mesh | null>(null);
  const [editorMode, setEditorMode] = useState<"translate" | "rotate">(
    "translate",
  );

  const handleObjectChange = () => {
    if (!target) return;
    fetchNui("gizmoMoveEntity", {
      handle: entity.handle,
      position: {
        x: target.position.x,
        y: -target.position.z,
        z: target.position.y,
      },
      rotation: {
        x: MathUtils.radToDeg(target.rotation.x),
        y: MathUtils.radToDeg(-target.rotation.z),
        z: MathUtils.radToDeg(target.rotation.y),
      },
    });
  };

  useEffect(() => {
    if (!target) return;
    const order = GAME_TO_THREE_ORDER[entity.rotationOrder ?? 2] ?? "YXZ";

    target.position.set(
      entity.position.x,
      entity.position.z,
      -entity.position.y,
    );
    target.rotation.order = order;
    target.rotation.set(
      MathUtils.degToRad(entity.rotation.x),
      MathUtils.degToRad(entity.rotation.z),
      MathUtils.degToRad(entity.rotation.y),
    );
  }, [target, entity]);

  const rotationDisabled = !!entity.disableRotation;

  useEffect(() => {
    if (rotationDisabled) return;
    const keyHandler = (e: KeyboardEvent) => {
      if (e.code === "KeyR") {
        setEditorMode((m) => (m === "rotate" ? "translate" : "rotate"));
      }
    };
    window.addEventListener("keyup", keyHandler);
    return () => window.removeEventListener("keyup", keyHandler);
  }, [rotationDisabled]);

  return (
    <Suspense fallback={null}>
      {target && (
        <TransformControls
          size={0.7}
          object={target}
          mode={rotationDisabled ? "translate" : editorMode}
          space={"local"}
          onObjectChange={handleObjectChange}
        />
      )}
      <mesh ref={setTarget} />
    </Suspense>
  );
}

export default GizmoTransform;

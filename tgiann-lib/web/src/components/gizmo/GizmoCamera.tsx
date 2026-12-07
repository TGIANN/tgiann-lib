import { PerspectiveCamera } from "@react-three/drei";
import { useNuiEvent } from "fivem-nui-react";
import { useThree } from "@react-three/fiber";
import { MathUtils } from "three";
import { GizmoVector } from "./Gizmo";

function GizmoCamera() {
  const { camera } = useThree();

  const zRotationHandler = (t: number, e: number) => {
    return t > 0 && t < 90 ? e : (t > -180 && t < -90) || t > 0 ? -e : e;
  };

  useNuiEvent<{ position: GizmoVector; rotation: GizmoVector }>(
    "setGizmoCamera",
    ({ position, rotation }) => {
      camera.position.set(position.x, position.z, -position.y);
      camera.rotation.order = "YZX";

      if (rotation) {
        camera.rotation.set(
          MathUtils.degToRad(rotation.x),
          MathUtils.degToRad(zRotationHandler(rotation.x, rotation.z)),
          MathUtils.degToRad(rotation.y),
        );
      }

      camera.updateProjectionMatrix();
    },
  );

  return (
    <PerspectiveCamera
      position={[0, 0, 10]}
      makeDefault
      onUpdate={(self) => self.updateProjectionMatrix()}
    />
  );
}

export default GizmoCamera;

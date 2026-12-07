import "../../css/drawText3d.css";
import { AnimatePresence } from "framer-motion";
import { useNuiEvent } from "fivem-nui-react";
import { useState } from "react";
import DrawText3DElement from "./DrawText3DElement";
import { DrawText3DData } from "../../types";

function DrawText3D() {
  const [drawTextData, setDrawTextData] = useState<DrawText3DData[]>([]);

  useNuiEvent<string>("remove-drawtext3d", (key) => {
    setDrawTextData((current) => current.filter((item) => item.key !== key));
  });

  useNuiEvent<DrawText3DData>("set-drawtext3d", (drawData) => {
    setDrawTextData((current) => {
      drawData.length = 0;
      drawData.data.map((data) => {
        drawData.length = drawData.length + (data[1].length + 1);
      });
      const index = current.findIndex((item) => item.key === drawData.key);
      if (index !== -1) {
        const updatedData = [...current];
        updatedData[index] = drawData;
        return updatedData;
      } else {
        return [...current, drawData];
      }
    });
  });

  return (
    <AnimatePresence>
      {drawTextData.length > 0 &&
        drawTextData.map((data) => (
          <DrawText3DElement key={data.key} drawText3d={data} />
        ))}
    </AnimatePresence>
  );
}

export default DrawText3D;

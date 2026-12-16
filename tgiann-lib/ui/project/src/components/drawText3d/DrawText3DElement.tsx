import { useEffect } from "react";
import { motion, AnimatePresence, usePresence } from "framer-motion";
import { DrawText3DData } from "../../types";

interface DrawText3DElementProps {
  drawText3d: DrawText3DData;
}

function DrawText3DElement({ drawText3d }: DrawText3DElementProps) {
  const [isPresent, safeToRemove] = usePresence();

  useEffect(() => {
    if (!isPresent) setTimeout(safeToRemove, 1000);
  }, [isPresent, safeToRemove]);

  return (
    <motion.div
      initial={{ opacity: 0 }}
      animate={{ opacity: 1 }}
      exit={{ opacity: 0 }}
      style={{
        position: "absolute",
        left: `${(drawText3d.x * (100 - drawText3d.length / 2)).toFixed(2)}%`,
        top: `${(drawText3d.y * 100).toFixed(2)}%`,
      }}
    >
      <div className="draw_text_3d">
        {drawText3d.data.map((data, index) => {
          const keyLabel = data[0] || "";
          return (
            <div className="draw_text_3d_buttons" key={index}>
              <AnimatePresence>
                {keyLabel !== "" ? (
                  <motion.div
                    key={drawText3d.key + index}
                    initial={{ opacity: 0, width: 0, fontSize: 0 }}
                    animate={{
                      opacity: 1,
                      width: "3vh",
                      fontSize: "1.6vh",
                    }}
                    exit={{ opacity: 0, width: 0, fontSize: 0 }}
                    className="draw_text_3d_button"
                  >
                    {keyLabel}
                    <motion.div
                      initial={{ opacity: 0, width: 0 }}
                      animate={{ opacity: 1, width: "1.5vh" }}
                      exit={{ opacity: 0, width: 0 }}
                      className="draw_text_3d_button_bottom"
                    ></motion.div>
                  </motion.div>
                ) : undefined}
              </AnimatePresence>
              <div className="draw_text_3d_text">{data[1]}</div>
            </div>
          );
        })}
      </div>
    </motion.div>
  );
}

export default DrawText3DElement;

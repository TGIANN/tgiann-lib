import { useState } from "react";
import "../../css/drawText.css";
import { GameRender } from "../../GameRender";
import { useNuiEvent } from "fivem-nui-react";
import { motion, AnimatePresence } from "framer-motion";
import { useSelector } from "react-redux";
import DrawTextElement from "./DrawTextElement";
import { DrawTextData, RootState } from "../../types";

function DrawText() {
  const [activeText, setActiveText] = useState<DrawTextData[]>([]);

  useNuiEvent<DrawTextData>("showDrawText", (newData) => {
    // always derive from `prev`: the render-time `activeText` is stale inside the updater and
    // would resurrect entries that closeDrawText already removed
    setActiveText((prev) => {
      const index = prev.findIndex((data) => data.name === newData.name);
      if (index === -1) return [...prev, newData];
      const next = prev.slice();
      next[index] = newData;
      return next;
    });
  });

  useNuiEvent<string>("closeDrawText", (name) => {
    setActiveText((prev) => {
      const newData = prev.filter((data) => {
        return data.name !== name;
      });
      return newData;
    });
  });

  const textUiLocation = useSelector((state: RootState) => state.config.textUiLocation) ?? "left";

  return (
    <AnimatePresence>
      {activeText.length > 0 && (
        <motion.div
          className="draw_text_main_container"
          initial={{ opacity: 0, [textUiLocation]: "-100%" }}
          animate={{ opacity: 1, [textUiLocation]: "0" }}
          exit={{ opacity: 0, [textUiLocation]: "-100%" }}
        >
          <GameRender />
          <AnimatePresence initial={false}>
            {activeText.map((data) => {
              return (
                <DrawTextElement
                  data={data}
                  textUiLocation={textUiLocation}
                  key={data.name}
                />
              );
            })}
          </AnimatePresence>
        </motion.div>
      )}
    </AnimatePresence>
  );
}

export default DrawText;

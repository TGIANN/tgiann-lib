import { motion, usePresence } from "framer-motion";
import { useEffect } from "react";
import { DrawTextData } from "../../types";

const capitalize = (s: string): string => {
  if (!s) return "";
  return s[0].toUpperCase() + s.slice(1);
};

interface DrawTextElementProps {
  data: DrawTextData;
  textUiLocation: string;
}

export default function DrawTextElement({
  data,
  textUiLocation,
}: DrawTextElementProps) {
  const [isPresent, safeToRemove] = usePresence();

  useEffect(() => {
    if (!isPresent) setTimeout(safeToRemove, 1000);
  }, [isPresent, safeToRemove]);

  const hasButton = data.button && data.button.length > 0;

  return (
    <motion.div
      className="draw_text_container"
      style={{
        [("margin" + capitalize(textUiLocation)) as string]: "2vh",
      }}
      initial={{ opacity: 0, [textUiLocation]: "-100%" }}
      animate={{ opacity: 1, [textUiLocation]: "0" }}
      exit={{ opacity: 0, [textUiLocation]: "-100%" }}
    >
      {hasButton && (
        <>
          <div className="draw_text_key">{data.button}</div>
          <div className="draw_text_divider"></div>
        </>
      )}
      <div className="draw_text_label">{data.text}</div>
    </motion.div>
  );
}

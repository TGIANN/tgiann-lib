import { Fragment, useState } from "react";
import { useNuiEvent } from "fivem-nui-react";
import { HeadTextData } from "../../types";

export default function HeadTextUi() {
  const [headTextList, setHeadTextList] = useState<HeadTextData[]>([]);
  useNuiEvent<HeadTextData[]>("headTextUi", (data) => {
    // Lua sends an empty table as {} when nothing is on screen
    setHeadTextList(Array.isArray(data) ? data : []);
  });

  return (
    <div>
      {headTextList.map((data) => {
        return (
          <div
            className="headText"
            key={data.playerSrc}
            style={{
              position: "absolute",
              left: `${(data.x * 100).toFixed(2)}%`,
              top: `${(data.y * 100).toFixed(2)}%`,
              transform: `translate(-50%, -100%) scale(${data.scale.toFixed(3)})`,
              transformOrigin: "bottom center",
            }}
          >
            {data.parts.map((part, i) => (
              <Fragment key={i}>
                {i > 0 && <span className="headTextSeparator">|</span>}
                <span style={part.color ? { color: part.color } : undefined}>{part.text}</span>
              </Fragment>
            ))}
          </div>
        );
      })}
    </div>
  );
}

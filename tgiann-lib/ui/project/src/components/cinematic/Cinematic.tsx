import { useNuiEvent } from "fivem-nui-react";
import { useState } from "react";
import "../../css/cinematic.css";

interface Caption {
  title: string;
  text?: string;
}

/** Overlay of the camera flight (client/camera/cinematic.lua): black bars, the countdown and the name of the place, which leaves by itself (cinematic.css) */
const Cinematic = () => {
  const [open, setOpen] = useState(false);
  const [bars, setBars] = useState(false);
  const [count, setCount] = useState(0);
  const [caption, setCaption] = useState<Caption | null>(null);

  useNuiEvent<{ bars: boolean }>("cinematic:open", (data) => {
    setBars(data.bars);
    setCount(0);
    setCaption(null);
    setOpen(true);
  });
  useNuiEvent<number>("cinematic:count", setCount);
  useNuiEvent<Caption | undefined>("cinematic:caption", (data) => setCaption(data ?? null));
  useNuiEvent("cinematic:close", () => setOpen(false));

  if (!open) return null;

  return (
    <div className="cinematic">
      {bars && <div className="cinematic_bar cinematic_bar_top" />}
      {bars && <div className="cinematic_bar cinematic_bar_bottom" />}
      {count > 0 && (
        <div key={count} className="cinematic_count">
          {count}
        </div>
      )}
      {caption && (
        <div key={caption.title + (caption.text ?? "")} className="cinematic_caption">
          <div className="cinematic_title">{caption.title}</div>
          {caption.text && <div className="cinematic_text">{caption.text}</div>}
        </div>
      )}
    </div>
  );
};

export default Cinematic;

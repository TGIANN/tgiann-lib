import "../../css/worldProgress.css";
import { useState } from "react";
import { useNuiEvent } from "fivem-nui-react";

type Mode = "wait" | "fill" | "done";
type Ring = { key: string; x: number; y: number; progress: number; mode: Mode; size: number };

// circumference of the r = 15.5 circle in the 36 x 36 view box
const LENGTH = 2 * Math.PI * 15.5;

// Progress rings at world positions (UiDrawProgress3D): the client sends the screen position each frame it changes.
function WorldProgress() {
  const [rings, setRings] = useState<Record<string, Ring>>({});

  useNuiEvent<Ring>("progress3d-set", (ring) => {
    setRings((old) => ({ ...old, [ring.key]: ring }));
  });
  useNuiEvent<string>("progress3d-remove", (key) => {
    setRings((old) => {
      if (!old[key]) return old;
      const next = { ...old };
      delete next[key];
      return next;
    });
  });

  return (
    <>
      {Object.values(rings).map((ring) => (
        <div
          key={ring.key}
          className={`world_progress world_progress_${ring.mode}`}
          style={{
            width: `${ring.size}vh`,
            height: `${ring.size}vh`,
            transform: `translate3d(calc(${ring.x * 100}vw - 50%), calc(${ring.y * 100}vh - 50%), 0)`,
          }}
        >
          <svg viewBox="0 0 36 36" aria-hidden>
            <circle className="world_progress_track" cx="18" cy="18" r="15.5" />
            <circle
              className="world_progress_arc"
              cx="18"
              cy="18"
              r="15.5"
              strokeDasharray={LENGTH}
              strokeDashoffset={LENGTH * (1 - ring.progress)}
            />
          </svg>
          <span className="world_progress_dot" />
        </div>
      ))}
    </>
  );
}

export default WorldProgress;

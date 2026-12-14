import { memo, useState, type ReactNode } from "react";
import { type FieldCtx } from "../fieldCtx";
import Button from "../fields/Button";
import { Modal } from "../fields/Dialogs";
import NumberField from "../fields/NumberField";
import Switch from "../fields/Switch";
import { FaImage, FaPalette } from "../icons";
import markers from "../markers.json";
import { useT } from "../store";
import { type FieldSpec } from "../types";
import { cn } from "../utils";
import { ColorW, toHex } from "./ColorW";

// Marker pictures of the FiveM reference (docs.fivem.net/docs/game-references/markers): a white marker on a night sky
const MARKERS: { id: number; name: string }[] = markers.markers;

export interface MarkerValue {
  type: number;
  color: { r: number; g: number; b: number; a: number };
  size: number;
  bob?: boolean;
  faceCamera?: boolean;
}

const DEFAULT: MarkerValue = { type: 2, color: { r: 54, g: 255, b: 159, a: 100 }, size: 0.5 };

/** A stored marker with the defaults filled in (a record saved before it had one). */
export function readMarker(v: unknown): MarkerValue {
  const o = v !== null && typeof v === "object" ? (v as Partial<MarkerValue>) : {};
  return { ...DEFAULT, ...o, color: { ...DEFAULT.color, ...(o.color ?? {}) } };
}

/** The reference picture tinted with the colour: multiply keeps the dark sky and paints the white marker. */
const MarkerImage = memo(function MarkerImage({ type, hex, width }: { type: number; hex: string; width: string }) {
  return (
    <span className="relative block shrink-0 overflow-hidden rounded-[0.6vh] bg-[#0b1220]" style={{ width, aspectRatio: "296 / 254" }}>
      <img
        src={`${markers.base}${type}.png`}
        alt=""
        draggable={false}
        loading="lazy"
        onError={(e) => (e.currentTarget.style.visibility = "hidden")}
        className="absolute inset-0 size-full object-cover"
      />
      <span className="absolute inset-0" style={{ backgroundColor: hex, mixBlendMode: "multiply" }} />
    </span>
  );
});

/** A line with a label + hint on the left and its control on the right. */
function Row({ label, hint, children }: { label: string; hint: string; children: ReactNode }) {
  return (
    <div className="flex items-center justify-between gap-[1.6vh]">
      <span className="flex flex-col gap-[0.4vh]">
        <span className="text-[1.4vh] font-medium text-white">{label}</span>
        <span className="text-[1.25vh] text-[#FFFFFF80]">{hint}</span>
      </span>
      {children}
    </div>
  );
}

/** Ground marker { type, color { r g b a }, size, bob?, faceCamera? }: preview with "Pick marker" (picture grid) and
 *  "Pick colour" (colour + opacity) buttons, size, bob and face camera. */
export function MarkerW({ spec, ctx }: { spec: Extract<FieldSpec, { widget: "marker" }>; ctx: FieldCtx }) {
  const t = useT();
  const value = readMarker(ctx.get(spec.path));
  const [open, setOpen] = useState<"type" | "color" | null>(null);
  const close = () => setOpen(null);
  const save = (next: Partial<MarkerValue>) => ctx.set(spec.path, { ...value, ...next });
  const hex = toHex(value.color);
  const name = MARKERS.find((m) => m.id === value.type)?.name ?? "";

  // the colour picker writes { r g b a } at "color" of this marker
  const colorCtx: FieldCtx = {
    ...ctx,
    get: (p) => (p === "color" ? value.color : undefined),
    set: (_, color) => save({ color: color as MarkerValue["color"] }),
  };

  return (
    <div className="flex flex-col gap-[1vh] pb-[1vh]">
      <div className="flex items-center gap-[1.6vh] rounded-[1vh] bg-[#0f1a24] px-[1.6vh] py-[1.2vh] shadow-[inset_0_0_0_0.1vh_rgba(255,255,255,0.06)]">
        <MarkerImage type={value.type} hex={hex} width="9vh" />
        <span className="flex min-w-0 flex-1 flex-col gap-[0.4vh]">
          <span className="truncate font-mono text-[1.3vh] text-white">
            #{value.type} {name}
          </span>
          <span className="flex items-center gap-[0.6vh] text-[1.25vh] text-[#FFFFFFB2]">
            <span className="size-[1.2vh] shrink-0 rounded-full" style={{ backgroundColor: hex }} />
            <span className="truncate font-mono">
              {hex} · {Math.round(value.color.a / 2.55)}%
            </span>
          </span>
        </span>
        <Button variant="ghost" icon={FaImage} onClick={() => setOpen("type")}>
          {t("ADMIN_MARKER_PICK_TYPE")}
        </Button>
        <Button variant="ghost" icon={FaPalette} onClick={() => setOpen("color")}>
          {t("ADMIN_BLIP_PICK_COLOR")}
        </Button>
      </div>

      <Row label={t("ADMIN_MARKER_SIZE")} hint={t("ADMIN_MARKER_SIZE_HINT")}>
        <NumberField value={value.size} min={0.1} max={5} step={0.1} decimals={1} unit="m" onCommit={(size) => save({ size })} />
      </Row>
      <Row label={t("ADMIN_MARKER_BOB")} hint={t("ADMIN_MARKER_BOB_HINT")}>
        <Switch checked={!!value.bob} onChange={(bob) => save({ bob })} />
      </Row>
      <Row label={t("ADMIN_MARKER_FACE")} hint={t("ADMIN_MARKER_FACE_HINT")}>
        <Switch checked={!!value.faceCamera} onChange={(faceCamera) => save({ faceCamera })} />
      </Row>

      <Modal open={open === "type"} onClose={close} width="76vh">
        <span className="text-[1.9vh] font-semibold leading-[1.2] text-white">{t("ADMIN_MARKER_TYPE")}</span>
        <div className="grid max-h-[62vh] grid-cols-4 gap-[0.8vh] overflow-y-auto pr-[0.4vh]">
          {MARKERS.map((m) => (
            <button
              key={m.id}
              type="button"
              onClick={() => {
                save({ type: m.id });
                close();
              }}
              className={cn(
                "flex cursor-pointer flex-col gap-[0.6vh] rounded-[0.8vh] p-[0.6vh] text-left transition-[background-color] duration-150 ease-out",
                m.id === value.type ? "bg-accent-soft" : "bg-[#FFFFFF08] hover:bg-[#FFFFFF1A]",
              )}
            >
              <MarkerImage type={m.id} hex={hex} width="100%" />
              <span className="truncate px-[0.2vh] text-[1.2vh] text-[#FFFFFFCC]">
                <span className="font-mono text-white">#{m.id}</span> {m.name}
              </span>
            </button>
          ))}
        </div>
      </Modal>
      <Modal open={open === "color"} onClose={close} width="54vh">
        <span className="text-[1.9vh] font-semibold leading-[1.2] text-white">{t("ADMIN_BLIP_COLOR")}</span>
        <div className="flex items-center gap-[1.6vh]">
          <MarkerImage type={value.type} hex={hex} width="12vh" />
          <span className="text-[1.25vh] text-[#FFFFFF80]">
            #{value.type} {name}
          </span>
        </div>
        <ColorW spec={{ widget: "color", path: "color", alpha: true }} ctx={colorCtx} />
      </Modal>
    </div>
  );
}

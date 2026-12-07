import { memo, useMemo, useState } from "react";
import { useT } from "../store";
import { cn } from "../utils";
import blips from "../blips.json";
import { FaImage, FaPalette } from "../icons";
import Button from "./Button";
import { Modal } from "./Dialogs";
import TextField from "./TextField";
import NumberField from "./NumberField";
import VirtualList from "./VirtualList";

// Sprite pictures and colours of the FiveM blip reference (docs.fivem.net/docs/game-references/blips)
const SPRITES: { id: number; name: string; ext: string }[] = blips.sprites;
const COLORS: { id: number; hex: string; name: string }[] = blips.colors;
const COLS = 8;

const spriteUrl = (s: { name: string; ext: string }) => `${blips.base}${s.name}.${s.ext}`;

export interface BlipValue {
  sprite: number;
  color: number;
  scale: number;
}

/** The blip picture as the FiveM reference shows it. */
const BlipIcon = memo(function BlipIcon({ sprite, size }: { sprite: number; size: string }) {
  const s = SPRITES.find((x) => x.id === sprite);
  if (!s) return <span style={{ width: size, height: size }} className="rounded-full bg-[#FFFFFF1A]" />;
  // a few sprites have no picture in the reference: the cell stays empty instead of a broken image
  return (
    <img
      src={spriteUrl(s)}
      alt=""
      draggable={false}
      loading="lazy"
      onError={(e) => (e.currentTarget.style.visibility = "hidden")}
      style={{ width: size, height: size, objectFit: "contain" }}
    />
  );
});

/** Searchable sprite grid; a click picks the sprite and closes. */
function SpriteGrid({ value, onPick }: { value: number; onPick: (sprite: number) => void }) {
  const t = useT();
  const [query, setQuery] = useState("");
  const rows = useMemo(() => {
    const q = query.trim().toLowerCase().replace(/\s+/g, "_");
    const list = q ? SPRITES.filter((s) => String(s.id) === q || s.name.includes(q)) : SPRITES;
    const out: (typeof SPRITES)[] = [];
    for (let i = 0; i < list.length; i += COLS) out.push(list.slice(i, i + COLS));
    return out;
  }, [query]);
  return (
    <>
      <TextField className="w-full" search live value={query} placeholder={t("ADMIN_BLIP_SEARCH")} onCommit={setQuery} />
      <VirtualList
        className="h-[44vh] rounded-[0.8vh] bg-[#00000033] p-[0.6vh]"
        items={rows}
        estimateSize={6.4}
        getItemKey={(row) => row[0].id}
        empty={<p className="px-[1vh] py-[1.2vh] text-[1.3vh] text-[#FFFFFF80]">{t("ADMIN_PICK_EMPTY")}</p>}
        renderItem={(row) => (
          <div className="grid gap-[0.6vh] pb-[0.6vh]" style={{ gridTemplateColumns: `repeat(${COLS}, minmax(0, 1fr))` }}>
            {row.map((s) => (
              <button
                key={s.id}
                type="button"
                data-tip={`#${s.id} ${s.name}`}
                onClick={() => onPick(s.id)}
                className={cn(
                  "flex h-[5.8vh] cursor-pointer items-center justify-center rounded-[0.6vh] transition-[background-color] duration-150 ease-out",
                  s.id === value ? "bg-accent-soft" : "bg-[#FFFFFF08] hover:bg-[#FFFFFF1A]",
                )}
              >
                <BlipIcon sprite={s.id} size="3vh" />
              </button>
            ))}
          </div>
        )}
      />
    </>
  );
}

/** Colour swatches; a click picks the colour and closes. */
function ColorGrid({ value, onPick }: { value: number; onPick: (color: number) => void }) {
  return (
    <div className="grid gap-[0.6vh]" style={{ gridTemplateColumns: "repeat(12, minmax(0, 1fr))" }}>
      {COLORS.map((c) => (
        <button
          key={c.id}
          type="button"
          data-tip={`${c.id} ${c.name}`}
          aria-label={c.name}
          onClick={() => onPick(c.id)}
          className={cn(
            "aspect-square cursor-pointer rounded-[0.6vh] transition-[transform,translate,scale,rotate] duration-150 ease-out hover:scale-110",
            c.id === value ? "shadow-[0_0_0_0.25vh_#ffffff]" : "shadow-[inset_0_0_0_0.1vh_rgba(0,0,0,0.4)]",
          )}
          style={{ backgroundColor: c.hex }}
        />
      ))}
    </div>
  );
}

/** Map blip: preview with an icon button and a colour button (each opens its own picker), and the size. */
function BlipPicker({ value, onChange }: { value: BlipValue; onChange: (v: BlipValue) => void }) {
  const t = useT();
  const [open, setOpen] = useState<"sprite" | "color" | null>(null);
  const color = COLORS.find((c) => c.id === value.color);
  const sprite = SPRITES.find((s) => s.id === value.sprite);
  const close = () => setOpen(null);

  return (
    <div className="flex flex-col gap-[1vh] pb-[1vh]">
      <div className="flex items-center gap-[1.6vh] rounded-[1vh] bg-[#0f1a24] px-[1.6vh] py-[1.2vh] shadow-[inset_0_0_0_0.1vh_rgba(255,255,255,0.06)]">
        <span className="flex size-[6vh] shrink-0 items-center justify-center">
          <BlipIcon sprite={value.sprite} size={`${Math.max(2.4, Math.min(6, value.scale * 4))}vh`} />
        </span>
        <span className="flex min-w-0 flex-1 flex-col gap-[0.4vh]">
          <span className="truncate font-mono text-[1.3vh] text-white">
            #{value.sprite} {sprite?.name ?? ""}
          </span>
          <span className="flex items-center gap-[0.6vh] text-[1.25vh] text-[#FFFFFFB2]">
            <span className="size-[1.2vh] shrink-0 rounded-full" style={{ backgroundColor: color?.hex ?? "#fefefe" }} />
            <span className="truncate">{color?.name ?? String(value.color)}</span>
          </span>
        </span>
        <Button variant="ghost" icon={FaImage} onClick={() => setOpen("sprite")}>
          {t("ADMIN_BLIP_PICK_SPRITE")}
        </Button>
        <Button variant="ghost" icon={FaPalette} onClick={() => setOpen("color")}>
          {t("ADMIN_BLIP_PICK_COLOR")}
        </Button>
      </div>

      <div className="flex items-center justify-between gap-[1.6vh]">
        <span className="flex flex-col gap-[0.4vh]">
          <span className="text-[1.4vh] font-medium text-white">{t("ADMIN_BLIP_SCALE")}</span>
          <span className="text-[1.25vh] text-[#FFFFFF80]">{t("ADMIN_BLIP_SCALE_HINT")}</span>
        </span>
        <NumberField value={value.scale} min={0.1} max={3} step={0.1} decimals={1} onCommit={(scale) => onChange({ ...value, scale })} />
      </div>

      <Modal open={open === "sprite"} onClose={close} width="64vh">
        <span className="text-[1.9vh] font-semibold leading-[1.2] text-white">{t("ADMIN_BLIP_SPRITE")}</span>
        <SpriteGrid
          value={value.sprite}
          onPick={(id) => {
            onChange({ ...value, sprite: id });
            close();
          }}
        />
      </Modal>
      <Modal open={open === "color"} onClose={close} width="52vh">
        <span className="text-[1.9vh] font-semibold leading-[1.2] text-white">{t("ADMIN_BLIP_COLOR")}</span>
        <ColorGrid
          value={value.color}
          onPick={(id) => {
            onChange({ ...value, color: id });
            close();
          }}
        />
      </Modal>
    </div>
  );
}

export default memo(BlipPicker);

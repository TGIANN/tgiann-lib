import { memo, useEffect, useState } from "react";
import type { IconType } from "react-icons";
import { useT } from "../store";

type IconSet = Record<string, IconType>;

// the whole Font Awesome 6 set is big: its own chunk, loaded the first time an icon field shows
let loaded: IconSet | null = null;
let loading: Promise<IconSet> | null = null;
function loadSet(): Promise<IconSet> {
  loading ??= import("react-icons/fa6").then((m) => (loaded = m as unknown as IconSet));
  return loading;
}

/** "car-side", "fa-car-side", "fa-solid fa-car-side" -> "FaCarSide" (the react-icons name). */
export function faComponentName(name: string): string {
  const last = name.trim().split(/\s+/).pop() ?? "";
  const bare = last.replace(/^fa-/, "").toLowerCase();
  return "Fa" + bare.split("-").map((p) => p.charAt(0).toUpperCase() + p.slice(1)).join("");
}

/** The Font Awesome icon a typed name shows, beside its text box; a name the set lacks shows a "not found" mark. */
function FaPreview({ name }: { name: string }) {
  const t = useT();
  const [set, setSet] = useState<IconSet | null>(loaded);
  useEffect(() => {
    if (!set) void loadSet().then(setSet);
  }, [set]);
  const Icon = set && name.trim() ? set[faComponentName(name)] : undefined;
  const missing = !!set && !!name.trim() && !Icon;
  return (
    <span
      data-tip={missing ? t("ADMIN_ICON_NOT_FOUND") : undefined}
      className="flex size-[4vh] shrink-0 items-center justify-center rounded-[0.6vh] border border-[#FFFFFF14] bg-[#1c1c1c]"
    >
      {Icon ? <Icon className="h-[1.8vh] w-[1.8vh] text-accent" aria-hidden="true" /> : <span className="text-[1.4vh] font-semibold text-[#FFFFFF4D]">{missing ? "?" : ""}</span>}
    </span>
  );
}

export default memo(FaPreview);

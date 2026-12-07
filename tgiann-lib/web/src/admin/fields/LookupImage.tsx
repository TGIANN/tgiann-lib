import { memo, useState } from "react";
import type { IconType } from "react-icons";
import { FaImage } from "../icons";
import { useAdminSelector } from "../store";
import { cn } from "../utils";

/** Picture of a record from a script lookup (lookups.custom[lookup][key] = url); an icon tile when there is none. */
function LookupImage({ lookup, recordKey, icon: Icon = FaImage, className }: { lookup: string; recordKey: string; icon?: IconType; className?: string }) {
  const url = useAdminSelector((s) => s.admin.lookups.custom[lookup]?.[recordKey]);
  const [failed, setFailed] = useState<string | null>(null);
  if (typeof url !== "string" || !url || failed === url) {
    return (
      <span className={cn("flex shrink-0 items-center justify-center rounded-[0.6vh] bg-[#FFFFFF0D] text-[#FFFFFF4D]", className)}>
        <Icon className="h-[35%] w-[35%]" aria-hidden="true" />
      </span>
    );
  }
  return <img src={url} alt="" draggable={false} loading="lazy" onError={() => setFailed(url)} className={cn("shrink-0 rounded-[0.6vh] bg-[#FFFFFF0D] object-contain", className)} />;
}

export default memo(LookupImage);

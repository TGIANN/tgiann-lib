import { memo } from "react";
import Button from "../../fields/Button";
import { ItemImg } from "../../fields/Pickers";
import { FaPlus } from "../../icons";
import { useT } from "../../store";
import { useText } from "../../text";
import { type ListSuggest as Spec } from "../../types";

/** Items the list does not have yet but likely needs (used elsewhere in the record or in other files): + adds one, Add all adds every one in one write. */
function ListSuggest({ spec, names, onAdd }: { spec: Spec; names: string[]; onAdd: (items: string[]) => void }) {
  const t = useT();
  const { itemLabel } = useText();
  if (!spec.title || names.length === 0) return null;
  return (
    <div className="flex flex-col gap-[0.8vh] rounded-[0.8vh] bg-[#FFFFFF08] p-[1vh] shadow-[inset_0_0_0_0.1vh_var(--green-opacity-20,#36ff9f33)]">
      <div className="flex items-center gap-[1vh]">
        <span className="flex min-w-0 flex-1 flex-col gap-[0.3vh]">
          <span className="text-[1.35vh] font-semibold text-white">{t(spec.title, names.length)}</span>
          {spec.desc && <span className="text-[1.2vh] leading-[1.4] text-[#FFFFFF80]">{t(spec.desc)}</span>}
        </span>
        {spec.addAll && (
          <Button variant="ghost" icon={FaPlus} onClick={() => onAdd(names)}>
            {t("ADMIN_ADD_ALL")}
          </Button>
        )}
      </div>
      <div className="flex flex-wrap gap-[0.6vh]">
        {names.map((n) => (
          <span key={n} className="inline-flex h-[3.2vh] items-center gap-[0.6vh] rounded-full bg-[#FFFFFF14] pl-[0.4vh] pr-[0.4vh] text-[1.3vh] text-white">
            <ItemImg item={n} className="size-[2.4vh]" />
            {itemLabel(n)}
            <button
              type="button"
              aria-label={t("ADMIN_ADD")}
              data-tip={t("ADMIN_ADD")}
              onClick={() => onAdd([n])}
              className="flex size-[2.4vh] cursor-pointer items-center justify-center rounded-full text-accent transition-[background-color] duration-150 ease-out hover:bg-[#FFFFFF26]"
            >
              <FaPlus className="h-[1.1vh] w-[1.1vh]" aria-hidden="true" />
            </button>
          </span>
        ))}
      </div>
    </div>
  );
}

export default memo(ListSuggest);

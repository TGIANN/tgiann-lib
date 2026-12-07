import { memo } from "react";
import { Modal } from "../../fields/Dialogs";
import Button from "../../fields/Button";
import { FaChevronRight, iconOf } from "../../icons";
import { useT } from "../../store";
import { type ListAddChoice } from "../../types";

interface Props {
  open: boolean;
  choices: ListAddChoice[];
  onPick: (choice: ListAddChoice) => void;
  onClose: () => void;
}

/** What a new list row is: one card per kind (a class rule or a model rule), a click adds that kind. */
function AddChoice({ open, choices, onPick, onClose }: Props) {
  const t = useT();
  return (
    <Modal open={open} onClose={onClose} width="50vh">
      <span className="text-[1.9vh] font-semibold leading-[1.2] text-white">{t("ADMIN_LIST_ADD_CHOICE")}</span>
      <div className="flex flex-col gap-[0.8vh]">
        {choices.map((choice) => {
          const Icon = iconOf(choice.icon);
          return (
            <button
              key={choice.label}
              type="button"
              onClick={() => onPick(choice)}
              className="flex cursor-pointer items-center gap-[1.4vh] rounded-[1vh] bg-[#FFFFFF0A] px-[1.4vh] py-[1.2vh] text-left transition-[background-color,transform,translate,scale,rotate] duration-150 ease-out hover:bg-[#FFFFFF14] active:scale-98"
            >
              <span className="flex size-[4vh] shrink-0 items-center justify-center rounded-[0.8vh] bg-accent-soft text-accent">
                <Icon className="h-[1.7vh] w-[1.7vh]" aria-hidden="true" />
              </span>
              <span className="flex min-w-0 flex-1 flex-col gap-[0.4vh]">
                <span className="text-[1.5vh] font-semibold leading-[1.2] text-white">{t(choice.label)}</span>
                {choice.desc && <span className="text-[1.25vh] leading-[1.35] text-[#FFFFFF80]">{t(choice.desc)}</span>}
              </span>
              <FaChevronRight className="h-[1.2vh] w-[1.2vh] shrink-0 text-[#FFFFFF4D]" aria-hidden="true" />
            </button>
          );
        })}
      </div>
      <div className="flex justify-end">
        <Button onClick={onClose}>{t("ADMIN_CANCEL")}</Button>
      </div>
    </Modal>
  );
}

export default memo(AddChoice);

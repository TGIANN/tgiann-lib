import { useEffect } from "react";
import { fetchNui } from "fivem-nui-react";
import { MenuElement } from "../../types";

interface MenuBottomNormalProps {
  keyboardSelected: number;
  index: number;
  data: MenuElement;
  setKeyboardSelected: (index: number) => void;
  id: string;
}

function MenuBottomNormal({
  keyboardSelected,
  index,
  data,
  setKeyboardSelected,
  id,
}: MenuBottomNormalProps) {
  const isActive = keyboardSelected === index;

  const submit = () => {
    fetchNui("menu_submit", { element: data, id });
  };

  useEffect(() => {
    if (!isActive) return;
    const onKeyDown = (e: KeyboardEvent) => {
      switch (e.keyCode) {
        case 13: //enter
          submit();
          break;
      }
    };
    document.addEventListener("keydown", onKeyDown);
    return () => {
      document.removeEventListener("keydown", onKeyDown);
    };
  }, [isActive]);

  return (
    <div
      className={`menu_bottom_list${isActive ? " active" : ""}`}
      onMouseEnter={() => setKeyboardSelected(index)}
      onClick={submit}
    >
      <div
        dangerouslySetInnerHTML={{
          __html: data.label.includes("<div>")
            ? data.label
            : `<div class="m_header">${data.label}</div>`,
        }}
      />
    </div>
  );
}

export default MenuBottomNormal;

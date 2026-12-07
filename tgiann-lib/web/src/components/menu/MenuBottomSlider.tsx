import { useState, useEffect } from "react";
import { FaAngleLeft, FaAngleRight } from "react-icons/fa6";
import { fetchNui } from "fivem-nui-react";
import { MenuElement } from "../../types";

interface MenuBottomSliderProps {
  keyboardSelected: number;
  index: number;
  data: MenuElement;
  setKeyboardSelected: (index: number) => void;
  id: string;
}

function MenuBottomSlider({
  keyboardSelected,
  index,
  data,
  setKeyboardSelected,
  id,
}: MenuBottomSliderProps) {
  const isActive = keyboardSelected === index;
  const [value, setValue] = useState(data.min ?? 0);
  const increase = () => {
    setValue((newValue) => {
      newValue = newValue + 1;
      if (newValue > (data.max ?? 0)) newValue = data.min ?? 0;
      data.value = newValue;
      fetchNui("menu_change", { element: data, id });
      return newValue;
    });
  };

  const decrease = () => {
    setValue((newValue) => {
      newValue = newValue - 1;
      if (newValue < (data.min ?? 0)) newValue = data.max ?? 0;
      data.value = newValue;
      fetchNui("menu_change", { element: data, id });
      return newValue;
    });
  };

  const submit = () => {
    fetchNui("menu_submit", { element: data, id });
  };

  useEffect(() => {
    if (!isActive) return;
    const onKeyDown = (e: KeyboardEvent) => {
      switch (e.keyCode) {
        case 39: //right
          increase();
          break;
        case 37: //left
          decrease();
          break;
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
      className={`menu_bottom_slider${isActive ? " active" : ""}`}
      onMouseEnter={() => setKeyboardSelected(index)}
    >
      <div className="menu_bottom_slider_arrow" onClick={decrease}>
        <FaAngleLeft />
      </div>
      <div className="menu_bottom_slider_mid" onClick={submit}>
        <div className="m_header">{data.label}</div>
        <div className="menu_bottom_slider_value">{value}</div>
      </div>
      <div className="menu_bottom_slider_arrow" onClick={increase}>
        <FaAngleRight />
      </div>
    </div>
  );
}

export default MenuBottomSlider;

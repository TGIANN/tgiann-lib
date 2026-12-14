import { useEffect, useRef, useState } from "react";
import { fetchNui } from "fivem-nui-react";
import MenuBottomSlider from "./MenuBottomSlider";
import MenuBottomNormal from "./MenuBottomNormal";
import { MenuData } from "../../types";

interface MenuBottomListProps {
  menuData: MenuData;
}

function MenuBottomList({ menuData }: MenuBottomListProps) {
  const [lastScrollIsKeyboard, setLastScrollIsKeyboard] = useState(false);
  const bottomListRef = useRef<HTMLDivElement>(null);
  const elementRef = useRef<HTMLDivElement>(null);

  const { elements, id } = menuData;
  const [keyboardSelected, setKeyboardSelected] = useState(0);

  useEffect(() => {
    const onKeyDown = (e: KeyboardEvent) => {
      switch (e.keyCode) {
        case 40: // bottom
          setKeyboardSelected((newValue) => {
            newValue++;
            if (newValue >= elements.length) newValue = 0;
            const element = elements[newValue];
            fetchNui("menu_change", { element, id });
            setLastScrollIsKeyboard(true);
            return newValue;
          });
          break;
        case 38: // top
          setKeyboardSelected((newValue) => {
            newValue--;
            if (newValue < 0) newValue = elements.length - 1;
            const element = elements[newValue];
            fetchNui("menu_change", { element, id });
            setLastScrollIsKeyboard(true);
            return newValue;
          });
          break;
      }
    };
    document.addEventListener("keydown", onKeyDown);
    return () => {
      document.removeEventListener("keydown", onKeyDown);
    };
  }, []);

  useEffect(() => {
    if (!lastScrollIsKeyboard) return;
    if (!elementRef?.current) return;
    elementRef.current.scrollIntoView({
      behavior: "smooth",
      block: "start",
    });
    setLastScrollIsKeyboard(false);
  }, [lastScrollIsKeyboard]);

  return (
    <div className="menu_bottom_lists" ref={bottomListRef}>
      {elements.map((data, index) => {
        return (
          <div
            key={"top" + index}
            ref={keyboardSelected == index ? elementRef : null}
          >
            <div className="menu_bottom_divider"></div>
            {data.type === "slider" ? (
              <MenuBottomSlider
                key={index + data.name}
                keyboardSelected={keyboardSelected}
                index={index}
                data={data}
                setKeyboardSelected={setKeyboardSelected}
                id={id}
              />
            ) : (
              <MenuBottomNormal
                key={index + data.name}
                keyboardSelected={keyboardSelected}
                index={index}
                data={data}
                setKeyboardSelected={setKeyboardSelected}
                id={id}
              />
            )}
          </div>
        );
      })}
    </div>
  );
}

export default MenuBottomList;

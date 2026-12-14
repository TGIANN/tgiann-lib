import { useEffect, useState } from "react";
import "../../css/menu.css";
import MenuTop from "./MenuTop";
import MenuBottom from "./MenuBottom";
import { useNuiEvent, fetchNui } from "fivem-nui-react";
import { GameRender } from "../../GameRender";
import { motion, AnimatePresence } from "framer-motion";
import { MenuData } from "../../types";

function Menu() {
  const [menuData, setMenuData] = useState<MenuData[]>([]);

  useNuiEvent<MenuData>("openMenu", (newData) => {
    setMenuData([...menuData, newData]);
  });

  useNuiEvent<string>("closeMenu", (id) => {
    setMenuData([
      ...menuData.filter((data) => {
        return data.id !== id;
      }),
    ]);
  });

  useNuiEvent<MenuData>("updateMenu", (newData) => {
    setMenuData([
      ...menuData.map((data) => {
        return data.id === newData.id
          ? { ...data, elements: [...newData.elements] }
          : data;
      }),
    ]);
  });

  const backMenu = () => {
    setMenuData((newData) => {
      const openedMenuData = newData[newData.length - 1];
      fetchNui("menu_cancel", { id: openedMenuData.id });
      return [
        ...newData.filter((_, index) => {
          return index !== newData.length - 1;
        }),
      ];
    });
  };

  const closeAllMenu = () => {
    fetchNui("menu_close_all");
    setMenuData([]);
  };

  useNuiEvent("closeAllMenu", closeAllMenu);

  useEffect(() => {
    if (menuData.length === 0) return;
    const onKeyDown = (e: KeyboardEvent) => {
      if (e.keyCode === 8 || e.keyCode === 27) backMenu();
    };
    document.addEventListener("keydown", onKeyDown);
    return () => {
      document.removeEventListener("keydown", onKeyDown);
    };
  }, [menuData.length > 0]);

  return (
    <AnimatePresence>
      {menuData.length > 0 ? (
        <motion.div
          className="menu_main_container"
          initial={{ opacity: 0 }}
          animate={{ opacity: 1 }}
          exit={{ opacity: 0 }}
        >
          <div className="menu_container">
            <GameRender />
            <MenuTop closeAllMenu={closeAllMenu} backMenu={backMenu} />
            <MenuBottom
              key={menuData[menuData.length - 1].id}
              menuData={menuData[menuData.length - 1]}
            />
          </div>
        </motion.div>
      ) : undefined}
    </AnimatePresence>
  );
}

export default Menu;

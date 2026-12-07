import { useState, useEffect } from "react";
import "../../css/inputMenu.css";
import { GameRender } from "../../GameRender";
import { motion, AnimatePresence } from "framer-motion";
import { useNuiEvent, fetchNui } from "fivem-nui-react";
import plus from "../../svg/plus.svg";
import minus from "../../svg/minus.svg";
import { useSelector } from "react-redux";
import { RootState, InputMenuData } from "../../types";

function InputMenu() {
  const lang = useSelector((state: RootState) => state.lang);
  const [inputValue, setInputValue] = useState<string | number>(0);

  const [menuData, setMenuData] = useState<InputMenuData | null>(null);

  useNuiEvent<InputMenuData>("openInputMenu", (newData) => {
    setMenuData({ ...newData });
  });

  useNuiEvent("closeInputMenu", () => {
    setMenuData(null);
  });

  const close = () => {
    fetchNui("menu_dialog_cancel", menuData!.id);
  };

  useEffect(() => {
    if (!menuData) return;
    const onKeyDown = (e: KeyboardEvent) => {
      if (e.keyCode === 27) close();
    };
    document.addEventListener("keydown", onKeyDown);
    return () => {
      document.removeEventListener("keydown", onKeyDown);
    };
  }, [menuData]);

  return (
    <AnimatePresence>
      {menuData ? (
        <motion.div
          className="input_menu_main_container"
          initial={{ opacity: 0 }}
          animate={{ opacity: 1 }}
          exit={{ opacity: 0 }}
        >
          <div className="input_menu_container">
            <GameRender />

            <div className="input_menu_header">
              <div className="input_menu_header_label">{menuData.title}</div>
              <div className="menu_bottom_divider" style={{ margin: 0 }}></div>
              <div className="input_menu_header_desc">
                {menuData.desc || lang.INPUT_DEFAULT_DESC}
              </div>
            </div>
            <div className="input_menu_input_box">
              <input
                type={menuData.inputType || "text"}
                className="input_menu_input"
                value={inputValue}
                onChange={(e) =>
                  setInputValue(
                    menuData.inputType === "number"
                      ? Number(e.target.value)
                      : e.target.value
                  )
                }
              />
              {menuData.inputType === "number" ? (
                <>
                  <div
                    className="input_increase_decrease_button"
                    onClick={() => setInputValue(Number(inputValue) + 1)}
                  >
                    <img src={plus} alt="" />
                  </div>
                  <div
                    className="input_increase_decrease_button"
                    onClick={() => setInputValue(Number(inputValue) - 1)}
                  >
                    <img src={minus} alt="" />
                  </div>
                </>
              ) : undefined}
            </div>
            <div className="input_menu_buttons">
              <div
                className="input_menu_button input_cancel_button"
                onClick={close}
              >
                {lang.CANCEL}
              </div>
              <div
                className="input_menu_button input_done_button"
                onClick={() =>
                  fetchNui("menu_dialog_submit", {
                    id: menuData.id,
                    value: inputValue,
                  })
                }
              >
                {lang.ACCEPT}
              </div>
            </div>
          </div>
        </motion.div>
      ) : undefined}
    </AnimatePresence>
  );
}

export default InputMenu;

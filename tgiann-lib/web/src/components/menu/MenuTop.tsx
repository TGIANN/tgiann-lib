import close from "../../svg/close.svg";
import back from "../../svg/back.svg";
import { useSelector } from "react-redux";
import { RootState } from "../../types";

interface MenuTopProps {
  closeAllMenu: () => void;
  backMenu: () => void;
}

function MenuTop({ closeAllMenu, backMenu }: MenuTopProps) {
  const lang = useSelector((state: RootState) => state.lang);
  return (
    <div className="menu_top">
      <div className="menu_top_left" onClick={backMenu}>
        <div className="menu_top_left_icon">
          <img src={back} alt="" />
        </div>
        <div className="menu_top_left_text">{lang.RETURN_TEXT}</div>
      </div>
      <div className="menu_top_right" onClick={closeAllMenu}>
        <img src={close} alt="" />
      </div>
    </div>
  );
}

export default MenuTop;

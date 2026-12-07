import MenuBottomList from "./MenuBottomList";
import { MenuData } from "../../types";

interface MenuBottomProps {
  menuData: MenuData;
}

function MenuBottom({ menuData }: MenuBottomProps) {
  return (
    <div className="menu_bottom">
      <div className="menu_bottom_header">
        <div className="menu_bottom_header_label">{menuData.header}</div>
      </div>
      <MenuBottomList menuData={menuData} />
    </div>
  );
}

export default MenuBottom;

import { fetchNui } from "fivem-nui-react";
import { useState } from "react";
import useUnixToData from "../../../functions/unixToData";
import useMoneyFormat from "../../../functions/useMoneyFormat";
import { useDispatch, useSelector } from "react-redux";
import CompanyEmployee from "./CompanyEmployee";
import CompanyTransfer from "./CompanyTransfer";
import NormalMenu from "../NormalMenu";
import { setOpenedMenu } from "../../../stores/company";
import { RootState } from "../../../types";

function CompanyOwnerMenu() {
  const lang = useSelector((state: RootState) => state.lang);
  const dispatch = useDispatch();

  const unixToData = useUnixToData();

  const [menuType, setMenuType] = useState<"main" | "employee" | "transfer">("main");
  const [sellConfirm, setSellConfirm] = useState(false);
  const menuData = useSelector((state: RootState) => state.company.menuData);

  const moneyFormat = useMoneyFormat(menuData.priceSymbol);
  const companyMoneyFormat = useMoneyFormat();

  const close = () => {
    fetchNui("companyClose");
    dispatch(setOpenedMenu(null));
  };

  const payRent = (keyName: string) => {
    fetchNui("companyPayRent", keyName);
  };

  const getMoney = (keyName: string) => {
    fetchNui("companyGetMoney", keyName);
  };

  const sellBack = (keyName: string) => {
    if (!sellConfirm) return setSellConfirm(true);
    fetchNui("companySellBack", keyName);
    dispatch(setOpenedMenu(null));
  };

  return menuType === "main" ? (
    <NormalMenu close={close} header={lang?.COMPANY_COMPANY_MENU ?? ""}>
      {!menuData.rentUnlimited && (
      <div
        className="normal_menu_menu_button"
        onClick={() => payRent(menuData.keyName!)}
      >
        <div className="normal_menu_text_container">
          <div className="normal_menu_text_left">{lang?.COMPANY_RENT_COMPANY}</div>
          <div className="normal_menu_text_right">
            {moneyFormat(menuData.rentMoney ?? 0)}
          </div>
        </div>
        <div className="normal_menu_text_container">
          <div className="normal_menu_text_left">{lang?.COMPANY_RENT_DAY}</div>
          <div className="normal_menu_text_right">
            {unixToData(menuData.canRentTime ?? 0)}
          </div>
        </div>
        <div className="normal_menu_text_container">
          <div className="normal_menu_text_left">{lang?.COMPANY_LAST_RENT_DAY}</div>
          <div className="normal_menu_text_right">
            {unixToData(menuData.lastRentTime ?? 0)}
          </div>
        </div>
        {menuData.nextRentPeriodDay !== undefined && (
          <div className="normal_menu_text_container">
            <div className="normal_menu_text_left">{lang?.COMPANY_NEXT_RENT_PERIOD}</div>
            <div className="normal_menu_text_right">{menuData.nextRentPeriodDay}</div>
          </div>
        )}
        {menuData.rentPeriodLabel && (
          <div className="normal_menu_text_note">{menuData.rentPeriodLabel}</div>
        )}
      </div>
      )}

      <div
        className="normal_menu_text_container_type_2 normal_menu_menu_button"
        onClick={() => getMoney(menuData.keyName!)}
      >
        <div className="normal_menu_text_container">
          <div className="normal_menu_text_left">{lang?.COMPANY_COMPNAY_MONEY}</div>
          <div className="normal_menu_text_right">
            {companyMoneyFormat(menuData.money ?? 0)}
          </div>
        </div>
        <div className="normal_menu_text_left">{lang?.COMPANY_COMPANY_WITHDRAW}</div>
      </div>

      {menuData.canHireEmployee && (
        <div
          className="normal_menu_text_container normal_menu_menu_button"
          onClick={() => setMenuType("employee")}
        >
          <div className="normal_menu_text_left">{lang?.COMPANY_EMPLOYEE_ACTION}</div>
        </div>
      )}

      {menuData.canTransfer !== false && (
        <div
          className="normal_menu_text_container normal_menu_menu_button"
          onClick={() => setMenuType("transfer")}
        >
          <div className="normal_menu_text_left">{lang?.COMPANY_TRANSFER_OWNERSHIP}</div>
        </div>
      )}

      {menuData.canSellBack !== false && (
        <div
          className="normal_menu_text_container normal_menu_menu_button"
          onClick={() => sellBack(menuData.keyName!)}
        >
          <div className="normal_menu_text_left">
            {sellConfirm ? lang?.COMPANY_SELL_BACK_CONFIRM : lang?.COMPANY_SELL_BACK}
          </div>
        </div>
      )}
    </NormalMenu>
  ) : menuType === "employee" ? (
    <CompanyEmployee
      keyName={menuData.keyName!}
      employeeList={menuData.employeeList ?? []}
      close={() => setMenuType("main")}
    />
  ) : (
    <CompanyTransfer keyName={menuData.keyName!} close={() => setMenuType("main")} />
  );
}

export default CompanyOwnerMenu;

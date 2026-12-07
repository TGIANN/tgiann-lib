import { fetchNui } from "fivem-nui-react";
import NormalMenu from "../NormalMenu";
import useMoneyFormat from "../../../functions/useMoneyFormat";
import { useDispatch, useSelector } from "react-redux";
import { setOpenedMenu } from "../../../stores/company";
import { RootState } from "../../../types";

function CompanyMenu() {
  const lang = useSelector((state: RootState) => state.lang);
  const dispatch = useDispatch();
  const menuData = useSelector((state: RootState) => state.company.menuData);

  const moneyFormat = useMoneyFormat(menuData.priceSymbol);

  const buyCompany = (keyName: string) => {
    fetchNui("companyBuy", keyName);
    dispatch(setOpenedMenu(null));
  };

  const close = () => {
    fetchNui("companyClose");
    dispatch(setOpenedMenu(null));
  };

  return (
    <NormalMenu close={close} header={lang?.COMPANY_COMPANY_MENU ?? ""}>
      <div
        className="normal_menu_menu_button"
        onClick={() => buyCompany(menuData.keyName!)}
      >
        <div className="normal_menu_text_container">
          <div className="normal_menu_text_left">{lang?.COMPANY_BUY_COMPANY}</div>
          <div className="normal_menu_text_right">
            {moneyFormat(menuData.money ?? 0)}
            {!menuData.rentUnlimited && ` (${lang?.COMPANY_RENT_FOR_DAY}${menuData.rentPeriodDay})`}
          </div>
        </div>
        {menuData.rentPeriodLabel && (
          <div className="normal_menu_text_note">{menuData.rentPeriodLabel}</div>
        )}
      </div>
    </NormalMenu>
  );
}

export default CompanyMenu;

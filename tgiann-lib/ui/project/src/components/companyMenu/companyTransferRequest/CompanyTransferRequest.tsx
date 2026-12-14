import { useEffect, useState } from "react";
import { useDispatch, useSelector } from "react-redux";
import { fetchNui } from "fivem-nui-react";
import NormalMenu from "../NormalMenu";
import { setOpenedMenu, setTransferRequestData } from "../../../stores/company";
import { RootState } from "../../../types";
import useMoneyFormat from "../../../functions/useMoneyFormat";

const REQUEST_TIMEOUT_SECONDS = 60;

function CompanyTransferRequest() {
  const dispatch = useDispatch();
  const lang = useSelector((state: RootState) => state.lang);
  const data = useSelector((state: RootState) => state.company.transferRequestData);
  const moneyFormat = useMoneyFormat(data?.priceSymbol);
  const [secondsLeft, setSecondsLeft] = useState(REQUEST_TIMEOUT_SECONDS);

  const respond = (accepted: boolean) => {
    fetchNui("companyTransferRespond", { keyName: data!.keyName, accepted });
    dispatch(setOpenedMenu(null));
    dispatch(setTransferRequestData(null));
  };

  useEffect(() => {
    if (!data) return;
    if (secondsLeft <= 0) {
      respond(false);
      return;
    }
    const timeout = setTimeout(() => setSecondsLeft((s) => s - 1), 1000);
    return () => clearTimeout(timeout);
  }, [secondsLeft, data]);

  if (!data) return null;

  return (
    <NormalMenu close={() => respond(false)} header={lang?.COMPANY_TRANSFER_REQUEST_TITLE ?? ""}>
      <div className="normal_menu_text_container_type_2 normal_menu_menu_button">
        <div className="normal_menu_text_container">
          <div className="normal_menu_text_left">{data.businessName}</div>
        </div>
        <div className="normal_menu_text_container">
          <div className="normal_menu_text_left">{lang?.COMPANY_TRANSFER_REQUEST_FROM_LABEL}</div>
          <div className="normal_menu_text_right">{data.fromName}</div>
        </div>
        <div className="normal_menu_text_container">
          <div className="normal_menu_text_left">{lang?.COMPANY_TRANSFER_REQUEST_PRICE_LABEL}</div>
          <div className="normal_menu_text_right">
            {data.price > 0 ? moneyFormat(data.price) : lang?.COMPANY_TRANSFER_FREE}
          </div>
        </div>
      </div>

      <div
        className="normal_menu_text_container normal_menu_menu_button"
        onClick={() => respond(true)}
      >
        <div className="normal_menu_text_left">
          {lang.ACCEPT} ({secondsLeft}s)
        </div>
      </div>
      <div
        className="normal_menu_text_container normal_menu_menu_button"
        onClick={() => respond(false)}
      >
        <div className="normal_menu_text_left">{lang.CANCEL}</div>
      </div>
    </NormalMenu>
  );
}

export default CompanyTransferRequest;

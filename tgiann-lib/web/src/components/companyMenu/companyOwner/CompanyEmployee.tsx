import { useState } from "react";
import CompanyNewEmployee from "./CompanyNewEmployee";
import { useDispatch, useSelector } from "react-redux";
import NormalMenu from "../NormalMenu";
import { FaChevronLeft } from "react-icons/fa6";
import { fetchNui } from "fivem-nui-react";
import { removeEmployee } from "../../../stores/company";
import { RootState, Employee } from "../../../types";

interface CompanyEmployeeProps {
  employeeList: Employee[];
  keyName: string;
  close: () => void;
}

export default function CompanyEmployee({ employeeList, keyName, close }: CompanyEmployeeProps) {
  const [menuType, setMenuType] = useState<"main" | "hire">("main");
  const lang = useSelector((state: RootState) => state.lang);
  const dispatch = useDispatch();

  return menuType === "main" ? (
    <NormalMenu
      close={close}
      header={lang?.COMPANY_EMPLOYEE_ACTION ?? ""}
      closeIcon={<FaChevronLeft />}
    >
      <div
        className="normal_menu_text_container normal_menu_menu_button"
        onClick={() => setMenuType("hire")}
      >
        {lang?.COMPANY_HIRE_EMPLOYEE}
      </div>

      {employeeList.length > 0 ? (
        employeeList.map((data) => {
          return (
            <div
              key={data.id}
              className="normal_menu_text_container normal_menu_menu_button"
              style={{ justifyContent: "space-between", flexDirection: "row" }}
              onClick={() => {
                fetchNui("companyRemoveEmployee", {
                  keyName,
                  citizenId: data.citizenId,
                });
                dispatch(removeEmployee(data.id));
              }}
            >
              <div className="normal_menu_text_right">{data.name}</div>
              <div className="normal_menu_text_left">{lang?.COMPANY_FIRE_PLAYER}</div>
            </div>
          );
        })
      ) : (
        <div className="normal_menu_text_container normal_menu_menu_button">
          {lang?.COMPANY_NO_EMPLOYEE}
        </div>
      )}
    </NormalMenu>
  ) : (
    <CompanyNewEmployee keyName={keyName} close={() => setMenuType("main")} />
  );
}

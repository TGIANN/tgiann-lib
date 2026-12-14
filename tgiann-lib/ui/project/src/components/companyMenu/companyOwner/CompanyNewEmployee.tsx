import { useSelector } from "react-redux";
import NormalMenu from "../NormalMenu";
import { FaChevronLeft } from "react-icons/fa6";
import { useEffect, useState } from "react";
import { useNuiCallback, fetchNui } from "fivem-nui-react";
import { RootState, Player } from "../../../types";

interface CompanyNewEmployeeProps {
  keyName: string;
  close: () => void;
}

export default function CompanyNewEmployee({
  keyName,
  close,
}: CompanyNewEmployeeProps) {
  const [loading, setLoading] = useState(true);
  const lang = useSelector((state: RootState) => state.lang);
  const [players, setPlayers] = useState<Player[]>([]);

  const removePlayer = (citizenId: string) =>
    setPlayers((prev) =>
      prev.filter((player) => player.citizenId !== citizenId),
    );

  const [companyGetClosestPlayer] = useNuiCallback<Player[]>(
    "companyGetClosestPlayer",
    (result) => {
      setPlayers(result);
      setLoading(false);
    },
  );

  useEffect(() => {
    companyGetClosestPlayer();
  }, [companyGetClosestPlayer]);

  return (
    <NormalMenu
      close={close}
      header={lang?.COMPANY_EMPLOYEE_ACTION ?? ""}
      closeIcon={<FaChevronLeft />}
    >
      {loading ? (
        <div className="normal_menu_text_container normal_menu_menu_button">
          {lang?.COMPANY_LOADING}
        </div>
      ) : players.length === 0 ? (
        <div className="normal_menu_text_container normal_menu_menu_button">
          {lang?.COMPANY_NO_PLAYER}
        </div>
      ) : (
        players.map((player) => (
          <div
            key={player.citizenId}
            className="normal_menu_text_container normal_menu_menu_button"
            onClick={() => {
              fetchNui("companyAddEmployee", {
                keyName,
                citizenId: player.citizenId,
              });
              removePlayer(player.citizenId);
            }}
          >
            <div className="normal_menu_text_left">{player.name}</div>
            <div className="normal_menu_text_right">{player.id}</div>
          </div>
        ))
      )}
    </NormalMenu>
  );
}

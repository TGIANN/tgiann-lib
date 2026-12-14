import { useState, useEffect } from "react";
import { useDispatch, useSelector } from "react-redux";
import { FaChevronLeft } from "react-icons/fa6";
import { fetchNui, useNuiCallback } from "fivem-nui-react";
import NormalMenu from "../NormalMenu";
import { setOpenedMenu } from "../../../stores/company";
import { RootState, Player } from "../../../types";

interface CompanyTransferProps {
  keyName: string;
  close: () => void;
}

type Step = "players" | "action" | "price";

export default function CompanyTransfer({ keyName, close }: CompanyTransferProps) {
  const [step, setStep] = useState<Step>("players");
  const [loading, setLoading] = useState(true);
  const [players, setPlayers] = useState<Player[]>([]);
  const [selectedPlayer, setSelectedPlayer] = useState<Player | null>(null);
  const [price, setPrice] = useState<number>(0);
  const lang = useSelector((state: RootState) => state.lang);
  const dispatch = useDispatch();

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

  const submitTransfer = (finalPrice: number) => {
    fetchNui("companyClose");
    dispatch(setOpenedMenu(null));
    fetchNui("companyTransferOwnership", {
      keyName,
      citizenId: selectedPlayer!.citizenId,
      price: finalPrice,
    });
  };

  if (step === "price") {
    return (
      <NormalMenu
        close={() => setStep("action")}
        header={lang?.COMPANY_TRANSFER_PRICE_TITLE ?? ""}
        closeIcon={<FaChevronLeft />}
      >
        <div className="normal_menu_menu_desc">{lang?.COMPANY_TRANSFER_PRICE_DESC}</div>
        <div className="normal_menu_input_box">
          <input
            className="normal_menu_input"
            type="number"
            min={1}
            value={price || ""}
            onChange={(e) => setPrice(Number(e.target.value))}
            autoFocus
          />
        </div>
        <div
          className="normal_menu_text_container normal_menu_menu_button"
          style={price > 0 ? undefined : { opacity: 0.4, pointerEvents: "none" }}
          onClick={() => submitTransfer(price)}
        >
          <div className="normal_menu_text_left">{lang?.COMPANY_TRANSFER_PAID}</div>
        </div>
      </NormalMenu>
    );
  }

  if (step === "action" && selectedPlayer) {
    return (
      <NormalMenu
        close={() => {
          setStep("players");
          setSelectedPlayer(null);
        }}
        header={selectedPlayer.name}
        closeIcon={<FaChevronLeft />}
      >
        <div
          className="normal_menu_text_container normal_menu_menu_button"
          onClick={() => submitTransfer(0)}
        >
          <div className="normal_menu_text_left">{lang?.COMPANY_TRANSFER_FREE}</div>
        </div>
        <div
          className="normal_menu_text_container normal_menu_menu_button"
          onClick={() => setStep("price")}
        >
          <div className="normal_menu_text_left">{lang?.COMPANY_TRANSFER_PAID}</div>
        </div>
      </NormalMenu>
    );
  }

  return (
    <NormalMenu
      close={close}
      header={lang?.COMPANY_TRANSFER_OWNERSHIP ?? ""}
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
              setSelectedPlayer(player);
              setStep("action");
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

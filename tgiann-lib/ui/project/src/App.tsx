import DrawText from "./components/drawText/DrawText";
import "@fontsource-variable/inter";
import "./fontfaces.css";
import Menu from "./components/menu/Menu";
import "./css/main.css";
import InputMenu from "./components/inputMenu/InputMenu";
import { useNuiEvent } from "fivem-nui-react";
import DrawText3D from "./components/drawText3d/DrawText3D";
import KeyHelpMenu from "./components/keyHelpMenu/KeyHelpMenu";
import KeyHints from "./components/keyHints/KeyHints";
import WorldProgress from "./components/worldProgress/WorldProgress";
import HeadTextUi from "./components/headTextUi/HeadTextUi";
import { useDispatch, useSelector } from "react-redux";
import { setConfig } from "./stores/config";
import { setMoneyLocale } from "./functions/money";
import { setLang } from "./stores/lang";
import setGreenColor from "./functions/setGreenColor";
import setDarkMode from "./functions/setDarkMode";
import useLocalStorageState from "use-local-storage-state";
import { useEffect, useState } from "react";
import CompanyOwnerMenu from "./components/companyMenu/companyOwner/CompanyOwnerMenu";
import CompanyMenu from "./components/companyMenu/companyBuy/CompanyMenu";
import CompanyTransferRequest from "./components/companyMenu/companyTransferRequest/CompanyTransferRequest";
import Gizmo from "./components/gizmo/Gizmo";
import AdminHost from "./admin/AdminHost";
import SceneEditorHost from "./admin/scene/SceneEditorHost";
import Cinematic from "./components/cinematic/Cinematic";
import CopyWindow from "./components/copyWindow/CopyWindow";
import { setMenuData, setOpenedMenu, setTransferRequestData } from "./stores/company";
import { fetchNui } from "fivem-nui-react";
import { RootState, GreenColorData, CompanyMenuData, TransferRequestData, ConfigState, LangState } from "./types";

function App() {
  const [lumiHudColorIsActive, setLumiHudColorIsActive] = useState(false);
  const dispatch = useDispatch();
  const openedMenu = useSelector(
    (state: RootState) => state.company.openedMenu,
  );

  // Dark mode: the player's choice survives in localStorage, the config value is only the first-time default
  const [darkModePref, setDarkModePref] = useLocalStorageState<boolean | null>(
    "tgiannDarkMode",
    { defaultValue: null },
  );

  useNuiEvent<GreenColorData>("setLumiHudColor", (color) => {
    setLumiHudColorIsActive(true);
    setGreenColor(color);
  });

  useNuiEvent<boolean>("setDarkMode", (state) => {
    setDarkModePref(state);
    setDarkMode(state);
  });

  useNuiEvent<{ config: ConfigState; defaultColor: GreenColorData }>(
    "updateClientData",
    (data) => {
      setMoneyLocale(data.config.locale);
      dispatch(setConfig(data.config));
      if (!lumiHudColorIsActive) setGreenColor(data.defaultColor);
      const darkState = darkModePref ?? data.config.darkMode === true;
      setDarkMode(darkState);
      fetchNui("setDarkModeState", { state: darkState });
    },
  );

  useNuiEvent<{ lang: LangState }>("setLang", (data) => {
    dispatch(setLang(data.lang));
  });

  useNuiEvent<CompanyMenuData>("companyBuy", (result) => {
    dispatch(setMenuData(result));
    dispatch(setOpenedMenu("companyMenu"));
  });

  useNuiEvent<CompanyMenuData>("companyOpen", (result) => {
    dispatch(setMenuData(result));
    dispatch(setOpenedMenu("companyOwnerMenu"));
  });

  useNuiEvent<CompanyMenuData>("companyUpdate", (result) => {
    dispatch(setMenuData(result));
  });

  useNuiEvent<TransferRequestData>("companyTransferRequest", (result) => {
    dispatch(setTransferRequestData(result));
    dispatch(setOpenedMenu("companyTransferRequest"));
  });

  useEffect(() => {
    setTimeout(() => fetchNui("uiReady"), 2000);
  }, []);

  return (
    <>
      <DrawText3D />
      <DrawText />
      <Menu />
      <InputMenu />
      <KeyHelpMenu />
      <KeyHints />
      <WorldProgress />
      <HeadTextUi />
      <Gizmo />
      <AdminHost />
      <SceneEditorHost />
      <CopyWindow />
      <Cinematic />
      {openedMenu === "companyMenu" && <CompanyMenu />}
      {openedMenu === "companyOwnerMenu" && <CompanyOwnerMenu />}
      {openedMenu === "companyTransferRequest" && <CompanyTransferRequest />}
    </>
  );
}

export default App;

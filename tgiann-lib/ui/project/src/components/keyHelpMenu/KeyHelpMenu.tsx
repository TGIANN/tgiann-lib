import { useState } from "react";
import KeyHelpMenuRow from "./KeyHelpMenuRow";
import { useNuiEvent } from "fivem-nui-react";
import { KeyHelpData } from "../../types";

function KeyHelpMenu() {
  const [helpData, setHelpData] = useState<KeyHelpData[] | undefined>(undefined);

  useNuiEvent<KeyHelpData[]>("openKeyHelpMenu", (data) => {
    setHelpData([...data]);
  });

  useNuiEvent("closeKeyHelpMenu", () => {
    setHelpData(undefined);
  });

  return (
    helpData && (
      <div className="key_help_menu_container">
        {helpData.map((data, index) => {
          return <KeyHelpMenuRow key={index} label={data.label} icon={data.icon} style={data.style} />;
        })}
      </div>
    )
  );
}

export default KeyHelpMenu;

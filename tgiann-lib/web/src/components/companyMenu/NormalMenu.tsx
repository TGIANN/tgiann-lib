import { useEffect, ReactNode } from "react";
import { FaDoorOpen } from "react-icons/fa6";

interface NormalMenuProps {
  children: ReactNode;
  close: () => void;
  header: string;
  closeIcon?: ReactNode;
}

function NormalMenu({ children, close, header, closeIcon: CloseIcon }: NormalMenuProps) {
  useEffect(() => {
    const handleKeyDown = (e: KeyboardEvent) => {
      if (e.key === "Escape") close();
    };

    window.addEventListener("keydown", handleKeyDown);
    return () => window.removeEventListener("keydown", handleKeyDown);
  }, []);

  return (
    <div className="normal_menu_menu">
      <div className="normal_menu_menu_header">
        <div className="normal_menu_menu_header_label">{header}</div>
        <div className="normal_menu_menu_close" onClick={close}>
          {CloseIcon ? CloseIcon : <FaDoorOpen />}
        </div>
      </div>

      <div className="normal_menu_menu_bottom">{children}</div>
    </div>
  );
}

export default NormalMenu;

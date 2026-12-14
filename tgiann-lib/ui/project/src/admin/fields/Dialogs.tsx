import { memo, useEffect, useState, type ReactNode } from "react";
import { createPortal } from "react-dom";
import { AnimatePresence, motion } from "framer-motion";
import { useT } from "../store";
import Button from "./Button";

const overlay = {
  initial: { opacity: 0 },
  animate: { opacity: 1 },
  exit: { opacity: 0, transition: { duration: 0.15, ease: "easeOut" as const } },
  transition: { duration: 0.2, ease: "easeOut" as const },
};

const modal = {
  initial: { opacity: 0, scale: 0.96 },
  animate: { opacity: 1, scale: 1 },
  exit: { opacity: 0, scale: 0.97, transition: { duration: 0.15, ease: "easeOut" as const } },
  transition: { duration: 0.2, ease: [0.2, 0, 0, 1] as const },
};

/** Esc closes the top dialog first, Enter runs its main button (onEnter); both are handled here and never reach the
 *  panel or a focused button (which would run its own click on Enter too). */
function useKeys(open: boolean, onClose: () => void, onEnter?: () => void) {
  useEffect(() => {
    if (!open) return;
    const onKey = (e: KeyboardEvent) => {
      if (e.key === "Escape") {
        e.preventDefault();
        e.stopPropagation();
        onClose();
      } else if (e.key === "Enter" && onEnter && !e.repeat) {
        e.preventDefault();
        e.stopPropagation();
        onEnter();
      }
    };
    window.addEventListener("keydown", onKey, true);
    return () => window.removeEventListener("keydown", onKey, true);
  }, [open, onClose, onEnter]);
}

interface ShellProps {
  open: boolean;
  onClose: () => void;
  children: ReactNode;
  width?: string;
  /** Enter runs this (the dialog's main button) */
  onEnter?: () => void;
}

/** Centered modal in a portal. Its body mounts with it, so field state starts fresh on every open. */
export const Modal = memo(function Modal({ open, onClose, children, width = "52vh", onEnter }: ShellProps) {
  useKeys(open, onClose, onEnter);
  return createPortal(
    <AnimatePresence>
      {open && (
        <motion.div key="overlay" {...overlay} className="tgi-admin pointer-events-auto fixed inset-0 z-[70] flex items-center justify-center bg-[rgba(0,0,0,0.6)]" onClick={onClose}>
          <motion.div
            {...modal}
            role="dialog"
            aria-modal="true"
            onClick={(e) => e.stopPropagation()}
            style={{ width }}
            className="flex flex-col gap-[1.8vh] rounded-[1.6vh] bg-[#121212] p-[2.6vh] shadow-[0_0_0_0.1vh_rgba(255,255,255,0.1),0_2.4vh_6.4vh_rgba(0,0,0,0.6)]"
          >
            {children}
          </motion.div>
        </motion.div>
      )}
    </AnimatePresence>,
    document.body,
  );
});

interface ConfirmProps {
  open: boolean;
  message: string;
  /** what the confirm button does ("Delete station"); never a plain "Yes" */
  confirmLabel: string;
  onConfirm: () => void;
  onCancel: () => void;
}

/** Every delete asks first and says what goes with it. */
export const ConfirmDialog = memo(function ConfirmDialog({ open, message, confirmLabel, onConfirm, onCancel }: ConfirmProps) {
  const t = useT();
  return (
    <Modal open={open} onClose={onCancel} onEnter={onConfirm} width="46vh">
      <span className="text-[1.9vh] font-semibold leading-[1.2] text-white">{t("ADMIN_CONFIRM_TITLE")}</span>
      <p className="text-[1.45vh] leading-[1.5] text-[#FFFFFFCC]">{message}</p>
      <div className="flex justify-end gap-[0.8vh] pt-[0.6vh]">
        <Button onClick={onCancel}>{t("ADMIN_CANCEL")}</Button>
        <Button variant="danger" onClick={onConfirm}>
          {confirmLabel}
        </Button>
      </div>
    </Modal>
  );
});

/** One tooltip for every [data-tip] element (a native title does not show in the game CEF). */
export function TooltipHost() {
  const [tip, setTip] = useState<{ text: string; x: number; y: number } | null>(null);
  useEffect(() => {
    const over = (e: MouseEvent) => {
      const el = (e.target as HTMLElement | null)?.closest<HTMLElement>("[data-tip]");
      const text = el?.dataset.tip;
      if (!el || !text) return setTip(null);
      const r = el.getBoundingClientRect();
      const half = 19 * (window.innerHeight / 100);
      setTip({ text, x: Math.max(half, Math.min(window.innerWidth - half, r.left + r.width / 2)), y: r.top });
    };
    const hide = () => setTip(null);
    document.addEventListener("mouseover", over);
    document.addEventListener("mousedown", hide, true);
    document.addEventListener("scroll", hide, true);
    return () => {
      document.removeEventListener("mouseover", over);
      document.removeEventListener("mousedown", hide, true);
      document.removeEventListener("scroll", hide, true);
    };
  }, []);
  if (!tip) return null;
  return createPortal(
    <span
      className="tgi-admin pointer-events-none fixed z-[90] w-max max-w-[36vh] rounded-[0.6vh] border border-[#FFFFFF1F] bg-[#262626] px-[1vh] py-[0.5vh] text-center text-[1.25vh] leading-[1.35] text-white"
      style={{ left: tip.x, top: tip.y, transform: "translate(-50%, calc(-100% - 0.8vh))" }}
    >
      {tip.text}
    </span>,
    document.body,
  );
}

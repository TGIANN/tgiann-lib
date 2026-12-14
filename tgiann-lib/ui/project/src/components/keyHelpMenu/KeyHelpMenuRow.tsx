import "../../css/keyHelpMenu.css";

import mouseScroll from "../../svg/mouseButtons/mouseScroll.svg";
import mouseRightClick from "../../svg/mouseButtons/mouseRightClick.svg";
import mouseLeftClick from "../../svg/mouseButtons/mouseLeftClick.svg";

// Letters
import aKey from "../../svg/keys/aKey.svg";
import bKey from "../../svg/keys/bKey.svg";
import cKey from "../../svg/keys/cKey.svg";
import dKey from "../../svg/keys/dKey.svg";
import eKey from "../../svg/keys/eKey.svg";
import fKey from "../../svg/keys/fKey.svg";
import gKey from "../../svg/keys/gKey.svg";
import hKey from "../../svg/keys/hKey.svg";
import iKey from "../../svg/keys/iKey.svg";
import jKey from "../../svg/keys/jKey.svg";
import kKey from "../../svg/keys/kKey.svg";
import lKey from "../../svg/keys/lKey.svg";
import mKey from "../../svg/keys/mKey.svg";
import nKey from "../../svg/keys/nKey.svg";
import oKey from "../../svg/keys/oKey.svg";
import pKey from "../../svg/keys/pKey.svg";
import qKey from "../../svg/keys/qKey.svg";
import rKey from "../../svg/keys/rKey.svg";
import sKey from "../../svg/keys/sKey.svg";
import tKey from "../../svg/keys/tKey.svg";
import uKey from "../../svg/keys/uKey.svg";
import vKey from "../../svg/keys/vKey.svg";
import wKey from "../../svg/keys/wKey.svg";
import xKey from "../../svg/keys/xKey.svg";
import yKey from "../../svg/keys/yKey.svg";
import zKey from "../../svg/keys/zKey.svg";

// Numbers
import num0Key from "../../svg/keys/num0Key.svg";
import num1Key from "../../svg/keys/num1Key.svg";
import num2Key from "../../svg/keys/num2Key.svg";
import num3Key from "../../svg/keys/num3Key.svg";
import num4Key from "../../svg/keys/num4Key.svg";
import num5Key from "../../svg/keys/num5Key.svg";
import num6Key from "../../svg/keys/num6Key.svg";
import num7Key from "../../svg/keys/num7Key.svg";
import num8Key from "../../svg/keys/num8Key.svg";
import num9Key from "../../svg/keys/num9Key.svg";

// Function keys
import f1Key from "../../svg/keys/f1Key.svg";
import f2Key from "../../svg/keys/f2Key.svg";
import f3Key from "../../svg/keys/f3Key.svg";
import f4Key from "../../svg/keys/f4Key.svg";
import f5Key from "../../svg/keys/f5Key.svg";
import f6Key from "../../svg/keys/f6Key.svg";
import f7Key from "../../svg/keys/f7Key.svg";
import f8Key from "../../svg/keys/f8Key.svg";
import f9Key from "../../svg/keys/f9Key.svg";
import f10Key from "../../svg/keys/f10Key.svg";
import f11Key from "../../svg/keys/f11Key.svg";
import f12Key from "../../svg/keys/f12Key.svg";

// Arrows
import arrowUpKey from "../../svg/keys/arrowUpKey.svg";
import arrowDownKey from "../../svg/keys/arrowDownKey.svg";
import arrowLeftKey from "../../svg/keys/arrowLeftKey.svg";
import arrowRightKey from "../../svg/keys/arrowRightKey.svg";

// Modifiers & special keys
import shiftKey from "../../svg/keys/shiftKey.svg";
import ctrlKey from "../../svg/keys/ctrlKey.svg";
import altKey from "../../svg/keys/altKey.svg";
import tabKey from "../../svg/keys/tabKey.svg";
import capsLockKey from "../../svg/keys/capsLockKey.svg";
import backspaceKey from "../../svg/keys/backspaceKey.svg";
import enterKey from "../../svg/keys/enterKey.svg";
import escKey from "../../svg/keys/escKey.svg";
import spaceKey from "../../svg/keys/spaceKey.svg";
import deleteKey from "../../svg/keys/deleteKey.svg";
import insertKey from "../../svg/keys/insertKey.svg";
import homeKey from "../../svg/keys/homeKey.svg";
import endKey from "../../svg/keys/endKey.svg";
import pageUpKey from "../../svg/keys/pageUpKey.svg";
import pageDownKey from "../../svg/keys/pageDownKey.svg";

const icons: Record<string, string> = {
  // Mouse
  mouseRightClick,
  mouseLeftClick,
  mouseScroll,

  // Letters
  aKey,
  bKey,
  cKey,
  dKey,
  eKey,
  fKey,
  gKey,
  hKey,
  iKey,
  jKey,
  kKey,
  lKey,
  mKey,
  nKey,
  oKey,
  pKey,
  qKey,
  rKey,
  sKey,
  tKey,
  uKey,
  vKey,
  wKey,
  xKey,
  yKey,
  zKey,

  // Numbers
  num0Key,
  num1Key,
  num2Key,
  num3Key,
  num4Key,
  num5Key,
  num6Key,
  num7Key,
  num8Key,
  num9Key,

  // Function keys
  f1Key,
  f2Key,
  f3Key,
  f4Key,
  f5Key,
  f6Key,
  f7Key,
  f8Key,
  f9Key,
  f10Key,
  f11Key,
  f12Key,

  // Arrows
  arrowUpKey,
  arrowDownKey,
  arrowLeftKey,
  arrowRightKey,

  // Modifiers & special keys
  shiftKey,
  ctrlKey,
  altKey,
  laltKey: altKey,
  tabKey,
  capsLockKey,
  backspaceKey,
  enterKey,
  escKey,
  spaceKey,
  deleteKey,
  insertKey,
  homeKey,
  endKey,
  pageUpKey,
  pageDownKey,
};

interface KeyHelpMenuRowProps {
  label: string;
  icon?: string | string[];
  style?: "title" | "hint";
}

function KeyHelpMenuRow({ label, icon, style }: KeyHelpMenuRowProps) {
  if (style === "title") return <div className="key_help_menu_title">{label}</div>;
  if (style === "hint") return <div className="key_help_menu_hint">{label}</div>;
  return (
    <div className="key_help_menu_row">
      {icon && (
        <div className="key_help_menu_left">
          {typeof icon === "string" ? (
            <img src={icons[icon]} alt="" />
          ) : (
            icon.map((i, index) => <img key={index} src={icons[i]} alt="" />)
          )}
        </div>
      )}
      <div className="key_help_menu_right">{label}</div>
    </div>
  );
}

export default KeyHelpMenuRow;

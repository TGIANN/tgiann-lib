export interface RootState {
  lang: LangState;
  config: ConfigState;
  company: CompanyState;
}

export interface LangState {
  RETURN_TEXT?: string;
  CANCEL?: string;
  ACCEPT?: string;
  INPUT_DEFAULT_DESC?: string;
  COPY_WINDOW_TITLE?: string;
  COPY_WINDOW_DESC?: string;
  COPY_WINDOW_COPY?: string;
  COMPANY_COMPANY_MENU?: string;
  COMPANY_BUY_COMPANY?: string;
  COMPANY_RENT_FOR_DAY?: string;
  COMPANY_RENT_COMPANY?: string;
  COMPANY_RENT_DAY?: string;
  COMPANY_LAST_RENT_DAY?: string;
  COMPANY_COMPNAY_MONEY?: string;
  COMPANY_COMPANY_WITHDRAW?: string;
  COMPANY_EMPLOYEE_ACTION?: string;
  COMPANY_HIRE_EMPLOYEE?: string;
  COMPANY_FIRE_PLAYER?: string;
  COMPANY_NO_EMPLOYEE?: string;
  COMPANY_LOADING?: string;
  COMPANY_NO_PLAYER?: string;
  COMPANY_TRANSFER_OWNERSHIP?: string;
  COMPANY_SELL_BACK?: string;
  COMPANY_SELL_BACK_CONFIRM?: string;
  COMPANY_TRANSFER_FREE?: string;
  COMPANY_TRANSFER_PAID?: string;
  COMPANY_TRANSFER_PRICE_TITLE?: string;
  COMPANY_TRANSFER_PRICE_DESC?: string;
  COMPANY_TRANSFER_REQUEST_TITLE?: string;
  COMPANY_TRANSFER_REQUEST_FROM_LABEL?: string;
  COMPANY_TRANSFER_REQUEST_PRICE_LABEL?: string;
  [key: string]: string | undefined;
}

export interface ConfigState {
  locale?: {
    moneyLocale: string;
    moneyCurrency: string;
    moneyDecimals?: number;
  };
  textUiLocation?: string;
  [key: string]: unknown;
}

export interface CompanyState {
  openedMenu: string | null;
  menuData: CompanyMenuData;
  transferRequestData: TransferRequestData | null;
}

export interface TransferRequestData {
  keyName: string;
  businessName: string;
  fromName: string;
  price: number;
  priceSymbol?: string;
}

export interface CompanyMenuData {
  keyName?: string;
  money?: number;
  rentMoney?: number;
  rentPeriodDay?: number;
  nextRentPeriodDay?: number;
  rentPeriodLabel?: string;
  canRentTime?: number;
  lastRentTime?: number;
  priceSymbol?: string;
  canHireEmployee?: boolean;
  canTransfer?: boolean;
  canSellBack?: boolean;
  rentUnlimited?: boolean;
  employeeList?: Employee[];
  [key: string]: unknown;
}

export interface Employee {
  id: number;
  citizenId: string;
  name: string;
}

export interface MenuElement {
  label: string;
  name: string;
  type?: "slider" | "button";
  value?: number;
  min?: number;
  max?: number;
  [key: string]: unknown;
}

export interface MenuData {
  id: string;
  header: string;
  elements: MenuElement[];
}

export interface DrawTextData {
  name: string;
  button: string;
  text: string;
}

export interface DrawText3DData {
  key: string;
  x: number;
  y: number;
  length: number;
  data: [string, string][];
}

export interface HeadTextPart {
  text: string;
  color?: string;
}

export interface HeadTextData {
  playerSrc: string | number;
  x: number;
  y: number;
  scale: number;
  parts: HeadTextPart[];
}

export interface InputMenuData {
  id: string;
  title: string;
  desc?: string;
  inputType?: "text" | "number";
}

export interface KeyHelpData {
  label: string;
  icon?: string | string[];
  /** "title" = bold heading of the menu (what is being placed), "hint" = soft explanation line; default = key row */
  style?: "title" | "hint";
}

export interface GreenColorData {
  background: string;
  color: string;
}

export interface Player {
  citizenId: string;
  name: string;
  id: number;
}

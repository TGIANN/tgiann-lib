import { useSelector } from "react-redux";
import { RootState } from "../types";

export default function useMoneyFormat(symbol?: string): (money: number) => string {
  const locale = useSelector((state: RootState) => state.config.locale);

  const moneyFormat = new Intl.NumberFormat(locale?.moneyLocale, {
    style: "currency",
    currency: locale?.moneyCurrency,
    minimumFractionDigits: 0,
    maximumFractionDigits: 2,
    currencyDisplay: symbol ? "code" : undefined,
  });

  const format = (money: number): string => {
    if (symbol)
      return moneyFormat
        .format(money)
        .replace(locale?.moneyCurrency ?? "", symbol)
        .trim();

    return moneyFormat.format(money);
  };

  return format;
}

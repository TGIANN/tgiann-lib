import { useSelector } from "react-redux";
import { RootState } from "../types";

export default function useMoneyFormat(symbol?: string): (money: number) => string {
  const locale = useSelector((state: RootState) => state.config.locale);

  const moneyDecimals = locale?.moneyDecimals ?? 2;

  // whole amounts show no decimals ($12), the others as many as tgiann-lib config.locale.moneyDecimals ($12.50)
  const decimals = { minimumFractionDigits: moneyDecimals, maximumFractionDigits: moneyDecimals, trailingZeroDisplay: "stripIfInteger" as const };
  const moneyFormat = new Intl.NumberFormat(locale?.moneyLocale, {
    style: "currency",
    currency: locale?.moneyCurrency,
    ...decimals,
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

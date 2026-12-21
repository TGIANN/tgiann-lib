export interface MoneyLocale {
  moneyLocale?: string;
  moneyCurrency?: string;
  /** Decimals of amounts that are not whole */
  moneyDecimals?: number;
}

/** Whole amounts show no decimals ($12), the others as many as moneyDecimals ($12.50) */
function createFormatter({ moneyLocale, moneyCurrency, moneyDecimals = 2 }: MoneyLocale) {
  const decimals = { minimumFractionDigits: moneyDecimals, maximumFractionDigits: moneyDecimals, trailingZeroDisplay: "stripIfInteger" as const };
  return new Intl.NumberFormat(moneyLocale || "en-US", { style: "currency", currency: moneyCurrency || "USD", ...decimals });
}

let formatter = createFormatter({});

/** One formatter for the admin panel, built from `config.locale` */
export function setMoneyLocale(locale: MoneyLocale | undefined) {
  try {
    formatter = createFormatter(locale ?? {});
  } catch {
    // a locale or currency code Intl does not know
    formatter = createFormatter({});
  }
}

export const formatMoney = (value: number) => formatter.format(value);

/** The sign of the server's currency ("$", "€") */
export const moneySymbol = () => formatter.formatToParts(0).find((p) => p.type === "currency")?.value ?? "$";

/** A schema writes money as the unit "$"; it is shown as the server's currency */
export const unitText = (unit: string) => (unit === "$" ? moneySymbol() : unit);

/** Fills "{0}", "{1}"...; a "$" next to one ("${0}", "{0} $") marks money, written by formatMoney when the value is a number */
export function fillText(text: string, valueOf: (index: number) => string | number | undefined): string {
  return text.replace(/(\$?)\{(\d+)\}( ?\$)?/g, (match, before: string, index: string, after = "") => {
    const value = valueOf(Number(index));
    if (value === undefined) return match;
    if ((before || after) && value !== "" && Number.isFinite(Number(value))) return formatMoney(Number(value));
    return `${before}${value}${after}`;
  });
}

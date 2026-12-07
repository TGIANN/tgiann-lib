import moment from "moment/min/moment-with-locales";

export default function useUnixToData(): (unixTimestamp: number) => string {
  const unixToData = (unixTimestamp: number): string => {
    return moment(new Date(unixTimestamp * 1000)).format("lll");
  };
  return unixToData;
}

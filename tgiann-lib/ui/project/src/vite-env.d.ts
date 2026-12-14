/// <reference types="vite/client" />

declare module "*.svg" {
  const content: string;
  export default content;
}

declare module "moment/min/moment-with-locales" {
  import moment from "moment";
  export default moment;
}

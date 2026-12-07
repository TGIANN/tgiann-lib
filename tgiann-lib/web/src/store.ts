import { configureStore } from "@reduxjs/toolkit";
import langReducer from "./stores/lang";
import configReducer from "./stores/config";
import companyReducer from "./stores/company";

const store = configureStore({
  reducer: {
    lang: langReducer,
    config: configReducer,
    company: companyReducer,
  },
});

export type AppDispatch = typeof store.dispatch;

export default store;

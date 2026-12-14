import { createSlice, PayloadAction } from "@reduxjs/toolkit";
import { LangState } from "../types";

export const langSlice = createSlice({
  name: "lang",
  initialState: {} as LangState,
  reducers: {
    setLang: (_: LangState, action: PayloadAction<LangState>) => {
      return action.payload;
    },
  },
});

export const { setLang } = langSlice.actions;

export default langSlice.reducer;

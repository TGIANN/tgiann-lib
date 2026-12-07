import { createSlice, PayloadAction } from "@reduxjs/toolkit";
import { ConfigState } from "../types";

export const configSlice = createSlice({
  name: "config",
  initialState: {} as ConfigState,
  reducers: {
    setConfig: (_: ConfigState, action: PayloadAction<ConfigState>) => {
      return action.payload;
    },
  },
});

export const { setConfig } = configSlice.actions;

export default configSlice.reducer;

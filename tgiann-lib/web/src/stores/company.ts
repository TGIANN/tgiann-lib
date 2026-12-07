import { createSlice, PayloadAction } from "@reduxjs/toolkit";
import { CompanyState, CompanyMenuData, TransferRequestData } from "../types";

const initialState: CompanyState = {
  openedMenu: null,
  menuData: {},
  transferRequestData: null,
};

export const companySlice = createSlice({
  name: "company",
  initialState,
  reducers: {
    setOpenedMenu: (state, action: PayloadAction<string | null>) => {
      state.openedMenu = action.payload;
    },
    setMenuData: (state, action: PayloadAction<CompanyMenuData>) => {
      state.menuData = action.payload;
    },
    removeEmployee: (state, action: PayloadAction<number>) => {
      const employeeId = action.payload;
      state.menuData.employeeList = state.menuData.employeeList?.filter(
        (employee) => employee.id !== employeeId
      );
    },
    setTransferRequestData: (
      state,
      action: PayloadAction<TransferRequestData | null>
    ) => {
      state.transferRequestData = action.payload;
    },
  },
});

export const { setOpenedMenu, setMenuData, removeEmployee, setTransferRequestData } =
  companySlice.actions;

export default companySlice.reducer;

const root = document.documentElement;

const setDarkMode = (enabled: boolean): void => {
  root.classList.toggle("dark", enabled);
};

export default setDarkMode;

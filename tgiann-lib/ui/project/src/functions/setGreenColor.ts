import { GreenColorData } from "../types";

const root = document.documentElement;

const setGreenColor = (data: GreenColorData): void => {
  const green = data.background;
  root.style.setProperty("--green", green);

  const hexWithAlpha20 = hexWithOpacity(green, 0.2);
  const darkerGreen = mixColors(green, "#000000", 0.8);

  root.style.setProperty("--green-opacity-20", hexWithAlpha20);
  root.style.setProperty("--green-hover", darkerGreen);
  root.style.setProperty("--green-text", data.color);
};

const hexWithOpacity = (hex: string, opacity: number): string => {
  const alpha = Math.round(opacity * 255)
    .toString(16)
    .padStart(2, "0")
    .toUpperCase();
  return hex + alpha;
};

const mixColors = (color1: string, color2: string, weight: number): string => {
  const c1 = hexToRgb(color1);
  const c2 = hexToRgb(color2);

  const r = Math.round(c1.r * weight + c2.r * (1 - weight));
  const g = Math.round(c1.g * weight + c2.g * (1 - weight));
  const b = Math.round(c1.b * weight + c2.b * (1 - weight));

  return rgbToHex(r, g, b);
};

const hexToRgb = (hex: string): { r: number; g: number; b: number } => {
  const bigint = parseInt(hex.slice(1), 16);
  return { r: (bigint >> 16) & 255, g: (bigint >> 8) & 255, b: bigint & 255 };
};

const rgbToHex = (r: number, g: number, b: number): string => {
  return "#" + ((1 << 24) | (r << 16) | (g << 8) | b).toString(16).slice(1);
};

export default setGreenColor;

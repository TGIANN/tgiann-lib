// Browser preview of the scene editor (dev server, ?scene): a road works scene with three workers picked.
import type { SceneLang, SceneRequest, SceneState, SceneToast } from "./types";

export const mockLang: SceneLang = {
  ADMIN_TOOL_SCENE_SAVE: "Kaydet ({0} / {1})",
  ADMIN_TOOL_CANCEL: "Vazgeç",
  ADMIN_TOOL_SCENE_DISCARD_BUTTON: "Değişiklikleri at",
  ADMIN_TOOL_SCENE_DISCARD: "Değişiklikleri atmak için tekrar bas",
  ADMIN_TOOL_SCENE_UNDO: "Geri al",
  ADMIN_TOOL_SCENE_REDO: "Yinele",
  ADMIN_TOOL_SCENE_PASTE: "İmlecin olduğu yere yapıştır",
  ADMIN_TOOL_SCENE_SEARCH: "Ara",
  ADMIN_TOOL_SCENE_NO_RESULT: "Sonuç yok",
  ADMIN_TOOL_SCENE_MODEL_TYPE: "Model adı yaz",
  ADMIN_TOOL_SCENE_ADD: "Ekle",
  ADMIN_TOOL_SCENE_BACK: "Geri",
  ADMIN_TOOL_SCENE_OK: "Tamam",
};

/** ?scene=catalog also opens the catalog drawer and a toast */
export const mockRequest: SceneRequest = {
  kind: "catalog",
  id: 1,
  title: "Ekle",
  groups: [
    { label: "Koni ve bariyerler", items: ["Koni", "Uzun koni", "Şeritli koni", "Yol bariyeri", "Uzun yol bariyeri", "Ok tabelası"] },
    { label: "İşçiler", items: ["İnşaat işçisi 1", "İnşaat işçisi 2", "İşçi 3"] },
    { label: "İş araçları", items: ["Servis kamyoneti", "Beton mikseri", "Dozer"] },
  ],
  kinds: [
    { label: "Prop", value: "prop" },
    { label: "Ped", value: "ped" },
    { label: "Araç", value: "vehicle" },
  ],
};

export const mockToast: SceneToast = { text: "Kopyalandı. Ctrl+V imlecin olduğu yere yapıştırır.", tone: "info", at: 1 };

export const mockState: SceneState = {
  busy: false,
  tools: [
    { id: "select", icon: "hand-pointer", label: "Seç", active: true },
    { id: "add", icon: "plus", label: "Ekle", key: "F" },
    { id: "k1", icon: "road-barrier", label: "Sıra diz", key: "L" },
    { id: "k2", icon: "ban", label: "Yolu kapat", key: "K" },
    { id: "k3", icon: "gauge", label: "Yavaşlat", key: "U" },
    { id: "k4", icon: "map-location", label: "Harita objesi", key: "M" },
    { id: "k5", icon: "layer-group", label: "Hazır gruplar", key: "P" },
    { id: "k6", icon: "car", label: "Test aracı", key: "Insert" },
    { id: "k7", icon: "location-dot", label: "Node'lar", key: "B", active: true },
  ],
  canUndo: true,
  canRedo: false,
  canPaste: false,
  count: 16,
  max: 612,
  discarding: false,
  selection: {
    title: "3 işçi",
    fields: [
      {
        type: "select",
        id: "pose",
        label: "Ne yapsın",
        value: "drill",
        options: [
          { label: "Levhacı", value: "flagger" },
          { label: "Matkapla del", value: "drill" },
          { label: "Çekiç vur", value: "hammer" },
          { label: "Kaynak yap", value: "weld" },
          { label: "Not al", value: "clipboard" },
          { label: "Süpür", value: "sweep" },
          { label: "Kahve iç", value: "coffee" },
          { label: "Dursun", value: "none" },
        ],
      },
    ],
    actions: [
      { id: "copy", icon: "copy", label: "Kopyala", key: "Ctrl+C" },
      { id: "ground", icon: "arrow-down", label: "Zemine oturt", key: "G" },
      { id: "k8", icon: "road", label: "Yola hizala", key: "H" },
      { id: "delete", icon: "trash-can", label: "Sil (3)", key: "Delete", tone: "danger" },
    ],
  },
  hint: [
    { keys: ["Sürükle"], label: "Gizmo ile taşı / döndür" },
    { keys: ["E", "R"], label: "Taşı / döndür" },
    { keys: ["Q"], label: "Yerel / dünya eksenleri" },
    { keys: ["Shift"], label: "Sürüklemeye başlarken basılı tut: kopyasını bırak" },
    { keys: ["Sağ tık"], label: "Etrafa bak" },
  ],
  back: false,
};

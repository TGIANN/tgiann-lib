import { defineConfig } from "vite";
import react from "@vitejs/plugin-react";
import tailwindcss from "@tailwindcss/vite";

// Game build output (TGIANN NUI standard): fixed file names instead of content hashes, so a release only changes
// the files whose code changed. Demo builds keep hashed names (demo.tgiann.com caches assets as immutable).
const nuiNames = { entryFileNames: "assets/[name].js", chunkFileNames: "assets/[name].js", assetFileNames: "assets/[name][extname]" };

// https://vitejs.dev/config/
export default defineConfig({
  // tailwind only styles the admin panel (src/admin/admin.css scans src/admin only)
  plugins: [react(), tailwindcss()],
  base: "./",
  build: {
    emptyOutDir: true,
    outDir: "../ui/build",
    chunkSizeWarningLimit: 1600,
    rollupOptions: {
      output: {
        ...nuiNames,
        manualChunks(id) {
          if (id.includes("node_modules")) {
            if (id.includes("/three/") || id.includes("@react-three")) {
              return "three-vendor";
            }
          }
        },
      },
    },
  },
});

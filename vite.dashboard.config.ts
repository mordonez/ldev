import {resolve} from 'node:path';

import {defineConfig} from 'vite';

const dashboardClientRoot = resolve(import.meta.dirname, 'src/entrypoints/dashboard/client');

export default defineConfig({
  root: dashboardClientRoot,
  oxc: {
    jsx: {
      runtime: 'classic',
      pragma: 'h',
      pragmaFrag: 'Fragment',
    },
  },
  build: {
    outDir: resolve(import.meta.dirname, 'dist/dashboard-client'),
    emptyOutDir: true,
    rolldownOptions: {
      input: resolve(dashboardClientRoot, 'index.html'),
    },
  },
});

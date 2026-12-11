import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';

export default defineConfig({
  plugins: [react()],
  server: {
    port: 5173,
    // In local dev, forward /api to the Node backend (in k8s, nginx/ingress does this)
    proxy: { '/api': 'http://localhost:3000' },
  },
});

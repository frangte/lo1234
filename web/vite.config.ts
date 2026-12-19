import react from '@vitejs/plugin-react'
import { defineConfig } from 'vite'

// Dev: the Go backend runs on :8080, Vite proxies /ws and /api to it.
export default defineConfig({
  plugins: [react()],
  server: {
    fs: { allow: ['..'] }, // ../shared is used by both web and mobile
    proxy: {
      '/ws': { target: 'ws://localhost:8080', ws: true },
      '/api': 'http://localhost:8080',
    },
  },
})

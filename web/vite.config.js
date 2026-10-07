import { fileURLToPath, URL } from 'node:url'
import { defineConfig } from 'vite'
import vue from '@vitejs/plugin-vue'

export default defineConfig({
  plugins: [vue()],
  resolve: {
    alias: {
      '@': fileURLToPath(new URL('./src', import.meta.url))
    }
  },
  server: {
    port: 10803,
    proxy: {
      '/api': {
        target: 'http://localhost:10800', // Points to your Go backend
        changeOrigin: true
      }
    }
  }
})
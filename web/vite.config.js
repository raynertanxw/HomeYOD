import { fileURLToPath, URL } from 'node:url'
import path from 'node:path'
import { defineConfig, loadEnv } from 'vite'
import vue from '@vitejs/plugin-vue'

export default defineConfig(({ mode }) => {
  // Load .env from the repo root (parent of ./web) with empty prefix to read WEB_PORT / MEDIA_SERVER_PORT
  const envDir = path.resolve(fileURLToPath(new URL('.', import.meta.url)), '..')
  const env = loadEnv(mode, envDir, '')

  const webPort = Number(env.WEB_PORT) || 10803
  const mediaServerPort = Number(env.MEDIA_SERVER_PORT) || 10800

  return {
    plugins: [vue()],
    resolve: {
      alias: {
        '@': fileURLToPath(new URL('./src', import.meta.url))
      }
    },
    server: {
      port: webPort,
      proxy: {
        '/api': {
          target: `http://localhost:${mediaServerPort}`,
          changeOrigin: true
        }
      }
    }
  }
})
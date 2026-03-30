import { fileURLToPath, URL } from 'node:url'
import { defineConfig, loadEnv } from 'vite'
import vue from '@vitejs/plugin-vue'

export default defineConfig(({ mode }) => {
  // eslint-disable-next-line no-undef
  const env = loadEnv(mode, process.cwd(), '')
  // loadEnv 只读 .env；Compose 注入的变量在 process.env。再备一条 RUNNING_IN_DOCKER，避免个别环境下 VITE_* 未传入时误用 127.0.0.1
  // eslint-disable-next-line no-undef
  const viteApiUrl =
    process.env.VITE_API_URL ||
    env.VITE_API_URL ||
    (process.env.RUNNING_IN_DOCKER === 'true' ? 'http://api:5050' : '') ||
    'http://127.0.0.1:5050'
  return {
    plugins: [vue()],
    resolve: {
      alias: {
        '@': fileURLToPath(new URL('./src', import.meta.url))
      }
    },
    server: {
      proxy: {
        '^/api': {
          target: viteApiUrl,
          changeOrigin: true
        }
      },
      watch: {
        usePolling: true,
        ignored: ['**/node_modules/**', '**/dist/**'],
      },
      host: '0.0.0.0',
    }
  }
})

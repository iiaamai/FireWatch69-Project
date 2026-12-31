import react from '@vitejs/plugin-react'
import tailwindcss from '@tailwindcss/vite'
import { defineConfig, loadEnv } from 'vite'
import process from 'node:process'

// https://vite.dev/config/
export default defineConfig(({ mode }) => {
  const env = loadEnv(mode, process.cwd(), 'VITE_')
  const config = {
    apiKey: env.VITE_FIREBASE_API_KEY || '',
    authDomain: env.VITE_FIREBASE_AUTH_DOMAIN || '',
    projectId: env.VITE_FIREBASE_PROJECT_ID || '',
    appId: env.VITE_FIREBASE_APP_ID || '',
    messagingSenderId: env.VITE_FIREBASE_MESSAGING_SENDER_ID || '',
  }
  const source = `self.FIREWATCH_FIREBASE_CONFIG = ${JSON.stringify(config)};`
  const firebaseConfigPlugin = {
    name: 'firewatch-public-firebase-config',
    configureServer(server) {
      server.middlewares.use('/firebase-config.js', (_request, response) => {
        response.setHeader('Content-Type', 'application/javascript')
        response.end(source)
      })
    },
    generateBundle() {
      this.emitFile({ type: 'asset', fileName: 'firebase-config.js', source })
    },
  }
  return { plugins: [react(), tailwindcss(), firebaseConfigPlugin] }
})

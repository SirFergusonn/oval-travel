import { StrictMode } from 'react'
import { createRoot } from 'react-dom/client'
import { QueryClientProvider } from '@tanstack/react-query'
import {
  createBrowserRouter,
  RouterProvider,
} from 'react-router-dom'
import { Toaster } from 'sonner'
import { queryClient } from './lib/query-client'
import App from './App'
import { ErrorBoundary, ErrorFallback } from './components/shared/ErrorBoundary'
import '@fontsource-variable/plus-jakarta-sans'
import './index.css'

try {
  const theme = localStorage.getItem('oval-travel-theme')
  document.documentElement.dataset.theme =
    theme === 'light' ? 'light' : 'dark'
} catch {
  document.documentElement.dataset.theme = 'dark'
}

const router = createBrowserRouter([
  {
    path: '*',
    element: <App />,
    errorElement: <ErrorFallback />,
  },
])

createRoot(document.getElementById('root')!).render(
  <StrictMode>
    <ErrorBoundary>
      <QueryClientProvider client={queryClient}>
        <RouterProvider router={router} />
        <Toaster position="top-right" richColors />
      </QueryClientProvider>
    </ErrorBoundary>
  </StrictMode>,
)

// Registro de la PWA únicamente en producción.
if (import.meta.env.PROD && 'serviceWorker' in navigator) {
  window.addEventListener('load', () => {
    void navigator.serviceWorker.register('/sw.js').catch(() => {
      // La aplicación web sigue funcionando sin service worker.
    })
  })
}

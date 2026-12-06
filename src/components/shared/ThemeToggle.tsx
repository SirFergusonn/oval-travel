import { useState } from 'react'
import { Sun, Moon } from 'lucide-react'

export function ThemeToggle() {
  const [theme, setTheme] = useState(
    () => document.documentElement.dataset.theme || 'dark'
  )

  function toggle() {
    const next = theme === 'dark' ? 'light' : 'dark'
    document.documentElement.dataset.theme = next
    localStorage.setItem('oval-travel-theme', next)
    setTheme(next)
  }

  return (
    <button
      type="button"
      onClick={toggle}
      className="min-w-11 min-h-11 shrink-0 flex items-center justify-center rounded-xl hover:bg-white/10"
      aria-label={theme === 'dark' ? 'Activar tema claro' : 'Activar tema oscuro'}
      title="Cambiar tema"
    >
      {theme === 'dark' ? <Sun size={19} /> : <Moon size={19} />}
    </button>
  )
}

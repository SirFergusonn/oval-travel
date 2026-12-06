import { ChevronLeft, ChevronRight } from 'lucide-react'
import { Button } from './Button'

export function Pagination({
  page,
  total,
  pageSize,
  onChange,
}: {
  page: number
  total: number
  pageSize: number
  onChange: (page: number) => void
}) {
  const pages = Math.max(1, Math.ceil(total / pageSize))

  if (pages === 1 && page === 0) return null

  return (
    <div className="flex flex-wrap items-center justify-between gap-3">
      <span className="ot-muted text-xs">
        {total} {total === 1 ? 'registro' : 'registros'} · Página {page + 1} de {pages}
      </span>
      <div className="flex gap-2">
        <Button
          disabled={page === 0}
          onClick={() => onChange(page - 1)}
          aria-label="Página anterior"
        >
          <ChevronLeft size={16} />
        </Button>
        <Button
          disabled={page + 1 >= pages}
          onClick={() => onChange(page + 1)}
          aria-label="Página siguiente"
        >
          <ChevronRight size={16} />
        </Button>
      </div>
    </div>
  )
}

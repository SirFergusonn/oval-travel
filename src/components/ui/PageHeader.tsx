import type { ReactNode } from 'react'

export function PageHeader({
  section,
  title,
  description,
  actions,
}: {
  section: string
  title: string
  description?: string
  actions?: ReactNode
}) {
  return (
    <header className="flex flex-wrap items-center justify-between gap-4 mb-6">
      <div className="min-w-0">
        <div className="ot-kicker mb-2">{section}</div>
        <h1>{title}</h1>
        {description && (
          <p className="ot-muted mt-1">{description}</p>
        )}
      </div>
      {actions && (
        <div className="flex flex-wrap items-center gap-2">
          {actions}
        </div>
      )}
    </header>
  )
}

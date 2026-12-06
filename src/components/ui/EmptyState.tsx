import type { ReactNode } from 'react'
import { Inbox } from 'lucide-react'

export function EmptyState({
  title,
  description,
  action,
}: {
  title: string
  description: string
  action?: ReactNode
}) {
  return (
    <div className="ot-card flex flex-col items-center text-center gap-2 py-6 sm:py-8">
      <div
        className="p-3 rounded-xl"
        style={{
          background: 'var(--accent-soft)',
          color: 'var(--accent)',
        }}
      >
        <Inbox size={22} />
      </div>
      <h3>{title}</h3>
      <p className="ot-muted max-w-sm">{description}</p>
      {action}
    </div>
  )
}

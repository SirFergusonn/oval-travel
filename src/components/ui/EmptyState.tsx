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
    <div className="ot-card flex flex-col items-center text-center gap-3 py-12">
      <div
        className="p-4 rounded-full"
        style={{
          background: 'var(--accent-soft)',
          color: 'var(--accent)',
        }}
      >
        <Inbox size={26} />
      </div>
      <h3>{title}</h3>
      <p className="ot-muted max-w-sm">{description}</p>
      {action}
    </div>
  )
}

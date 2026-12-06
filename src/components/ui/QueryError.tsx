import { Button } from './Button'

export function QueryError({
  message = 'No fue posible consultar la información.',
  retry,
}: {
  message?: string
  retry: () => void
}) {
  return (
    <div
      className="ot-error flex flex-wrap items-center justify-between gap-3"
      role="alert"
    >
      <span>{message}</span>
      <Button onClick={retry}>Reintentar</Button>
    </div>
  )
}

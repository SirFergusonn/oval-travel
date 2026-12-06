import { useQuery } from '@tanstack/react-query'
import { Link, useParams } from 'react-router-dom'
import { travelService } from '../../services/travel.service'
import { QueryError } from '../../components/ui/QueryError'
import { NewRequestPage } from './NewRequestPage'
import { restoreRequest } from './restore-request'
import type { CorporateUser } from '../auth/auth.types'

export function EditRequestPage({
  user,
}: {
  user: CorporateUser
}) {
  const { id = '' } = useParams()

  const query = useQuery({
    queryKey: ['request-edit', user.usuario_id, id],
    queryFn: async () => {
      const data = await travelService.detalle(id)
      return restoreRequest(data)
    },
    enabled: !!id,
    staleTime: 0,
    refetchOnWindowFocus: false,
    refetchOnReconnect: false,
  })

  if (query.isPending) {
    return (
      <div className="ot-card ot-muted">
        Recuperando solicitud...
      </div>
    )
  }

  if (query.isError || !query.data) {
    return (
      <div className="space-y-4">
        <Link to="/viajes" className="ot-link">
          Volver a Mis viajes
        </Link>
        <QueryError retry={() => void query.refetch()} />
      </div>
    )
  }

  return (
    <NewRequestPage
      key={id}
      user={user}
      initialRequest={query.data}
    />
  )
}

import { useState } from 'react'
import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query'
import { UserRound, Plane, Luggage, Save } from 'lucide-react'
import { toast } from 'sonner'
import { PageHeader } from '../../components/ui/PageHeader'
import { Field } from '../../components/ui/Field'
import { Button } from '../../components/ui/Button'
import { QueryError } from '../../components/ui/QueryError'
import { profileService } from '../../services/profile.service'
import type { PreferenciasInput } from '../../services/profile.service'
import type { CorporateUser } from '../auth/auth.types'
import { record, text, errorMessage } from '../viajes/trip-detail'
import type { JsonRecord } from '../viajes/trip-detail'

function ProfileForm({
  user,
  profile,
}: {
  user: CorporateUser
  profile: JsonRecord
}) {
  const queryClient = useQueryClient()

  const [form, setForm] = useState<PreferenciasInput>({
    p_celular: text(profile.celular),
    p_programa_1: text(profile.programa_frecuente_1),
    p_numero_1: text(profile.numero_frecuente_1),
    p_programa_2: text(profile.programa_frecuente_2),
    p_numero_2: text(profile.numero_frecuente_2),
    p_asiento: text(profile.preferencia_asiento),
    p_aerolinea: text(profile.aerolinea_preferida),
    p_hotel: text(profile.hotel_preferido),
    p_preferencias: text(profile.preferencias_adicionales),
    p_mochila: profile.equipaje_mochila === true,
    p_equipaje_10kg: profile.equipaje_10kg === true,
    p_equipaje_15kg: profile.equipaje_15kg === true,
    p_equipaje_23kg: profile.equipaje_23kg === true,
  })

  function update<K extends keyof PreferenciasInput>(
    key: K,
    value: PreferenciasInput[K],
  ) {
    setForm(old => ({ ...old, [key]: value }))
  }

  const save = useMutation({
    mutationFn: () => profileService.actualizar(form),
    onSuccess: async () => {
      await queryClient.invalidateQueries({
        queryKey: ['my-profile', user.usuario_id],
      })
      toast.success('Preferencias actualizadas.')
    },
    onError: error => toast.error(errorMessage(error)),
  })

  return (
    <form
      className="space-y-5"
      onSubmit={e => {
        e.preventDefault()
        if (!save.isPending) save.mutate()
      }}
    >
      <fieldset disabled={save.isPending} className="space-y-5">
        <section className="ot-card space-y-4">
          <div className="flex items-center gap-2">
            <UserRound size={20} />
            <h2>Información personal</h2>
          </div>

          <div className="grid sm:grid-cols-2 gap-4">
            <Field label="Nombre" value={user.nombre} readOnly />
            <Field label="Correo corporativo" value={user.correo} readOnly />
            <Field
              label="Celular"
              type="tel"
              value={form.p_celular}
              onChange={e => update('p_celular', e.target.value)}
            />
          </div>

          <p className="ot-muted text-xs">
            Los datos corporativos son administrados por Oval.
          </p>
        </section>

        <section className="ot-card space-y-4">
          <div className="flex items-center gap-2">
            <Plane size={20} />
            <h2>Preferencias de viaje</h2>
          </div>

          <div className="grid sm:grid-cols-2 gap-4">
            <label className="block space-y-1">
              <span>Preferencia de asiento</span>
              <select
                className="ot-input"
                value={form.p_asiento}
                onChange={e => update('p_asiento', e.target.value)}
              >
                <option value="">Sin preferencia</option>
                <option value="ventana">Ventana</option>
                <option value="pasillo">Pasillo</option>
                <option value="indiferente">Indiferente</option>
              </select>
            </label>

            <Field
              label="Aerolínea preferida"
              value={form.p_aerolinea}
              onChange={e => update('p_aerolinea', e.target.value)}
            />

            <Field
              label="Hotel preferido"
              value={form.p_hotel}
              onChange={e => update('p_hotel', e.target.value)}
            />
          </div>

          <label className="block space-y-1">
            <span>Otras preferencias</span>
            <textarea
              className="ot-input min-h-24"
              value={form.p_preferencias}
              onChange={e => update('p_preferencias', e.target.value)}
            />
          </label>
        </section>

        <section className="ot-card space-y-4">
          <div className="flex items-center gap-2">
            <Luggage size={20} />
            <h2>Equipaje habitual</h2>
          </div>

          <p className="ot-muted text-sm">
            Selecciona el equipaje que utilizas normalmente.
            Podrás modificarlo en cada solicitud.
          </p>

          <div className="grid grid-cols-2 lg:grid-cols-4 gap-3">
            {([
              ['p_mochila', 'Mochila'],
              ['p_equipaje_10kg', 'Cabina · 10 kg'],
              ['p_equipaje_15kg', 'Bodega · 15 kg'],
              ['p_equipaje_23kg', 'Bodega · 23 kg'],
            ] as const).map(([key, label]) => (
              <label
                key={key}
                className="rounded-lg border p-4 flex items-center gap-3 cursor-pointer"
                style={{
                  borderColor: form[key]
                    ? 'var(--accent)'
                    : 'var(--line)',
                  background: form[key]
                    ? 'var(--accent-soft)'
                    : 'var(--sunk)',
                }}
              >
                <input
                  type="checkbox"
                  checked={form[key]}
                  onChange={e => update(key, e.target.checked)}
                />
                <span>{label}</span>
              </label>
            ))}
          </div>
        </section>

        <section className="ot-card space-y-4">
          <h2>Programas de viajero frecuente</h2>

          <div className="grid sm:grid-cols-2 gap-4">
            <Field
              label="Programa 1"
              value={form.p_programa_1}
              onChange={e => update('p_programa_1', e.target.value)}
            />
            <Field
              label="Número de afiliación"
              value={form.p_numero_1}
              onChange={e => update('p_numero_1', e.target.value)}
            />
            <Field
              label="Programa 2"
              value={form.p_programa_2}
              onChange={e => update('p_programa_2', e.target.value)}
            />
            <Field
              label="Número de afiliación"
              value={form.p_numero_2}
              onChange={e => update('p_numero_2', e.target.value)}
            />
          </div>
        </section>
      </fieldset>

      <div className="flex justify-end">
        <Button
          type="submit"
          variant="primary"
          loading={save.isPending}
        >
          <Save size={17} />
          Guardar preferencias
        </Button>
      </div>
    </form>
  )
}

export function ProfilePage({
  user,
}: {
  user: CorporateUser
}) {
  const query = useQuery({
    queryKey: ['my-profile', user.usuario_id],
    queryFn: () => profileService.obtener(),
    refetchOnWindowFocus: false,
  })

  return (
    <div className="max-w-5xl mx-auto space-y-5">
      <PageHeader
        section="Espacio personal"
        title="Mi perfil"
        description="Administra tus datos de contacto y preferencias de viaje."
      />

      {query.isPending && (
        <div className="ot-card ot-muted">Cargando perfil...</div>
      )}

      {query.isError && (
        <QueryError retry={() => void query.refetch()} />
      )}

      {query.isSuccess && query.data && (
        <ProfileForm
          key={user.usuario_id}
          user={user}
          profile={record(query.data)}
        />
      )}
    </div>
  )
}

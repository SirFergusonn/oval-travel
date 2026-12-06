BEGIN;

-- Modalidad general de movilidad.
-- NULL conserva el estado de solicitudes históricas.

ALTER TABLE public.solicitudes
ADD COLUMN IF NOT EXISTS modalidad_movilidad TEXT;

ALTER TABLE public.solicitudes
ADD CONSTRAINT solicitudes_modalidad_movilidad_check
CHECK (
    modalidad_movilidad IN (
        'autogestionada',
        'conductor',
        'mixta'
    )
);

COMMENT ON COLUMN public.solicitudes.modalidad_movilidad IS
'Preferencia general de movilidad terrestre de la solicitud.';

-- Permitir recorridos con conductor que no involucren
-- un aeropuerto, conservando las opciones existentes.

ALTER TABLE public.servicios
DROP CONSTRAINT servicios_sentido_traslado_check;

ALTER TABLE public.servicios
ADD CONSTRAINT servicios_sentido_traslado_check
CHECK (
    sentido_traslado IN (
        'hacia_aeropuerto',
        'desde_aeropuerto',
        'otro_recorrido'
    )
);

COMMIT;

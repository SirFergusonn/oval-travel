BEGIN;

-- OVAL TRAVEL
-- 21B_consistencia_funcional.sql

-- =========================================
-- 1. VERIFICAR MIGRACION 21A
-- =========================================

DO $$
BEGIN

    IF strpos(
        pg_get_functiondef(
            'private.guardar_itinerario_base(uuid,bigint,jsonb,jsonb)'::regprocedure
        ),
        '(v_asignacion->>''equipaje_23kg'')::BOOLEAN'
    ) = 0 THEN

        RAISE EXCEPTION
            'Ejecuta primero la migracion 21A';

    END IF;

END;
$$;

-- =========================================
-- 2. HABILITAR REUTILIZACION DEL MOTOR
-- =========================================

DO $$
DECLARE

    v_definicion TEXT;

    v_original TEXT :=
        $fragmento$IF v_solicitud.estado <> 'borrador' THEN
        RAISE EXCEPTION
            'Esta operacion requiere un borrador';
    END IF;$fragmento$;

    v_reemplazo TEXT :=
        $fragmento$IF v_solicitud.estado NOT IN (
        'borrador',
        'pendiente'
    ) THEN
        RAISE EXCEPTION
            'La solicitud no admite edicion';
    END IF;$fragmento$;

BEGIN

    SELECT pg_get_functiondef(
        'private.guardar_itinerario_base(uuid,bigint,jsonb,jsonb)'::regprocedure
    )
    INTO v_definicion;

    IF strpos(
        v_definicion,
        v_reemplazo
    ) > 0 THEN
        RETURN;
    END IF;

    IF (
        length(v_definicion) -
        length(
            replace(
                v_definicion,
                v_original,
                ''
            )
        )
    ) <> length(v_original) THEN

        RAISE EXCEPTION
            'Definicion del motor no compatible';

    END IF;

    EXECUTE replace(
        v_definicion,
        v_original,
        v_reemplazo
    );

END;
$$;

REVOKE ALL ON FUNCTION
private.guardar_itinerario_base(
    UUID,
    BIGINT,
    JSONB,
    JSONB
)
FROM PUBLIC, anon, authenticated;

-- =========================================
-- 3. VALIDACION TEMPORAL DE SERVICIOS
-- =========================================

CREATE OR REPLACE FUNCTION
private.validar_temporalidad_servicio()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
DECLARE

    v_inicio TIMESTAMPTZ;

    v_fin TIMESTAMPTZ;

BEGIN

    IF NEW.cancelado THEN
        RETURN NEW;
    END IF;

    IF (
        NEW.fecha_inicio IS NOT NULL
        AND NOT isfinite(NEW.fecha_inicio)
    )
    OR (
        NEW.fecha_fin IS NOT NULL
        AND NOT isfinite(NEW.fecha_fin)
    ) THEN

        RAISE EXCEPTION
            'Las fechas deben ser validas y finitas';

    END IF;

    IF NEW.zona_horaria_inicio IS NOT NULL
       AND NOT EXISTS (

           SELECT 1
           FROM pg_catalog.pg_timezone_names
           WHERE name = NEW.zona_horaria_inicio

       )
    THEN

        RAISE EXCEPTION
            'Zona horaria de inicio invalida';

    END IF;

    IF NEW.zona_horaria_fin IS NOT NULL
       AND NOT EXISTS (

           SELECT 1
           FROM pg_catalog.pg_timezone_names
           WHERE name = NEW.zona_horaria_fin

       )
    THEN

        RAISE EXCEPTION
            'Zona horaria de finalizacion invalida';

    END IF;

    IF NEW.tipo = 'hotel'

       AND NEW.fecha_inicio IS NOT NULL

       AND NEW.fecha_fin IS NOT NULL

       AND NEW.fecha_fin <= NEW.fecha_inicio

    THEN

        RAISE EXCEPTION
            'El check-out debe ser posterior al check-in';

    END IF;

    -- Comparar vuelos mediante instantes
    -- absolutos cuando exista informacion
    -- temporal completa.

    IF NEW.tipo = 'vuelo'

       AND NEW.fecha_inicio IS NOT NULL

       AND NEW.fecha_fin IS NOT NULL

       AND NEW.hora_inicio IS NOT NULL

       AND NEW.hora_fin IS NOT NULL

       AND NEW.zona_horaria_inicio IS NOT NULL

       AND NEW.zona_horaria_fin IS NOT NULL

    THEN

        v_inicio := (

            NEW.fecha_inicio +
            NEW.hora_inicio

        ) AT TIME ZONE
            NEW.zona_horaria_inicio;

        v_fin := (

            NEW.fecha_fin +
            NEW.hora_fin

        ) AT TIME ZONE
            NEW.zona_horaria_fin;

        IF v_fin <= v_inicio THEN

            RAISE EXCEPTION
                'La llegada debe ser posterior a la salida';

        END IF;

    END IF;

    RETURN NEW;

END;
$$;

DROP TRIGGER IF EXISTS
oval_validar_temporalidad_servicio
ON public.servicios;

CREATE TRIGGER
oval_validar_temporalidad_servicio

BEFORE INSERT OR UPDATE
ON public.servicios

FOR EACH ROW

EXECUTE FUNCTION
private.validar_temporalidad_servicio();

-- =========================================
-- 4. EDICION INTEGRAL DE SOLICITUD
-- =========================================

CREATE OR REPLACE FUNCTION
public.editar_solicitud_pendiente(

    p_solicitud_id UUID,

    p_version BIGINT,

    p_proyecto_id UUID,

    p_tipo_itinerario public.tipo_itinerario,

    p_comentarios TEXT,

    p_viajeros JSONB,

    p_servicios JSONB

)
RETURNS public.solicitudes
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE

    v_solicitud public.solicitudes%ROWTYPE;

    v_version_anterior BIGINT;

BEGIN

    -- Bloqueo y control de concurrencia.

    v_solicitud :=
        private.exigir_solicitud_editable(

            p_solicitud_id,

            p_version

        );

    IF v_solicitud.estado <> 'pendiente'
    THEN

        RAISE EXCEPTION
            'La solicitud no se encuentra pendiente';

    END IF;

    IF v_solicitud.gestion_iniciada_at
        IS NOT NULL
    THEN

        RAISE EXCEPTION
            'La gestion de la solicitud ya fue iniciada';

    END IF;

    IF EXISTS (

        SELECT 1
        FROM public.reservas
        WHERE solicitud_id = p_solicitud_id

    ) THEN

        RAISE EXCEPTION
            'La solicitud ya contiene reservas';

    END IF;

    IF p_proyecto_id IS NULL
       OR NOT EXISTS (

           SELECT 1
           FROM public.proyectos
           WHERE id = p_proyecto_id
             AND activo

       )
    THEN

        RAISE EXCEPTION
            'Selecciona un proyecto activo';

    END IF;

    IF p_tipo_itinerario IS NULL THEN

        RAISE EXCEPTION
            'Selecciona el tipo de itinerario';

    END IF;

    IF length(
        COALESCE(p_comentarios, '')
    ) > 5000 THEN

        RAISE EXCEPTION
            'Los comentarios superan el limite permitido';

    END IF;

    IF jsonb_typeof(p_viajeros)
        IS DISTINCT FROM 'array'

       OR jsonb_typeof(p_servicios)
        IS DISTINCT FROM 'array'

    THEN

        RAISE EXCEPTION
            'Formato de itinerario invalido';

    END IF;

    IF pg_column_size(p_viajeros) +
       pg_column_size(p_servicios) > 2097152

    THEN

        RAISE EXCEPTION
            'El itinerario supera el tamano permitido';

    END IF;

    v_version_anterior :=
        v_solicitud.version;

    -- Actualizar datos generales.

    UPDATE public.solicitudes
    SET

        proyecto_id = p_proyecto_id,

        tipo_itinerario = p_tipo_itinerario,

        comentarios = NULLIF(
            trim(p_comentarios),
            ''
        )

    WHERE id = p_solicitud_id

    RETURNING * INTO v_solicitud;

    -- Reutilizar el motor de itinerarios.

    v_solicitud :=
        private.guardar_itinerario_base(

            p_solicitud_id,

            v_solicitud.version,

            p_viajeros,

            p_servicios

        );

    -- Validacion integral.
    -- Si falla, toda la operacion se revierte.

    PERFORM private.validar_solicitud(
        p_solicitud_id
    );

    -- Registrar trazabilidad.

    PERFORM private.registrar_evento(

        p_solicitud_id,

        'edicion',

        'Solicitud actualizada antes del inicio de gestion',

        'pendiente',

        'pendiente',

        FALSE,

        jsonb_build_object(
            'version',
            v_version_anterior
        ),

        jsonb_build_object(
            'version',
            v_solicitud.version
        )

    );

    -- Notificar al equipo gestor.

    PERFORM private.notificar_gestores(

        p_solicitud_id,

        'solicitud_modificada',

        'Solicitud de viaje modificada',

        'Una solicitud pendiente fue actualizada por su solicitante.',

        'edicion:' ||
        p_solicitud_id::TEXT ||
        ':' ||
        v_solicitud.version::TEXT

    );

    RETURN v_solicitud;

END;
$$;

-- =========================================
-- 5. PERMISOS
-- =========================================

REVOKE ALL ON FUNCTION
private.validar_temporalidad_servicio()
FROM PUBLIC, anon, authenticated;

REVOKE ALL ON FUNCTION
public.editar_solicitud_pendiente(

    UUID,

    BIGINT,

    UUID,

    public.tipo_itinerario,

    TEXT,

    JSONB,

    JSONB

)
FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION
public.editar_solicitud_pendiente(

    UUID,

    BIGINT,

    UUID,

    public.tipo_itinerario,

    TEXT,

    JSONB,

    JSONB

)
TO authenticated;

COMMIT;
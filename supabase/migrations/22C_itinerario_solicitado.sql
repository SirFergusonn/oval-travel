BEGIN;

-- OVAL TRAVEL
-- 22C - Conservacion del itinerario solicitado.

-- =========================================
-- 1. ALMACENAMIENTO PRIVADO
-- =========================================

CREATE TABLE private.itinerarios_solicitados (

    solicitud_id UUID PRIMARY KEY
        REFERENCES public.solicitudes(id)
        ON DELETE CASCADE,

    proyecto_id UUID,

    tipo_itinerario public.tipo_itinerario,

    version BIGINT NOT NULL,

    viajeros JSONB NOT NULL,

    servicios JSONB NOT NULL,

    asignaciones JSONB NOT NULL,

    capturado_at TIMESTAMPTZ NOT NULL
        DEFAULT now(),

    CONSTRAINT itinerario_viajeros_array
        CHECK (jsonb_typeof(viajeros) = 'array'),

    CONSTRAINT itinerario_servicios_array
        CHECK (jsonb_typeof(servicios) = 'array'),

    CONSTRAINT itinerario_asignaciones_array
        CHECK (jsonb_typeof(asignaciones) = 'array')

);

ALTER TABLE private.itinerarios_solicitados
ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE
    private.itinerarios_solicitados
FROM PUBLIC, anon, authenticated;

-- =========================================
-- 2. CAPTURAR ITINERARIO SOLICITADO
-- =========================================

CREATE OR REPLACE FUNCTION
private.capturar_itinerario_solicitado(
    p_solicitud_id UUID
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$

DECLARE

    v_solicitud public.solicitudes%ROWTYPE;

    v_viajeros JSONB;

    v_servicios JSONB;

    v_asignaciones JSONB;

BEGIN

    SELECT *
    INTO v_solicitud
    FROM public.solicitudes
    WHERE id = p_solicitud_id
    FOR UPDATE;

    IF NOT FOUND THEN

        RAISE EXCEPTION
            'Solicitud no encontrada';

    END IF;

    IF v_solicitud.estado <> 'pendiente'

        OR v_solicitud.gestion_iniciada_at
            IS NOT NULL

        OR EXISTS (
            SELECT 1
            FROM public.reservas
            WHERE solicitud_id = p_solicitud_id
        )

    THEN

        RAISE EXCEPTION
            'El itinerario solicitado no puede actualizarse durante la gestion';

    END IF;

    SELECT COALESCE(
        jsonb_agg(
            to_jsonb(sv)
            ORDER BY sv.id
        ),
        '[]'::JSONB
    )
    INTO v_viajeros
    FROM public.solicitud_viajeros sv
    WHERE sv.solicitud_id = p_solicitud_id;

    SELECT COALESCE(
        jsonb_agg(
            to_jsonb(se)
            ORDER BY se.orden, se.id
        ),
        '[]'::JSONB
    )
    INTO v_servicios
    FROM public.servicios se
    WHERE se.solicitud_id = p_solicitud_id
      AND NOT se.cancelado;

    SELECT COALESCE(
        jsonb_agg(
            to_jsonb(sev) - 'asiento_asignado'
            ORDER BY sev.id
        ),
        '[]'::JSONB
    )
    INTO v_asignaciones
    FROM public.servicio_viajeros sev
    JOIN public.servicios se
      ON se.id = sev.servicio_id
    WHERE sev.solicitud_id = p_solicitud_id
      AND se.solicitud_id = p_solicitud_id
      AND NOT se.cancelado;

    INSERT INTO private.itinerarios_solicitados (

        solicitud_id,
        proyecto_id,
        tipo_itinerario,
        version,
        viajeros,
        servicios,
        asignaciones,
        capturado_at

    )

    VALUES (

        p_solicitud_id,
        v_solicitud.proyecto_id,
        v_solicitud.tipo_itinerario,
        v_solicitud.version,
        v_viajeros,
        v_servicios,
        v_asignaciones,
        now()

    )

    ON CONFLICT (solicitud_id)

    DO UPDATE SET

        proyecto_id = EXCLUDED.proyecto_id,

        tipo_itinerario = EXCLUDED.tipo_itinerario,

        version = EXCLUDED.version,

        viajeros = EXCLUDED.viajeros,

        servicios = EXCLUDED.servicios,

        asignaciones = EXCLUDED.asignaciones,

        capturado_at = EXCLUDED.capturado_at;

END;

$function$;

REVOKE ALL ON FUNCTION
    private.capturar_itinerario_solicitado(UUID)
FROM PUBLIC, anon, authenticated;

-- =========================================
-- 3. INTEGRACION CON ENVIO DE SOLICITUDES
-- =========================================

DO $$
DECLARE

    v_original TEXT;

    v_nueva TEXT;

    v_fragmento TEXT :=
        'RETURNING * INTO v_solicitud;';

BEGIN

    SELECT pg_get_functiondef(
        'public.enviar_solicitud(uuid,bigint)'
        ::regprocedure
    )
    INTO v_original;

    IF (
        length(v_original)
        - length(
            replace(
                v_original,
                v_fragmento,
                ''
            )
        )
    ) / length(v_fragmento) <> 1

    THEN

        RAISE EXCEPTION
            '22C.01: Definicion de envio inesperada';

    END IF;

    v_nueva := replace(

        v_original,

        v_fragmento,

        v_fragmento || E'\n\n' ||

        '    PERFORM private.capturar_itinerario_solicitado(p_solicitud_id);'

    );

    EXECUTE v_nueva;

    RAISE NOTICE
        '22C.01 PASS: Captura al enviar';

END;
$$;

-- =========================================
-- 4. INTEGRACION CON EDICION PENDIENTE
-- =========================================

DO $$
DECLARE

    v_original TEXT;

    v_nueva TEXT;

    v_patron TEXT;

    v_coincidencias INTEGER;

BEGIN

    SELECT pg_get_functiondef(

        'public.editar_solicitud_pendiente(uuid,bigint,uuid,public.tipo_itinerario,text,jsonb,jsonb)'

        ::regprocedure

    )
    INTO v_original;

    v_patron :=
        'PERFORM private\.validar_solicitud\([[:space:]]*p_solicitud_id[[:space:]]*\);';

    SELECT count(*)
    INTO v_coincidencias
    FROM regexp_matches(
        v_original,
        v_patron,
        'g'
    );

    IF v_coincidencias <> 1 THEN

        RAISE EXCEPTION
            '22C.02: Definicion de edicion inesperada';

    END IF;

    v_nueva := regexp_replace(

        v_original,

        v_patron,

        $patch$
PERFORM private.validar_solicitud(
    p_solicitud_id
);

PERFORM private.capturar_itinerario_solicitado(
    p_solicitud_id
);
$patch$

    );

    EXECUTE v_nueva;

    RAISE NOTICE
        '22C.02 PASS: Captura al editar';

END;
$$;

-- =========================================
-- 5. DUPLICACION DESDE ITINERARIO SOLICITADO
-- =========================================

CREATE OR REPLACE FUNCTION
public.duplicar_solicitud(

    p_solicitud_origen UUID,

    p_clave_creacion UUID

)
RETURNS public.solicitudes
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$

DECLARE

    v_origen public.solicitudes%ROWTYPE;

    v_nueva public.solicitudes%ROWTYPE;

    v_snapshot
        private.itinerarios_solicitados%ROWTYPE;

    v_servicio public.servicios%ROWTYPE;

    v_servicio_anterior UUID;

    v_viajeros JSONB;

    v_servicios JSONB;

    v_asignaciones JSONB;

    v_proyecto UUID;

    v_tipo public.tipo_itinerario;

BEGIN

    PERFORM private.exigir_usuario_activo();

    IF p_clave_creacion IS NULL THEN

        RAISE EXCEPTION
            'Se requiere una clave de creacion';

    END IF;

    SELECT *
    INTO v_origen
    FROM public.solicitudes
    WHERE id = p_solicitud_origen
      AND solicitante_id = auth.uid()
    FOR UPDATE;

    IF NOT FOUND THEN

        RAISE EXCEPTION
            'Solicitud no disponible para duplicar'
            USING ERRCODE = '42501';

    END IF;

    -- Reintento idempotente.

    SELECT *
    INTO v_nueva
    FROM public.solicitudes
    WHERE solicitante_id = auth.uid()
      AND clave_creacion = p_clave_creacion;

    IF FOUND THEN

        RETURN v_nueva;

    END IF;

    -- Recuperar itinerario solicitado.

    SELECT *
    INTO v_snapshot
    FROM private.itinerarios_solicitados
    WHERE solicitud_id = v_origen.id;

    IF FOUND THEN

        v_viajeros := v_snapshot.viajeros;

        v_servicios := v_snapshot.servicios;

        v_asignaciones := v_snapshot.asignaciones;

        v_proyecto := v_snapshot.proyecto_id;

        v_tipo := v_snapshot.tipo_itinerario;

    ELSE

        -- Borradores y solicitudes canceladas
        -- antes del envio: utilizar datos actuales.
        --
        -- Una solicitud enviada sin snapshot no
        -- puede garantizar el itinerario original.

        IF v_origen.enviada_at IS NOT NULL THEN

            RAISE EXCEPTION
                'No existe una copia del itinerario originalmente solicitado';

        END IF;

        v_proyecto := v_origen.proyecto_id;

        v_tipo := v_origen.tipo_itinerario;

        SELECT COALESCE(
            jsonb_agg(to_jsonb(sv)),
            '[]'::JSONB
        )
        INTO v_viajeros
        FROM public.solicitud_viajeros sv
        WHERE sv.solicitud_id = v_origen.id;

        SELECT COALESCE(
            jsonb_agg(to_jsonb(se)),
            '[]'::JSONB
        )
        INTO v_servicios
        FROM public.servicios se
        WHERE se.solicitud_id = v_origen.id
          AND NOT se.cancelado;

        SELECT COALESCE(
            jsonb_agg(to_jsonb(sev)),
            '[]'::JSONB
        )
        INTO v_asignaciones
        FROM public.servicio_viajeros sev
        WHERE sev.solicitud_id = v_origen.id;

    END IF;

    -- Crear nuevo borrador.

    INSERT INTO public.solicitudes (

        solicitante_id,

        proyecto_id,

        tipo_itinerario,

        comentarios,

        duplicada_de,

        clave_creacion,

        estado

    )

    VALUES (

        auth.uid(),

        CASE WHEN EXISTS (

            SELECT 1
            FROM public.proyectos
            WHERE id = v_proyecto
              AND activo

        )

        THEN v_proyecto

        ELSE NULL END,

        v_tipo,

        NULL,

        v_origen.id,

        p_clave_creacion,

        'borrador'

    )

    ON CONFLICT (

        solicitante_id,

        clave_creacion

    )

    WHERE clave_creacion IS NOT NULL

    DO NOTHING

    RETURNING * INTO v_nueva;

    IF NOT FOUND THEN

        SELECT *
        INTO v_nueva
        FROM public.solicitudes
        WHERE solicitante_id = auth.uid()
          AND clave_creacion = p_clave_creacion;

        RETURN v_nueva;

    END IF;

    -- Copiar viajeros elegibles.

    INSERT INTO public.solicitud_viajeros (

        solicitud_id,

        empleado_id

    )

    SELECT DISTINCT

        v_nueva.id,

        sv.empleado_id

    FROM jsonb_populate_recordset(

        NULL::public.solicitud_viajeros,

        v_viajeros

    ) sv

    WHERE private.empleado_elegible(
        sv.empleado_id
    );

    -- Copiar servicios solicitados que
    -- tengan viajeros actualmente elegibles.

    FOR v_servicio IN

        SELECT se.*

        FROM jsonb_populate_recordset(

            NULL::public.servicios,

            v_servicios

        ) se

        WHERE NOT se.cancelado

          AND EXISTS (

              SELECT 1

              FROM jsonb_populate_recordset(

                  NULL::public.servicio_viajeros,

                  v_asignaciones

              ) sev

              JOIN jsonb_populate_recordset(

                  NULL::public.solicitud_viajeros,

                  v_viajeros

              ) sv

                ON sv.id =
                    sev.solicitud_viajero_id

              JOIN public.solicitud_viajeros nuevo

                ON nuevo.empleado_id =
                    sv.empleado_id

               AND nuevo.solicitud_id =
                    v_nueva.id

              WHERE sev.servicio_id = se.id

          )

        ORDER BY se.orden, se.id

    LOOP

        v_servicio_anterior := v_servicio.id;

        v_servicio.id := gen_random_uuid();

        v_servicio.solicitud_id := v_nueva.id;

        -- Obligar a revisar nuevas fechas.

        v_servicio.fecha_inicio := NULL;

        v_servicio.fecha_fin := NULL;

        v_servicio.hora_inicio := NULL;

        v_servicio.hora_fin := NULL;

        v_servicio.numero_vuelo := NULL;

        v_servicio.observaciones := NULL;

        v_servicio.cancelado := FALSE;

        v_servicio.cancelado_at := NULL;

        v_servicio.motivo_cancelacion := NULL;

        v_servicio.created_at := now();

        v_servicio.updated_at := now();

        INSERT INTO public.servicios

        SELECT (v_servicio).*;

        -- Restaurar preferencias individuales.

        INSERT INTO public.servicio_viajeros (

            solicitud_id,

            servicio_id,

            solicitud_viajero_id,

            equipaje_mochila,

            equipaje_10kg,

            equipaje_15kg,

            equipaje_23kg,

            preferencia_asiento

        )

        SELECT

            v_nueva.id,

            v_servicio.id,

            nuevo.id,

            sev.equipaje_mochila,

            sev.equipaje_10kg,

            sev.equipaje_15kg,

            sev.equipaje_23kg,

            sev.preferencia_asiento

        FROM jsonb_populate_recordset(

            NULL::public.servicio_viajeros,

            v_asignaciones

        ) sev

        JOIN jsonb_populate_recordset(

            NULL::public.solicitud_viajeros,

            v_viajeros

        ) anterior

          ON anterior.id =
              sev.solicitud_viajero_id

        JOIN public.solicitud_viajeros nuevo

          ON nuevo.empleado_id =
              anterior.empleado_id

         AND nuevo.solicitud_id =
              v_nueva.id

        WHERE sev.servicio_id =
            v_servicio_anterior;

    END LOOP;

    -- Registrar trazabilidad de duplicacion.

    PERFORM private.registrar_evento(

        v_nueva.id,

        'duplicacion',

        'Borrador creado desde itinerario solicitado',

        NULL,

        'borrador',

        FALSE,

        NULL,

        jsonb_build_object(

            'solicitud_origen_id',

            v_origen.id

        )

    );

    RETURN v_nueva;

END;

$function$;

REVOKE ALL ON FUNCTION
    public.duplicar_solicitud(UUID, UUID)
FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION
    public.duplicar_solicitud(UUID, UUID)
TO authenticated;

-- =========================================
-- 6. SOLICITUDES PENDIENTES PREEXISTENTES
-- =========================================

-- Solo recuperar solicitudes que no hayan
-- iniciado gestion ni tengan reservas.

DO $$
DECLARE

    v_solicitud RECORD;

BEGIN

    FOR v_solicitud IN

        SELECT s.id

        FROM public.solicitudes s

        WHERE s.estado = 'pendiente'

          AND s.gestion_iniciada_at IS NULL

          AND NOT EXISTS (

              SELECT 1

              FROM public.reservas r

              WHERE r.solicitud_id = s.id

          )

          AND NOT EXISTS (

              SELECT 1

              FROM private.itinerarios_solicitados i

              WHERE i.solicitud_id = s.id

          )

    LOOP

        PERFORM
            private.capturar_itinerario_solicitado(
                v_solicitud.id
            );

    END LOOP;

END;
$$;

-- =========================================
-- 7. VERIFICACIONES ESTRUCTURALES
-- =========================================

DO $$
DECLARE

    v_definicion TEXT;

BEGIN

    -- 22C.03: Tabla privada existente.

    IF to_regclass(
        'private.itinerarios_solicitados'
    ) IS NULL THEN

        RAISE EXCEPTION
            '22C.03 FAIL: Tabla inexistente';

    END IF;

    -- 22C.04: RLS habilitado.

    IF NOT EXISTS (

        SELECT 1

        FROM pg_class c

        JOIN pg_namespace n
          ON n.oid = c.relnamespace

        WHERE n.nspname = 'private'

          AND c.relname =
              'itinerarios_solicitados'

          AND c.relrowsecurity

    ) THEN

        RAISE EXCEPTION
            '22C.04 FAIL: RLS deshabilitado';

    END IF;

    -- 22C.05: Sin acceso directo autenticado.

    IF has_table_privilege(

        'authenticated',

        'private.itinerarios_solicitados',

        'SELECT, INSERT, UPDATE, DELETE'

    )

    OR has_any_column_privilege(

        'authenticated',

        'private.itinerarios_solicitados',

        'SELECT, INSERT, UPDATE'

    )

    THEN

        RAISE EXCEPTION
            '22C.05 FAIL: Snapshot expuesto';

    END IF;

    -- 22C.06: Sin acceso anonimo.

    IF has_table_privilege(

        'anon',

        'private.itinerarios_solicitados',

        'SELECT, INSERT, UPDATE, DELETE'

    )

    OR has_any_column_privilege(

        'anon',

        'private.itinerarios_solicitados',

        'SELECT, INSERT, UPDATE'

    )

    THEN

        RAISE EXCEPTION
            '22C.06 FAIL: Snapshot anonimo';

    END IF;

    -- 22C.07: Captura no ejecutable
    -- directamente por usuarios.

    IF has_function_privilege(

        'authenticated',

        'private.capturar_itinerario_solicitado(uuid)',

        'EXECUTE'

    )

    OR has_function_privilege(

        'anon',

        'private.capturar_itinerario_solicitado(uuid)',

        'EXECUTE'

    )

    THEN

        RAISE EXCEPTION
            '22C.07 FAIL: Captura expuesta';

    END IF;

    -- 22C.08: Integracion con envio.

    SELECT pg_get_functiondef(

        'public.enviar_solicitud(uuid,bigint)'
        ::regprocedure

    )
    INTO v_definicion;

    IF strpos(

        v_definicion,

        'private.capturar_itinerario_solicitado'

    ) = 0 THEN

        RAISE EXCEPTION
            '22C.08 FAIL: Envio sin captura';

    END IF;

    -- 22C.09: Integracion con edicion.

    SELECT pg_get_functiondef(

        'public.editar_solicitud_pendiente(uuid,bigint,uuid,public.tipo_itinerario,text,jsonb,jsonb)'

        ::regprocedure

    )
    INTO v_definicion;

    IF strpos(

        v_definicion,

        'private.capturar_itinerario_solicitado'

    ) = 0 THEN

        RAISE EXCEPTION
            '22C.09 FAIL: Edicion sin captura';

    END IF;

    -- 22C.10: Duplicacion desde snapshot.

    SELECT pg_get_functiondef(

        'public.duplicar_solicitud(uuid,uuid)'
        ::regprocedure

    )
    INTO v_definicion;

    IF strpos(

        v_definicion,

        'private.itinerarios_solicitados'

    ) = 0 THEN

        RAISE EXCEPTION
            '22C.10 FAIL: Duplicacion sin snapshot';

    END IF;

    -- 22C.11: RPC disponible autenticado.

    IF NOT has_function_privilege(

        'authenticated',

        'public.duplicar_solicitud(uuid,uuid)',

        'EXECUTE'

    ) THEN

        RAISE EXCEPTION
            '22C.11 FAIL: Duplicacion no disponible';

    END IF;

    -- 22C.12: RPC bloqueada para anonimos.

    IF has_function_privilege(

        'anon',

        'public.duplicar_solicitud(uuid,uuid)',

        'EXECUTE'

    ) THEN

        RAISE EXCEPTION
            '22C.12 FAIL: Duplicacion anonima';

    END IF;

    RAISE NOTICE
        '22C.03 a 22C.12 PASS';

END;
$$;

COMMIT;

-- =========================================
-- 8. RESULTADO FINAL
-- =========================================

SELECT

    '22C' AS migracion,

    'PASS' AS resultado,

    12 AS comprobaciones_superadas,

    'Conservacion del itinerario solicitado'
        AS descripcion;
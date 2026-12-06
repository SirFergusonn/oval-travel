BEGIN;

-- OVAL TRAVEL
-- 22A - Visibilidad y consistencia funcional.

-- =========================================
-- 1. DIRECCIONES PARA EL SOLICITANTE
-- =========================================

DO $$
DECLARE
    v_original TEXT;
    v_nueva TEXT;
    v_patron TEXT;
    v_reemplazo TEXT;
    v_coincidencias INTEGER;
BEGIN

    SELECT pg_get_functiondef(
        'private.detalle_servicios_visibles(uuid)'
        ::regprocedure
    )
    INTO v_original;

    v_patron :=
        'WHEN private\.es_gestor\(\)[[:space:]]+OR EXISTS \([[:space:]]+SELECT 1[[:space:]]+FROM public\.servicio_viajeros sv';

    SELECT count(*)
    INTO v_coincidencias
    FROM regexp_matches(
        v_original,
        v_patron,
        'g'
    );

    IF v_coincidencias <> 2 THEN
        RAISE EXCEPTION
            '22A.01: Se esperaban 2 coincidencias, encontradas %',
            v_coincidencias;
    END IF;

    v_reemplazo := $patch$
WHEN private.es_gestor()

OR EXISTS (
    SELECT 1
    FROM public.solicitudes sol
    WHERE sol.id = se.solicitud_id
      AND sol.solicitante_id = auth.uid()
)

OR EXISTS (
    SELECT 1
    FROM public.servicio_viajeros sv
$patch$;

    v_nueva := regexp_replace(
        v_original,
        v_patron,
        v_reemplazo,
        'g'
    );

    IF v_nueva = v_original THEN
        RAISE EXCEPTION
            '22A.01: No se aplico la correccion';
    END IF;

    EXECUTE v_nueva;

    RAISE NOTICE
        '22A.01 PASS: Direcciones visibles para solicitante';

END;
$$;

-- =========================================
-- 2. INFORMACION OPERATIVA DE TRASLADOS
-- =========================================

DO $$
DECLARE
    v_original TEXT;
    v_nueva TEXT;
    v_patron TEXT;
    v_reemplazo TEXT;
    v_coincidencias INTEGER;
BEGIN

    SELECT pg_get_functiondef(
        'public.listar_mis_reservas(uuid)'
        ::regprocedure
    )
    INTO v_original;

    v_patron :=
        '''sentido_traslado'',[[:space:]]+se\.sentido_traslado,';

    SELECT count(*)
    INTO v_coincidencias
    FROM regexp_matches(
        v_original,
        v_patron,
        'g'
    );

    IF v_coincidencias <> 1 THEN
        RAISE EXCEPTION
            '22A.02: Fragmento inesperado';
    END IF;

    v_reemplazo := $patch$
'sentido_traslado',
    se.sentido_traslado,

'direccion_recogida',
    CASE
        WHEN se.tipo = 'traslado'
        THEN se.direccion_recogida
        ELSE NULL
    END,

'direccion_destino',
    CASE
        WHEN se.tipo = 'traslado'
        THEN se.direccion_destino
        ELSE NULL
    END,
$patch$;

    v_nueva := regexp_replace(
        v_original,
        v_patron,
        v_reemplazo
    );

    IF v_nueva = v_original THEN
        RAISE EXCEPTION
            '22A.02: No se aplico la correccion';
    END IF;

    EXECUTE v_nueva;

    RAISE NOTICE
        '22A.02 PASS: Direcciones de traslado incorporadas';

END;
$$;

-- =========================================
-- 3. ASIENTO ASIGNADO CONSISTENTE
-- =========================================

DO $$
DECLARE
    v_original TEXT;
    v_nueva TEXT;
    v_patron TEXT;
    v_reemplazo TEXT;
    v_coincidencias INTEGER;
BEGIN

    SELECT pg_get_functiondef(
        'public.detalle_solicitud(uuid)'
        ::regprocedure
    )
    INTO v_original;

    v_patron :=
        'THEN sv\.asiento_asignado';

    SELECT count(*)
    INTO v_coincidencias
    FROM regexp_matches(
        v_original,
        v_patron,
        'g'
    );

    IF v_coincidencias <> 1 THEN
        RAISE EXCEPTION
            '22A.03: Fragmento de asiento inesperado';
    END IF;

    v_reemplazo := $patch$
THEN (
    SELECT rv.asiento_asignado
    FROM public.reserva_servicio_viajeros rv
    JOIN public.reservas r
      ON r.id = rv.reserva_id
    JOIN public.servicios se
      ON se.id = rv.servicio_id
    WHERE rv.servicio_id = sv.servicio_id
      AND rv.solicitud_viajero_id =
          sv.solicitud_viajero_id
      AND rv.solicitud_id = p_solicitud_id
      AND r.solicitud_id = p_solicitud_id
      AND NOT r.cancelada
      AND NOT se.cancelado
      AND se.tipo = 'vuelo'
    ORDER BY r.created_at DESC, r.id DESC
    LIMIT 1
)
$patch$;

    v_nueva := regexp_replace(
        v_original,
        v_patron,
        v_reemplazo
    );

    IF v_nueva = v_original THEN
        RAISE EXCEPTION
            '22A.03: No se aplico la correccion';
    END IF;

    EXECUTE v_nueva;

    RAISE NOTICE
        '22A.03 PASS: Asiento desde reserva activa';

END;
$$;

-- =========================================
-- 4. VERIFICACION DE DEFINICIONES
-- =========================================

DO $$
DECLARE
    v_detalle_servicios TEXT;
    v_reservas TEXT;
    v_detalle TEXT;
BEGIN

    SELECT pg_get_functiondef(
        'private.detalle_servicios_visibles(uuid)'
        ::regprocedure
    )
    INTO v_detalle_servicios;

    SELECT pg_get_functiondef(
        'public.listar_mis_reservas(uuid)'
        ::regprocedure
    )
    INTO v_reservas;

    SELECT pg_get_functiondef(
        'public.detalle_solicitud(uuid)'
        ::regprocedure
    )
    INTO v_detalle;

    IF strpos(
        v_detalle_servicios,
        'sol.solicitante_id = auth.uid()'
    ) = 0 THEN
        RAISE EXCEPTION
            '22A.04: Permiso solicitante ausente';
    END IF;

    IF strpos(
        v_reservas,
        '''direccion_recogida'''
    ) = 0
    OR strpos(
        v_reservas,
        '''direccion_destino'''
    ) = 0 THEN
        RAISE EXCEPTION
            '22A.04: Direcciones ausentes';
    END IF;

    IF strpos(
        v_detalle,
        'SELECT rv.asiento_asignado'
    ) = 0 THEN
        RAISE EXCEPTION
            '22A.04: Fuente de asiento incorrecta';
    END IF;

    RAISE NOTICE
        '22A.04 PASS: Definiciones verificadas';

END;
$$;

COMMIT;

SELECT
    '22A' AS migracion,
    'PASS' AS resultado,
    3 AS funciones_actualizadas,
    'Visibilidad y consistencia funcional'
        AS descripcion;
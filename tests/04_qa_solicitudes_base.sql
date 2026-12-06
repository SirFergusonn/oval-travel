BEGIN;

-- OVAL TRAVEL
-- QA-02A: Creacion y control de borradores.
-- Version corregida.
-- Todos los cambios se revierten al finalizar.

-- =========================================
-- 1. PREPARAR CONTEXTO
-- =========================================

SELECT set_config(
    'oval.qa.consultor',
    id::TEXT,
    TRUE
)
FROM auth.users
WHERE email = 'consultor01@oval-travel.example';

SELECT set_config(
    'oval.qa.empleado',
    id::TEXT,
    TRUE
)
FROM public.empleados
WHERE correo = 'consultor01@oval-travel.example';

SELECT set_config(
    'oval.qa.proyecto',
    id::TEXT,
    TRUE
)
FROM public.proyectos
WHERE codigo = 'QA-001';

SELECT set_config(
    'request.jwt.claim.sub',
    current_setting('oval.qa.consultor'),
    TRUE
);

SELECT set_config(
    'request.jwt.claims',
    jsonb_build_object(
        'sub', current_setting('oval.qa.consultor'),
        'role', 'authenticated'
    )::TEXT,
    TRUE
);

SET LOCAL ROLE authenticated;

-- =========================================
-- 2. PRUEBAS FUNCIONALES
-- =========================================

DO $$
DECLARE

    v_solicitud public.solicitudes%ROWTYPE;

    v_repetida public.solicitudes%ROWTYPE;

    v_actualizada public.solicitudes%ROWTYPE;

    v_clave UUID := gen_random_uuid();

    v_rechazado BOOLEAN;

BEGIN

    -- QA-02A.01
    -- Crear borrador.

    v_solicitud := public.crear_borrador(

        v_clave,

        current_setting('oval.qa.proyecto')::UUID,

        'ida_vuelta'

    );

    IF v_solicitud.id IS NULL

       OR v_solicitud.estado
          IS DISTINCT FROM 'borrador'

    THEN

        RAISE EXCEPTION
            'QA-02A.01 FAIL: Creacion de borrador';

    END IF;

    RAISE NOTICE
        'QA-02A.01 PASS: Borrador creado';

    -- QA-02A.02
    -- Verificar propietario.

    IF v_solicitud.solicitante_id

       IS DISTINCT FROM

       current_setting('oval.qa.consultor')::UUID

    THEN

        RAISE EXCEPTION
            'QA-02A.02 FAIL: Propietario incorrecto';

    END IF;

    RAISE NOTICE
        'QA-02A.02 PASS: Propietario correcto';

    -- QA-02A.03
    -- Verificar proyecto.

    IF v_solicitud.proyecto_id

       IS DISTINCT FROM

       current_setting('oval.qa.proyecto')::UUID

    THEN

        RAISE EXCEPTION
            'QA-02A.03 FAIL: Proyecto incorrecto';

    END IF;

    RAISE NOTICE
        'QA-02A.03 PASS: Proyecto asociado';

    -- QA-02A.04
    -- Idempotencia de creacion.

    v_repetida := public.crear_borrador(

        v_clave,

        current_setting('oval.qa.proyecto')::UUID,

        'ida_vuelta'

    );

    IF v_repetida.id

       IS DISTINCT FROM v_solicitud.id

    THEN

        RAISE EXCEPTION
            'QA-02A.04 FAIL: Borrador duplicado';

    END IF;

    RAISE NOTICE
        'QA-02A.04 PASS: Creacion idempotente';

    -- QA-02A.05
    -- Actualizar datos generales.

    v_actualizada := public.guardar_datos_borrador(

        v_solicitud.id,

        v_solicitud.version,

        current_setting('oval.qa.proyecto')::UUID,

        'ida_vuelta',

        'QA - Viaje nacional individual'

    );

    IF v_actualizada.comentarios

       IS DISTINCT FROM

       'QA - Viaje nacional individual'

    THEN

        RAISE EXCEPTION
            'QA-02A.05 FAIL: Actualizacion de comentarios';

    END IF;

    RAISE NOTICE
        'QA-02A.05 PASS: Datos generales actualizados';

    -- QA-02A.06
    -- Control de versiones.

    IF v_actualizada.version IS NULL

       OR v_actualizada.version <= v_solicitud.version

    THEN

        RAISE EXCEPTION
            'QA-02A.06 FAIL: Version no incrementada';

    END IF;

    RAISE NOTICE
        'QA-02A.06 PASS: Version incrementada';

    -- QA-02A.07
    -- Rechazar una version desactualizada.
    -- Correccion: capturar SQLSTATE 40001.

    v_rechazado := FALSE;

    BEGIN

        PERFORM public.guardar_datos_borrador(

            v_solicitud.id,

            v_solicitud.version,

            current_setting('oval.qa.proyecto')::UUID,

            'ida_vuelta',

            'QA - Modificacion desactualizada'

        );

    EXCEPTION

        WHEN SQLSTATE '40001' THEN

            v_rechazado := TRUE;

            RAISE NOTICE
                'Rechazo esperado recibido: %', SQLERRM;

    END;

    IF NOT v_rechazado THEN

        RAISE EXCEPTION
            'QA-02A.07 FAIL: Version antigua aceptada';

    END IF;

    RAISE NOTICE
        'QA-02A.07 PASS: Version antigua rechazada';

    -- QA-02A.08
    -- Rechazar envio de solicitud incompleta.

    v_rechazado := FALSE;

    BEGIN

        PERFORM public.enviar_solicitud(

            v_actualizada.id,

            v_actualizada.version

        );

    EXCEPTION

        WHEN raise_exception THEN

            v_rechazado := TRUE;

            RAISE NOTICE
                'Rechazo recibido: %', SQLERRM;

    END;

    IF NOT v_rechazado THEN

        RAISE EXCEPTION
            'QA-02A.08 FAIL: Solicitud incompleta enviada';

    END IF;

    RAISE NOTICE
        'QA-02A.08 PASS: Solicitud incompleta rechazada';

    PERFORM set_config(

        'oval.qa.solicitud',

        v_actualizada.id::TEXT,

        TRUE

    );

END;
$$;

-- =========================================
-- 3. VERIFICAR PERSISTENCIA INTERNA
-- =========================================

RESET ROLE;

DO $$
BEGIN

    -- QA-02A.09
    -- El solicitante debe ser viajero inicial.

    IF NOT EXISTS (

        SELECT 1

        FROM public.solicitud_viajeros

        WHERE solicitud_id =
            current_setting('oval.qa.solicitud')::UUID

        AND empleado_id =
            current_setting('oval.qa.empleado')::UUID

    ) THEN

        RAISE EXCEPTION
            'QA-02A.09 FAIL: Viajero inicial no asociado';

    END IF;

    RAISE NOTICE
        'QA-02A.09 PASS: Viajero inicial asociado';

    -- QA-02A.10
    -- La solicitud debe permanecer en borrador.

    IF NOT EXISTS (

        SELECT 1

        FROM public.solicitudes

        WHERE id =
            current_setting('oval.qa.solicitud')::UUID

        AND estado = 'borrador'

        AND enviada_at IS NULL

        AND comentarios =
            'QA - Viaje nacional individual'

    ) THEN

        RAISE EXCEPTION
            'QA-02A.10 FAIL: Estado o datos inconsistentes';

    END IF;

    RAISE NOTICE
        'QA-02A.10 PASS: Integridad del borrador';

END;
$$;

-- =========================================
-- 4. RESULTADO FINAL
-- =========================================

SELECT

    'QA-02A' AS bloque,

    'PASS' AS resultado,

    10 AS pruebas_superadas,

    'Creacion, idempotencia, edicion y versionamiento'
        AS descripcion;

ROLLBACK;
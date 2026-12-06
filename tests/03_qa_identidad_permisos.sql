BEGIN;

-- OVAL TRAVEL
-- QA-01: Identidad, roles y permisos.
-- Todos los cambios se revierten al finalizar.

-- =========================================
-- 1. PREPARAR IDENTIDADES DE PRUEBA
-- =========================================

SELECT set_config(
    'oval.qa.admin',
    id::TEXT,
    TRUE
)
FROM auth.users
WHERE email = 'admin@oval-travel.example';

SELECT set_config(
    'oval.qa.gestor',
    id::TEXT,
    TRUE
)
FROM auth.users
WHERE email = 'gestor@oval-travel.example';

SELECT set_config(
    'oval.qa.consultor',
    id::TEXT,
    TRUE
)
FROM auth.users
WHERE email = 'consultor01@oval-travel.example';

-- =========================================
-- 2. SIMULAR SESION DE CONSULTOR
-- =========================================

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

DO $$
BEGIN

    IF private.rol_actual()
        IS DISTINCT FROM 'consultor'
    THEN
        RAISE EXCEPTION
            'QA-01.01 FAIL: Rol de consultor incorrecto';
    END IF;

    RAISE NOTICE
        'QA-01.01 PASS: Identidad de consultor';

    IF private.es_gestor()
        IS DISTINCT FROM FALSE
    THEN
        RAISE EXCEPTION
            'QA-01.02 FAIL: Consultor con permisos de gestor';
    END IF;

    RAISE NOTICE
        'QA-01.02 PASS: Restriccion de gestor';

    IF private.es_administrador()
        IS DISTINCT FROM FALSE
    THEN
        RAISE EXCEPTION
            'QA-01.03 FAIL: Consultor con permisos administrativos';
    END IF;

    RAISE NOTICE
        'QA-01.03 PASS: Restriccion administrativa';

    BEGIN

        PERFORM 1
        FROM public.empleados
        LIMIT 1;

        RAISE EXCEPTION
            'QA-01.04 FAIL: Lectura directa de empleados';

    EXCEPTION

        WHEN insufficient_privilege THEN

            RAISE NOTICE
                'QA-01.04 PASS: Empleados protegidos';

    END;

    BEGIN

        PERFORM 1
        FROM public.movimientos_costos
        LIMIT 1;

        RAISE EXCEPTION
            'QA-01.05 FAIL: Lectura directa de costos';

    EXCEPTION

        WHEN insufficient_privilege THEN

            RAISE NOTICE
                'QA-01.05 PASS: Costos protegidos';

    END;

    BEGIN

        PERFORM 1
        FROM public.documentos_viaje
        LIMIT 1;

        RAISE EXCEPTION
            'QA-01.06 FAIL: Lectura directa de documentos';

    EXCEPTION

        WHEN insufficient_privilege THEN

            RAISE NOTICE
                'QA-01.06 PASS: Documentos protegidos';

    END;

END;
$$;

-- =========================================
-- 3. SIMULAR SESION DE GESTOR
-- =========================================

RESET ROLE;

SELECT set_config(
    'request.jwt.claim.sub',
    current_setting('oval.qa.gestor'),
    TRUE
);

SELECT set_config(
    'request.jwt.claims',
    jsonb_build_object(
        'sub', current_setting('oval.qa.gestor'),
        'role', 'authenticated'
    )::TEXT,
    TRUE
);

SET LOCAL ROLE authenticated;

DO $$
BEGIN

    IF private.rol_actual()
        IS DISTINCT FROM 'gestor'
    THEN
        RAISE EXCEPTION
            'QA-01.07 FAIL: Rol de gestor incorrecto';
    END IF;

    IF private.es_gestor()
        IS DISTINCT FROM TRUE
    THEN
        RAISE EXCEPTION
            'QA-01.07 FAIL: Gestor sin permisos de gestion';
    END IF;

    RAISE NOTICE
        'QA-01.07 PASS: Identidad y permisos de gestor';

    IF private.es_administrador()
        IS DISTINCT FROM FALSE
    THEN
        RAISE EXCEPTION
            'QA-01.08 FAIL: Gestor con privilegios de administrador';
    END IF;

    RAISE NOTICE
        'QA-01.08 PASS: Separacion gestor-administrador';

END;
$$;

-- =========================================
-- 4. SIMULAR SESION DE ADMINISTRADOR
-- =========================================

RESET ROLE;

SELECT set_config(
    'request.jwt.claim.sub',
    current_setting('oval.qa.admin'),
    TRUE
);

SELECT set_config(
    'request.jwt.claims',
    jsonb_build_object(
        'sub', current_setting('oval.qa.admin'),
        'role', 'authenticated'
    )::TEXT,
    TRUE
);

SET LOCAL ROLE authenticated;

DO $$
BEGIN

    IF private.rol_actual()
        IS DISTINCT FROM 'administrador'
    THEN
        RAISE EXCEPTION
            'QA-01.09 FAIL: Rol de administrador incorrecto';
    END IF;

    IF private.es_administrador()
        IS DISTINCT FROM TRUE
    THEN
        RAISE EXCEPTION
            'QA-01.09 FAIL: Permisos administrativos incorrectos';
    END IF;

    IF private.es_gestor()
        IS DISTINCT FROM TRUE
    THEN
        RAISE EXCEPTION
            'QA-01.09 FAIL: Administrador sin permisos de gestion';
    END IF;

    RAISE NOTICE
        'QA-01.09 PASS: Identidad de administrador';

END;
$$;

-- =========================================
-- 5. SIMULAR USUARIO NO AUTENTICADO
-- =========================================

RESET ROLE;

SELECT set_config(
    'request.jwt.claim.sub',
    '',
    TRUE
);

SELECT set_config(
    'request.jwt.claims',
    '{"role":"anon"}',
    TRUE
);

SET LOCAL ROLE anon;

DO $$
BEGIN

    BEGIN

        PERFORM 1
        FROM public.solicitudes
        LIMIT 1;

        RAISE EXCEPTION
            'QA-01.10 FAIL: Acceso anonimo a solicitudes';

    EXCEPTION

        WHEN insufficient_privilege THEN

            RAISE NOTICE
                'QA-01.10 PASS: Solicitudes protegidas';

    END;

    BEGIN

        PERFORM public.listar_mis_reservas(
            gen_random_uuid()
        );

        RAISE EXCEPTION
            'QA-01.11 FAIL: Acceso anonimo a reservas';

    EXCEPTION

        WHEN insufficient_privilege THEN

            RAISE NOTICE
                'QA-01.11 PASS: RPC protegida';

    END;

END;
$$;

RESET ROLE;

SELECT
    'QA-01' AS bloque,
    'PASS' AS resultado,
    11 AS pruebas_superadas,
    'Identidad, roles y permisos verificados'
        AS descripcion;

ROLLBACK;
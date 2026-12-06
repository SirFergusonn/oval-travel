BEGIN;

-- OVAL TRAVEL
-- QA-07A: Importacion de proyectos.

SELECT set_config('oval.qa.admin', id::TEXT, TRUE)
FROM auth.users
WHERE email = 'admin@oval-travel.example';

SELECT set_config('oval.qa.consultor', id::TEXT, TRUE)
FROM auth.users
WHERE email = 'consultor01@oval-travel.example';

-- Preparar escenario sintetico.

INSERT INTO public.proyectos (codigo, nombre, activo)
VALUES
    ('QA-IMP-001', 'Proyecto original', TRUE),
    ('QA-IMP-002', 'Proyecto sin cambios', TRUE),
    ('QA-IMP-003', 'Proyecto inactivo', FALSE),
    ('QA-IMP-004', 'Proyecto ausente', TRUE);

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
DECLARE

    v_datos JSONB := '[
        {
            "codigo": "QA-IMP-001",
            "nombre": "Proyecto actualizado"
        },
        {
            "codigo": "QA-IMP-002",
            "nombre": "Proyecto sin cambios"
        },
        {
            "codigo": "QA-IMP-003",
            "nombre": "Proyecto reactivado"
        },
        {
            "codigo": "QA-IMP-005",
            "nombre": "Proyecto nuevo"
        }
    ]'::JSONB;

    v_previa JSONB;
    v_resultado JSONB;
    v_reintento JSONB;
    v_clave UUID := gen_random_uuid();
    v_huella TEXT;
    v_rechazado BOOLEAN;

BEGIN

    -- QA-07A.01: Vista previa valida.

    v_previa :=
        public.previsualizar_importacion_proyectos(
            v_datos
        );

    IF (v_previa->>'valida')::BOOLEAN
        IS DISTINCT FROM TRUE
    THEN
        RAISE EXCEPTION
            'QA-07A.01 FAIL: Vista previa invalida';
    END IF;

    -- QA-07A.02: Clasificacion de registros.

    IF (v_previa->>'nuevos')::INTEGER
        IS DISTINCT FROM 1

        OR (v_previa->>'actualizados')::INTEGER
            IS DISTINCT FROM 1

        OR (v_previa->>'reactivados')::INTEGER
            IS DISTINCT FROM 1

        OR (v_previa->>'sin_cambios')::INTEGER
            IS DISTINCT FROM 1
    THEN
        RAISE EXCEPTION
            'QA-07A.02 FAIL: Clasificacion incorrecta';
    END IF;

    -- QA-07A.03: Identificar proyecto ausente.

    IF NOT EXISTS (
        SELECT 1
        FROM jsonb_array_elements(
            v_previa->'ausentes'
        ) a
        WHERE a->>'codigo' = 'QA-IMP-004'
    )
    THEN
        RAISE EXCEPTION
            'QA-07A.03 FAIL: Proyecto ausente';
    END IF;

    v_huella := v_previa->>'huella_validacion';

    -- QA-07A.04: Rechazar codigos duplicados.

    v_resultado :=
        public.previsualizar_importacion_proyectos(
            '[
                {"codigo":"QA-DUP","nombre":"Uno"},
                {"codigo":"QA-DUP","nombre":"Dos"}
            ]'::JSONB
        );

    IF (v_resultado->>'valida')::BOOLEAN
        IS DISTINCT FROM FALSE
    THEN
        RAISE EXCEPTION
            'QA-07A.04 FAIL: Duplicados aceptados';
    END IF;

    -- QA-07A.05: Rechazar campos obligatorios vacios.

    v_resultado :=
        public.previsualizar_importacion_proyectos(
            '[{"codigo":"","nombre":""}]'::JSONB
        );

    IF (v_resultado->>'valida')::BOOLEAN
        IS DISTINCT FROM FALSE
    THEN
        RAISE EXCEPTION
            'QA-07A.05 FAIL: Campos vacios';
    END IF;

    -- QA-07A.06: Aplicar importacion.

    v_resultado :=
        public.aplicar_importacion_proyectos(
            v_datos,
            'proyectos_qa.xlsx',
            v_clave,
            v_huella,
            FALSE
        );

    IF v_resultado->>'estado'
        IS DISTINCT FROM 'aplicada'

        OR (v_resultado->>'registro_existente')::BOOLEAN
            IS DISTINCT FROM FALSE
    THEN
        RAISE EXCEPTION
            'QA-07A.06 FAIL: Importacion no aplicada';
    END IF;

    PERFORM set_config(
        'oval.qa.importacion_proyectos',
        v_resultado->>'importacion_id',
        TRUE
    );

    -- QA-07A.07: Idempotencia.

    v_reintento :=
        public.aplicar_importacion_proyectos(
            v_datos,
            'proyectos_qa.xlsx',
            v_clave,
            v_huella,
            FALSE
        );

    IF (v_reintento->>'registro_existente')::BOOLEAN
        IS DISTINCT FROM TRUE

        OR v_reintento->>'importacion_id'
            IS DISTINCT FROM
                v_resultado->>'importacion_id'
    THEN
        RAISE EXCEPTION
            'QA-07A.07 FAIL: Importacion duplicada';
    END IF;

    -- QA-07A.08: Rechazar huella desactualizada.

    v_rechazado := FALSE;

    BEGIN

        PERFORM public.aplicar_importacion_proyectos(
            v_datos,
            'proyectos_qa.xlsx',
            gen_random_uuid(),
            v_huella,
            FALSE
        );

    EXCEPTION WHEN SQLSTATE '40001' THEN
        v_rechazado := TRUE;
    END;

    IF NOT v_rechazado THEN
        RAISE EXCEPTION
            'QA-07A.08 FAIL: Huella desactualizada';
    END IF;

    -- QA-07A.09: Nueva vista previa sin cambios.

    v_previa :=
        public.previsualizar_importacion_proyectos(
            v_datos
        );

    IF (v_previa->>'sin_cambios')::INTEGER
        IS DISTINCT FROM 4
    THEN
        RAISE EXCEPTION
            'QA-07A.09 FAIL: Maestro inconsistente';
    END IF;

    RAISE NOTICE 'QA-07A.01 a QA-07A.09 PASS';

END;
$$;

RESET ROLE;

-- Validar registros persistidos.

DO $$
BEGIN

    -- QA-07A.10: Proyecto actualizado.

    IF NOT EXISTS (
        SELECT 1 FROM public.proyectos
        WHERE codigo = 'QA-IMP-001'
        AND nombre = 'Proyecto actualizado'
        AND activo
    )
    THEN
        RAISE EXCEPTION
            'QA-07A.10 FAIL: Actualizacion';
    END IF;

    -- QA-07A.11: Proyecto reactivado.

    IF NOT EXISTS (
        SELECT 1 FROM public.proyectos
        WHERE codigo = 'QA-IMP-003'
        AND nombre = 'Proyecto reactivado'
        AND activo
    )
    THEN
        RAISE EXCEPTION
            'QA-07A.11 FAIL: Reactivacion';
    END IF;

    -- QA-07A.12: Proyecto nuevo.

    IF NOT EXISTS (
        SELECT 1 FROM public.proyectos
        WHERE codigo = 'QA-IMP-005'
        AND nombre = 'Proyecto nuevo'
        AND activo
    )
    THEN
        RAISE EXCEPTION
            'QA-07A.12 FAIL: Creacion';
    END IF;

    -- QA-07A.13: Ausente conservado sin confirmacion.

    IF NOT EXISTS (
        SELECT 1 FROM public.proyectos
        WHERE codigo = 'QA-IMP-004'
        AND activo
    )
    THEN
        RAISE EXCEPTION
            'QA-07A.13 FAIL: Desactivacion no autorizada';
    END IF;

    -- QA-07A.14: Auditoria de importacion.

    IF NOT EXISTS (
        SELECT 1
        FROM public.historial_importaciones
        WHERE id =
            current_setting(
                'oval.qa.importacion_proyectos'
            )::UUID
        AND tipo = 'proyectos'
        AND estado = 'aplicada'
        AND registros_nuevos = 1
        AND registros_actualizados = 1
        AND registros_reactivados = 1
        AND registros_sin_cambios = 1
        AND registros_desactivados = 0
        AND NOT desactivacion_confirmada
    )
    THEN
        RAISE EXCEPTION
            'QA-07A.14 FAIL: Auditoria';
    END IF;

    RAISE NOTICE 'QA-07A.10 a QA-07A.14 PASS';

END;
$$;

-- Preparar maestro completo, excluyendo
-- exclusivamente el proyecto sintetico ausente.

SELECT set_config(
    'oval.qa.maestro_proyectos',
    jsonb_agg(
        jsonb_build_object(
            'codigo', codigo,
            'nombre', nombre
        )
        ORDER BY codigo
    )::TEXT,
    TRUE
)
FROM public.proyectos
WHERE activo
AND codigo <> 'QA-IMP-004';

SET LOCAL ROLE authenticated;

DO $$
DECLARE

    v_datos JSONB :=
        current_setting(
            'oval.qa.maestro_proyectos'
        )::JSONB;

    v_previa JSONB;
    v_resultado JSONB;

BEGIN

    -- QA-07A.15: Desactivacion confirmada.

    v_previa :=
        public.previsualizar_importacion_proyectos(
            v_datos
        );

    IF (v_previa->>'por_desactivar')::INTEGER
        IS DISTINCT FROM 1
    THEN
        RAISE EXCEPTION
            'QA-07A.15 FAIL: Ausentes inesperados';
    END IF;

    v_resultado :=
        public.aplicar_importacion_proyectos(
            v_datos,
            'proyectos_completo_qa.xlsx',
            gen_random_uuid(),
            v_previa->>'huella_validacion',
            TRUE
        );

    IF (
        v_resultado->'resumen'->>'desactivados'
    )::INTEGER IS DISTINCT FROM 1
    THEN
        RAISE EXCEPTION
            'QA-07A.15 FAIL: Desactivacion confirmada';
    END IF;

    RAISE NOTICE 'QA-07A.15 PASS';

END;
$$;

RESET ROLE;

DO $$
BEGIN

    -- QA-07A.16: Desactivacion logica.

    IF NOT EXISTS (
        SELECT 1 FROM public.proyectos
        WHERE codigo = 'QA-IMP-004'
        AND NOT activo
    )
    THEN
        RAISE EXCEPTION
            'QA-07A.16 FAIL: Proyecto no conservado';
    END IF;

    RAISE NOTICE 'QA-07A.16 PASS';

END;
$$;

-- Seguridad de importaciones.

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
DECLARE
    v_rechazado BOOLEAN := FALSE;
BEGIN

    -- QA-07A.17: Consultor sin permisos.

    BEGIN

        PERFORM
            public.previsualizar_importacion_proyectos(
                '[{"codigo":"QA-X","nombre":"QA"}]'::JSONB
            );

    EXCEPTION WHEN insufficient_privilege THEN
        v_rechazado := TRUE;
    END;

    IF NOT v_rechazado THEN
        RAISE EXCEPTION
            'QA-07A.17 FAIL: Acceso no autorizado';
    END IF;

    RAISE NOTICE 'QA-07A.17 PASS';

END;
$$;

RESET ROLE;

SELECT
    'QA-07A' AS bloque,
    'PASS' AS resultado,
    17 AS pruebas_superadas,
    'Importacion de proyectos' AS descripcion;

ROLLBACK;
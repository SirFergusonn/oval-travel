BEGIN;

-- OVAL TRAVEL
-- QA-07B: Importacion de colaboradores.
-- Todas las modificaciones se revierten.

-- =========================================
-- 1. CONTEXTO
-- =========================================

SELECT set_config('oval.qa.admin', id::TEXT, TRUE)
FROM auth.users
WHERE email = 'admin@oval-travel.example';

SELECT set_config('oval.qa.consultor', id::TEXT, TRUE)
FROM auth.users
WHERE email = 'consultor01@oval-travel.example';

SELECT set_config('oval.qa.gestor', id::TEXT, TRUE)
FROM auth.users
WHERE email = 'gestor@oval-travel.example';

-- Conservar identidad y preferencias originales.

UPDATE public.empleados
SET
    celular = '3000000001',
    aerolinea_preferida = 'Aerolinea QA',
    hotel_preferido = 'Hotel QA',
    preferencia_asiento = 'pasillo',
    equipaje_mochila = TRUE,
    equipaje_23kg = TRUE,
    programa_frecuente_1 = 'Programa QA',
    numero_frecuente_1 = 'QA-001'
WHERE correo = 'consultor01@oval-travel.example';

SELECT set_config(
    'oval.qa.empleado_original',
    to_jsonb(e)::TEXT,
    TRUE
)
FROM public.empleados e
WHERE correo = 'consultor01@oval-travel.example';

SELECT set_config(
    'oval.qa.nombre_consultor02',
    nombre,
    TRUE
)
FROM public.empleados
WHERE correo = 'consultor02@oval-travel.example';

INSERT INTO public.empleados (
    nombre,
    correo,
    activo
)
VALUES
    (
        'Colaborador inactivo QA',
        'inactivo-imp@oval-travel.example',
        FALSE
    ),
    (
        'Colaborador ausente QA',
        'ausente-imp@oval-travel.example',
        TRUE
    );

-- =========================================
-- 2. SESION ADMINISTRATIVA
-- =========================================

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

-- =========================================
-- 3. VALIDACION E IMPORTACION
-- =========================================

DO $$
DECLARE

    v_datos JSONB;

    v_previa JSONB;
    v_resultado JSONB;
    v_reintento JSONB;

    v_clave UUID := gen_random_uuid();
    v_huella TEXT;
    v_rechazado BOOLEAN;

BEGIN

    v_datos := jsonb_build_array(

        jsonb_build_object(
            'nombre', 'Consultor QA 01 Actualizado',
            'correo', 'consultor01@oval-travel.example',
            'celular', '3009999999',
            'nacionalidad', 'Colombiana'
        ),

        jsonb_build_object(
            'nombre',
                current_setting(
                    'oval.qa.nombre_consultor02'
                ),
            'correo', 'consultor02@oval-travel.example'
        ),

        jsonb_build_object(
            'nombre', 'Colaborador nuevo QA',
            'correo', 'nuevo-imp@oval-travel.example',
            'tipo_documento', 'CC',
            'numero_documento', 'QA-IMP-0001',
            'fecha_nacimiento', '1995-06-15',
            'nacionalidad', 'Colombiana',
            'celular', '3000000002'
        ),

        jsonb_build_object(
            'nombre', 'Colaborador reactivado QA',
            'correo', 'inactivo-imp@oval-travel.example'
        )

    );

    -- QA-07B.01: Vista previa valida.

    v_previa :=
        public.previsualizar_importacion_colaboradores(
            v_datos
        );

    IF (v_previa->>'valida')::BOOLEAN
        IS DISTINCT FROM TRUE
    THEN
        RAISE EXCEPTION
            'QA-07B.01 FAIL: Vista previa %',
            v_previa;
    END IF;

    -- QA-07B.02: Clasificacion correcta.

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
            'QA-07B.02 FAIL: Clasificacion %',
            v_previa;
    END IF;

    -- QA-07B.03: Identificar colaborador ausente.

    IF NOT EXISTS (
        SELECT 1
        FROM jsonb_array_elements(
            v_previa->'ausentes'
        ) a
        WHERE a->>'correo' =
            'ausente-imp@oval-travel.example'
    )
    THEN
        RAISE EXCEPTION
            'QA-07B.03 FAIL: Ausente no identificado';
    END IF;

    -- QA-07B.04: Identificar administrador protegido.

    IF NOT EXISTS (
        SELECT 1
        FROM jsonb_array_elements(
            v_previa->'ausentes'
        ) a
        WHERE a->>'correo' =
            'admin@oval-travel.example'
        AND (a->>'protegido')::BOOLEAN
    )
    THEN
        RAISE EXCEPTION
            'QA-07B.04 FAIL: Administrador no protegido';
    END IF;

    v_huella := v_previa->>'huella_validacion';

    -- QA-07B.05: Rechazar correos duplicados.

    v_resultado :=
        public.previsualizar_importacion_colaboradores(
            '[
                {
                    "nombre":"Duplicado A",
                    "correo":"duplicado@oval-travel.example"
                },
                {
                    "nombre":"Duplicado B",
                    "correo":"duplicado@oval-travel.example"
                }
            ]'::JSONB
        );

    IF (v_resultado->>'valida')::BOOLEAN
        IS DISTINCT FROM FALSE
    THEN
        RAISE EXCEPTION
            'QA-07B.05 FAIL: Correos duplicados';
    END IF;

    -- QA-07B.06: Rechazar correo invalido.

    v_resultado :=
        public.previsualizar_importacion_colaboradores(
            '[
                {
                    "nombre":"Correo invalido",
                    "correo":"correo-invalido"
                }
            ]'::JSONB
        );

    IF (v_resultado->>'valida')::BOOLEAN
        IS DISTINCT FROM FALSE
    THEN
        RAISE EXCEPTION
            'QA-07B.06 FAIL: Correo invalido';
    END IF;

    -- QA-07B.07: Rechazar nombre vacio.

    v_resultado :=
        public.previsualizar_importacion_colaboradores(
            '[
                {
                    "nombre":"",
                    "correo":"sin-nombre@oval-travel.example"
                }
            ]'::JSONB
        );

    IF (v_resultado->>'valida')::BOOLEAN
        IS DISTINCT FROM FALSE
    THEN
        RAISE EXCEPTION
            'QA-07B.07 FAIL: Nombre obligatorio';
    END IF;

    -- QA-07B.08: Rechazar documento incompleto.

    v_resultado :=
        public.previsualizar_importacion_colaboradores(
            '[
                {
                    "nombre":"Documento incompleto",
                    "correo":"doc-qa@oval-travel.example",
                    "tipo_documento":"CC"
                }
            ]'::JSONB
        );

    IF (v_resultado->>'valida')::BOOLEAN
        IS DISTINCT FROM FALSE
    THEN
        RAISE EXCEPTION
            'QA-07B.08 FAIL: Documento incompleto';
    END IF;

    -- QA-07B.09: Rechazar fecha imposible.

    v_resultado :=
        public.previsualizar_importacion_colaboradores(
            '[
                {
                    "nombre":"Fecha invalida",
                    "correo":"fecha-qa@oval-travel.example",
                    "fecha_nacimiento":"1995-02-30"
                }
            ]'::JSONB
        );

    IF (v_resultado->>'valida')::BOOLEAN
        IS DISTINCT FROM FALSE
    THEN
        RAISE EXCEPTION
            'QA-07B.09 FAIL: Fecha invalida';
    END IF;

    -- QA-07B.10: Rechazar fecha futura.

    v_resultado :=
        public.previsualizar_importacion_colaboradores(
            jsonb_build_array(
                jsonb_build_object(
                    'nombre', 'Fecha futura',
                    'correo', 'futuro@oval-travel.example',
                    'fecha_nacimiento', CURRENT_DATE + 365
                )
            )
        );

    IF (v_resultado->>'valida')::BOOLEAN
        IS DISTINCT FROM FALSE
    THEN
        RAISE EXCEPTION
            'QA-07B.10 FAIL: Fecha futura';
    END IF;

    -- QA-07B.11: Rechazar desactivacion
    -- de un administrador ausente.

    v_rechazado := FALSE;

    BEGIN

        PERFORM public.aplicar_importacion_colaboradores(
            v_datos,
            'colaboradores_qa.xlsx',
            gen_random_uuid(),
            v_huella,
            TRUE
        );

    EXCEPTION
        WHEN raise_exception
          OR insufficient_privilege
          OR check_violation
        THEN
            IF SQLERRM NOT ILIKE '%administrador%' THEN
                RAISE;
            END IF;

            v_rechazado := TRUE;

    END;

    IF NOT v_rechazado THEN
        RAISE EXCEPTION
            'QA-07B.11 FAIL: Administrador desactivable';
    END IF;

    -- QA-07B.12: Aplicar sin desactivar ausentes.

    v_resultado :=
        public.aplicar_importacion_colaboradores(
            v_datos,
            'colaboradores_qa.xlsx',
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
            'QA-07B.12 FAIL: Importacion %',
            v_resultado;
    END IF;

    PERFORM set_config(
        'oval.qa.importacion_colaboradores',
        v_resultado->>'importacion_id',
        TRUE
    );

    -- QA-07B.13: Reintento idempotente.

    v_reintento :=
        public.aplicar_importacion_colaboradores(
            v_datos,
            'colaboradores_qa.xlsx',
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
            'QA-07B.13 FAIL: Idempotencia';
    END IF;

    -- QA-07B.14: Huella desactualizada.

    v_rechazado := FALSE;

    BEGIN

        PERFORM public.aplicar_importacion_colaboradores(
            v_datos,
            'colaboradores_qa.xlsx',
            gen_random_uuid(),
            v_huella,
            FALSE
        );

    EXCEPTION WHEN SQLSTATE '40001' THEN
        v_rechazado := TRUE;
    END;

    IF NOT v_rechazado THEN
        RAISE EXCEPTION
            'QA-07B.14 FAIL: Huella desactualizada';
    END IF;

    -- QA-07B.15: Detectar conflicto de identidad.

    v_resultado :=
        public.previsualizar_importacion_colaboradores(
            '[
                {
                    "nombre":"Otra identidad",
                    "correo":"otra-identidad@oval-travel.example",
                    "tipo_documento":"CC",
                    "numero_documento":"QA-IMP-0001"
                }
            ]'::JSONB
        );

    IF (v_resultado->>'valida')::BOOLEAN
        IS DISTINCT FROM FALSE
    THEN
        RAISE EXCEPTION
            'QA-07B.15 FAIL: Identidad duplicada';
    END IF;

    RAISE NOTICE 'QA-07B.01 a QA-07B.15 PASS';

END;
$$;

-- =========================================
-- 4. INTEGRIDAD DE REGISTROS
-- =========================================

RESET ROLE;

DO $$
DECLARE

    v_original JSONB :=
        current_setting(
            'oval.qa.empleado_original'
        )::JSONB;

    v_actual JSONB;

BEGIN

    SELECT to_jsonb(e)
    INTO v_actual
    FROM public.empleados e
    WHERE correo =
        'consultor01@oval-travel.example';

    -- QA-07B.16: Actualizacion corporativa.

    IF v_actual->>'nombre'
        IS DISTINCT FROM
            'Consultor QA 01 Actualizado'

        OR v_actual->>'nacionalidad'
            IS DISTINCT FROM 'Colombiana'
    THEN
        RAISE EXCEPTION
            'QA-07B.16 FAIL: Actualizacion corporativa';
    END IF;

    -- QA-07B.17: Identidad persistente.

    IF v_actual->>'id'
        IS DISTINCT FROM v_original->>'id'
    THEN
        RAISE EXCEPTION
            'QA-07B.17 FAIL: Identidad modificada';
    END IF;

    -- QA-07B.18: Celular personal conservado.

    IF v_actual->>'celular'
        IS DISTINCT FROM v_original->>'celular'
    THEN
        RAISE EXCEPTION
            'QA-07B.18 FAIL: Celular sobrescrito';
    END IF;

    -- QA-07B.19: Preferencias conservadas.

    IF v_actual->'aerolinea_preferida'
        IS DISTINCT FROM
            v_original->'aerolinea_preferida'

        OR v_actual->'hotel_preferido'
            IS DISTINCT FROM
                v_original->'hotel_preferido'

        OR v_actual->'preferencia_asiento'
            IS DISTINCT FROM
                v_original->'preferencia_asiento'

        OR v_actual->'equipaje_mochila'
            IS DISTINCT FROM
                v_original->'equipaje_mochila'

        OR v_actual->'equipaje_10kg'
            IS DISTINCT FROM
                v_original->'equipaje_10kg'

        OR v_actual->'equipaje_15kg'
            IS DISTINCT FROM
                v_original->'equipaje_15kg'

        OR v_actual->'equipaje_23kg'
            IS DISTINCT FROM
                v_original->'equipaje_23kg'

        OR v_actual->'programa_frecuente_1'
            IS DISTINCT FROM
                v_original->'programa_frecuente_1'

        OR v_actual->'numero_frecuente_1'
            IS DISTINCT FROM
                v_original->'numero_frecuente_1'

    THEN
        RAISE EXCEPTION
            'QA-07B.19 FAIL: Preferencias sobrescritas';
    END IF;

    -- QA-07B.20: Campos omitidos conservados.

    IF v_actual->'tipo_documento'
        IS DISTINCT FROM
            v_original->'tipo_documento'

        OR v_actual->'numero_documento'
            IS DISTINCT FROM
                v_original->'numero_documento'

        OR v_actual->'fecha_nacimiento'
            IS DISTINCT FROM
                v_original->'fecha_nacimiento'
    THEN
        RAISE EXCEPTION
            'QA-07B.20 FAIL: Campos omitidos alterados';
    END IF;

    -- QA-07B.21: Rol y cuenta conservados.

    IF NOT EXISTS (
        SELECT 1
        FROM public.profiles
        WHERE id =
            current_setting('oval.qa.consultor')::UUID
        AND empleado_id =
            (v_original->>'id')::UUID
        AND rol = 'consultor'
        AND activo
    )
    THEN
        RAISE EXCEPTION
            'QA-07B.21 FAIL: Perfil alterado';
    END IF;

    -- QA-07B.22: Colaborador nuevo creado.

    IF NOT EXISTS (
        SELECT 1
        FROM public.empleados
        WHERE correo =
            'nuevo-imp@oval-travel.example'
        AND nombre = 'Colaborador nuevo QA'
        AND tipo_documento = 'CC'
        AND numero_documento = 'QA-IMP-0001'
        AND fecha_nacimiento = DATE '1995-06-15'
        AND celular = '3000000002'
        AND activo
    )
    THEN
        RAISE EXCEPTION
            'QA-07B.22 FAIL: Colaborador nuevo';
    END IF;

    -- QA-07B.23: Importar no crea cuentas Auth.

    IF EXISTS (
        SELECT 1
        FROM auth.users
        WHERE email =
            'nuevo-imp@oval-travel.example'
    )

    OR EXISTS (
        SELECT 1
        FROM public.profiles p
        JOIN public.empleados e
            ON e.id = p.empleado_id
        WHERE e.correo =
            'nuevo-imp@oval-travel.example'
    )
    THEN
        RAISE EXCEPTION
            'QA-07B.23 FAIL: Cuenta creada por importacion';
    END IF;

    -- QA-07B.24: Colaborador reactivado.

    IF NOT EXISTS (
        SELECT 1
        FROM public.empleados
        WHERE correo =
            'inactivo-imp@oval-travel.example'
        AND nombre = 'Colaborador reactivado QA'
        AND activo
    )
    THEN
        RAISE EXCEPTION
            'QA-07B.24 FAIL: Reactivacion';
    END IF;

    -- QA-07B.25: Ausente conservado.

    IF NOT EXISTS (
        SELECT 1
        FROM public.empleados
        WHERE correo =
            'ausente-imp@oval-travel.example'
        AND activo
    )
    THEN
        RAISE EXCEPTION
            'QA-07B.25 FAIL: Desactivacion no autorizada';
    END IF;

    -- QA-07B.26: Auditoria de importacion.

    IF NOT EXISTS (
        SELECT 1
        FROM public.historial_importaciones
        WHERE id =
            current_setting(
                'oval.qa.importacion_colaboradores'
            )::UUID
        AND tipo = 'colaboradores'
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
            'QA-07B.26 FAIL: Auditoria';
    END IF;

    RAISE NOTICE 'QA-07B.16 a QA-07B.26 PASS';

END;
$$;

-- =========================================
-- 5. DESACTIVACION CONFIRMADA
-- =========================================

-- Construir un maestro completo que conserve
-- todos los empleados activos, excepto el
-- colaborador ausente creado para esta prueba.

SELECT set_config(
    'oval.qa.maestro_colaboradores',
    jsonb_agg(
        jsonb_build_object(
            'nombre', nombre,
            'correo', correo
        )
        ORDER BY correo
    )::TEXT,
    TRUE
)
FROM public.empleados
WHERE activo
AND correo <> 'ausente-imp@oval-travel.example';

SET LOCAL ROLE authenticated;

DO $$
DECLARE

    v_datos JSONB :=
        current_setting(
            'oval.qa.maestro_colaboradores'
        )::JSONB;

    v_previa JSONB;
    v_resultado JSONB;

BEGIN

    -- QA-07B.27: Unico ausente previsto.

    v_previa :=
        public.previsualizar_importacion_colaboradores(
            v_datos
        );

    IF (v_previa->>'valida')::BOOLEAN
        IS DISTINCT FROM TRUE

        OR (v_previa->>'por_desactivar')::INTEGER
            IS DISTINCT FROM 1

        OR v_previa->'ausentes'->0->>'correo'
            IS DISTINCT FROM
                'ausente-imp@oval-travel.example'
    THEN
        RAISE EXCEPTION
            'QA-07B.27 FAIL: Ausentes inesperados';
    END IF;

    -- QA-07B.28: Desactivacion autorizada.

    v_resultado :=
        public.aplicar_importacion_colaboradores(
            v_datos,
            'colaboradores_completo_qa.xlsx',
            gen_random_uuid(),
            v_previa->>'huella_validacion',
            TRUE
        );

    IF (
        v_resultado->'resumen'->>'desactivados'
    )::INTEGER IS DISTINCT FROM 1
    THEN
        RAISE EXCEPTION
            'QA-07B.28 FAIL: Desactivacion';
    END IF;

    RAISE NOTICE 'QA-07B.27 a QA-07B.28 PASS';

END;
$$;

RESET ROLE;

DO $$
BEGIN

    -- QA-07B.29: Desactivacion logica.

    IF NOT EXISTS (
        SELECT 1
        FROM public.empleados
        WHERE correo =
            'ausente-imp@oval-travel.example'
        AND NOT activo
    )
    THEN
        RAISE EXCEPTION
            'QA-07B.29 FAIL: Registro no conservado';
    END IF;

    -- QA-07B.30: Administrador intacto.

    IF NOT EXISTS (
        SELECT 1
        FROM public.profiles p
        JOIN public.empleados e
            ON e.id = p.empleado_id
        WHERE p.id =
            current_setting('oval.qa.admin')::UUID
        AND p.rol = 'administrador'
        AND p.activo
        AND e.activo
    )
    THEN
        RAISE EXCEPTION
            'QA-07B.30 FAIL: Administrador alterado';
    END IF;

    RAISE NOTICE 'QA-07B.29 a QA-07B.30 PASS';

END;
$$;

-- =========================================
-- 6. SEGURIDAD DE IMPORTACIONES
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
DECLARE
    v_rechazado BOOLEAN := FALSE;
BEGIN

    -- QA-07B.31: Consultor sin permisos.

    BEGIN

        PERFORM
            public.previsualizar_importacion_colaboradores(
                '[
                    {
                        "nombre":"QA",
                        "correo":"qa@oval-travel.example"
                    }
                ]'::JSONB
            );

    EXCEPTION WHEN insufficient_privilege THEN
        v_rechazado := TRUE;
    END;

    IF NOT v_rechazado THEN
        RAISE EXCEPTION
            'QA-07B.31 FAIL: Consultor importa';
    END IF;

    RAISE NOTICE 'QA-07B.31 PASS';

END;
$$;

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
DECLARE
    v_rechazado BOOLEAN := FALSE;
BEGIN

    -- QA-07B.32: Gestor sin permisos de importacion.

    BEGIN

        PERFORM
            public.previsualizar_importacion_colaboradores(
                '[
                    {
                        "nombre":"QA",
                        "correo":"qa@oval-travel.example"
                    }
                ]'::JSONB
            );

    EXCEPTION WHEN insufficient_privilege THEN
        v_rechazado := TRUE;
    END;

    IF NOT v_rechazado THEN
        RAISE EXCEPTION
            'QA-07B.32 FAIL: Gestor importa';
    END IF;

    RAISE NOTICE 'QA-07B.32 PASS';

END;
$$;

-- =========================================
-- 7. RESULTADO FINAL
-- =========================================

RESET ROLE;

SELECT
    'QA-07B' AS bloque,
    'PASS' AS resultado,
    32 AS pruebas_superadas,
    'Importacion de colaboradores' AS descripcion;

ROLLBACK;
BEGIN;

-- OVAL TRAVEL
-- QA-07C: Documentos, usuarios y roles.
-- Version corregida.
-- Todas las modificaciones se revierten.

-- =========================================
-- 1. CONTEXTO
-- =========================================

SELECT set_config('oval.qa.admin', id::TEXT, TRUE)
FROM auth.users
WHERE email = 'admin@oval-travel.example';

SELECT set_config('oval.qa.gestor', id::TEXT, TRUE)
FROM auth.users
WHERE email = 'gestor@oval-travel.example';

SELECT set_config('oval.qa.consultor', id::TEXT, TRUE)
FROM auth.users
WHERE email = 'consultor01@oval-travel.example';

SELECT set_config('oval.qa.otro_consultor', id::TEXT, TRUE)
FROM auth.users
WHERE email = 'consultor02@oval-travel.example';

SELECT set_config('oval.qa.empleado', id::TEXT, TRUE)
FROM public.empleados
WHERE correo = 'consultor01@oval-travel.example';

SELECT set_config('oval.qa.otro_empleado', id::TEXT, TRUE)
FROM public.empleados
WHERE correo = 'consultor02@oval-travel.example';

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

-- =========================================
-- 2. DOCUMENTOS DE VIAJE
-- =========================================

DO $$
DECLARE

    v_empleado UUID :=
        current_setting('oval.qa.empleado')::UUID;

    v_hoy DATE :=
        timezone('America/Bogota', now())::DATE;

    v_pasaporte UUID;
    v_visa UUID;
    v_vencido UUID;
    v_actualizado UUID;

    v_doc RECORD;
    v_rechazado BOOLEAN;

BEGIN

    -- QA-07C.01: Crear pasaporte vigente.

    v_pasaporte := public.guardar_documento_viaje(
        v_empleado,
        NULL,
        'pasaporte',
        'QA-PAS-001',
        'Colombia',
        NULL,
        v_hoy + 730,
        'QA - Creacion de pasaporte'
    );

    IF v_pasaporte IS NULL THEN
        RAISE EXCEPTION
            'QA-07C.01 FAIL: Pasaporte no creado';
    END IF;

    PERFORM set_config(
        'oval.qa.pasaporte',
        v_pasaporte::TEXT,
        TRUE
    );

    -- QA-07C.02: Crear visa proxima a vencer.

    v_visa := public.guardar_documento_viaje(
        v_empleado,
        NULL,
        'visa',
        'QA-VISA-001',
        'Estados Unidos',
        'B1/B2',
        v_hoy + 90,
        'QA - Creacion de visa'
    );

    IF v_visa IS NULL THEN
        RAISE EXCEPTION
            'QA-07C.02 FAIL: Visa no creada';
    END IF;

    PERFORM set_config(
        'oval.qa.visa',
        v_visa::TEXT,
        TRUE
    );

    -- QA-07C.03: Registrar documento vencido.

    v_vencido := public.guardar_documento_viaje(
        v_empleado,
        NULL,
        'visa',
        'QA-VISA-002',
        'Canada',
        'Visitante',
        v_hoy - 10,
        'QA - Documento historico vencido'
    );

    IF v_vencido IS NULL THEN
        RAISE EXCEPTION
            'QA-07C.03 FAIL: Documento vencido';
    END IF;

    PERFORM set_config(
        'oval.qa.documento_vencido',
        v_vencido::TEXT,
        TRUE
    );

    -- QA-07C.04: Clasificar pasaporte vigente.

    SELECT * INTO v_doc
    FROM public.listar_documentos_viaje(
        v_empleado, FALSE
    )
    WHERE documento_id = v_pasaporte;

    IF NOT FOUND
        OR v_doc.estado IS DISTINCT FROM 'vigente'
        OR v_doc.dias_restantes IS DISTINCT FROM 730
    THEN
        RAISE EXCEPTION
            'QA-07C.04 FAIL: Estado vigente';
    END IF;

    -- QA-07C.05: Clasificar documento por vencer.

    SELECT * INTO v_doc
    FROM public.listar_documentos_viaje(
        v_empleado, FALSE
    )
    WHERE documento_id = v_visa;

    IF NOT FOUND
        OR v_doc.estado IS DISTINCT FROM 'por_vencer'
        OR v_doc.dias_restantes IS DISTINCT FROM 90
    THEN
        RAISE EXCEPTION
            'QA-07C.05 FAIL: Estado por vencer';
    END IF;

    -- QA-07C.06: Clasificar documento vencido.

    SELECT * INTO v_doc
    FROM public.listar_documentos_viaje(
        v_empleado, FALSE
    )
    WHERE documento_id = v_vencido;

    IF NOT FOUND
        OR v_doc.estado IS DISTINCT FROM 'vencido'
        OR v_doc.dias_restantes IS DISTINCT FROM -10
    THEN
        RAISE EXCEPTION
            'QA-07C.06 FAIL: Estado vencido';
    END IF;

    -- QA-07C.07: Pasaporte requiere vencimiento.

    v_rechazado := FALSE;

    BEGIN

        PERFORM public.guardar_documento_viaje(
            v_empleado,
            NULL,
            'pasaporte',
            'QA-PAS-INVALIDO',
            'Colombia',
            NULL,
            NULL,
            'QA - Pasaporte sin vencimiento'
        );

    EXCEPTION
        WHEN raise_exception OR check_violation THEN
            v_rechazado := TRUE;
    END;

    IF NOT v_rechazado THEN
        RAISE EXCEPTION
            'QA-07C.07 FAIL: Vencimiento obligatorio';
    END IF;

    -- QA-07C.08: Actualizar documento existente.
    -- CORREGIDO: conservar numero e identidad.
    -- Solo se modifica la fecha de vencimiento.

    v_actualizado := public.guardar_documento_viaje(
        v_empleado,
        v_pasaporte,
        'pasaporte',
        'QA-PAS-001',
        'Colombia',
        NULL,
        v_hoy + 1460,
        'QA - Renovacion de pasaporte'
    );

    IF v_actualizado IS DISTINCT FROM v_pasaporte
    THEN
        RAISE EXCEPTION
            'QA-07C.08 FAIL: Identidad del documento';
    END IF;

    -- QA-07C.09: Verificar actualizacion.
    -- CORREGIDO: el numero debe permanecer igual.

    SELECT * INTO v_doc
    FROM public.listar_documentos_viaje(
        v_empleado, FALSE
    )
    WHERE documento_id = v_pasaporte;

    IF NOT FOUND
        OR v_doc.numero
            IS DISTINCT FROM 'QA-PAS-001'
        OR v_doc.fecha_vencimiento
            IS DISTINCT FROM v_hoy + 1460
    THEN
        RAISE EXCEPTION
            'QA-07C.09 FAIL: Actualizacion documental';
    END IF;

    -- QA-07C.10: Desactivar documento vencido.

    PERFORM public.desactivar_documento_viaje(
        v_vencido,
        'QA - Documento sustituido'
    );

    IF EXISTS (
        SELECT 1
        FROM public.listar_documentos_viaje(
            v_empleado, FALSE
        )
        WHERE documento_id = v_vencido
    )
    THEN
        RAISE EXCEPTION
            'QA-07C.10 FAIL: Documento activo';
    END IF;

    -- QA-07C.11: Conservar documento historico.

    SELECT * INTO v_doc
    FROM public.listar_documentos_viaje(
        v_empleado, TRUE
    )
    WHERE documento_id = v_vencido;

    IF NOT FOUND
        OR v_doc.activo IS DISTINCT FROM FALSE
        OR v_doc.estado IS DISTINCT FROM 'inactivo'
    THEN
        RAISE EXCEPTION
            'QA-07C.11 FAIL: Historial documental';
    END IF;

    RAISE NOTICE 'QA-07C.01 a QA-07C.11 PASS';

END;
$$;

-- =========================================
-- 3. PRIVACIDAD DEL COLABORADOR
-- =========================================

RESET ROLE;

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

    v_empleado UUID :=
        current_setting('oval.qa.empleado')::UUID;

    v_pasaporte UUID :=
        current_setting('oval.qa.pasaporte')::UUID;

    v_visa UUID :=
        current_setting('oval.qa.visa')::UUID;

    v_rechazado BOOLEAN;

BEGIN

    -- QA-07C.12: Consultar documentos propios.

    IF (
        SELECT count(*)
        FROM public.listar_documentos_viaje(
            v_empleado, FALSE
        )
        WHERE documento_id IN (v_pasaporte, v_visa)
    ) <> 2
    THEN
        RAISE EXCEPTION
            'QA-07C.12 FAIL: Documentos propios';
    END IF;

    -- QA-07C.13: Impedir modificar pasaporte.
    -- Se conserva la identidad para comprobar
    -- exclusivamente la restriccion de permisos.

    v_rechazado := FALSE;

    BEGIN

        PERFORM public.guardar_documento_viaje(
            v_empleado,
            v_pasaporte,
            'pasaporte',
            'QA-PAS-001',
            'Colombia',
            NULL,
            CURRENT_DATE + 365,
            'QA - Modificacion no autorizada'
        );

    EXCEPTION WHEN insufficient_privilege THEN
        v_rechazado := TRUE;
    END;

    IF NOT v_rechazado THEN
        RAISE EXCEPTION
            'QA-07C.13 FAIL: Escritura documental';
    END IF;

    -- QA-07C.14: Impedir desactivar documentos.

    v_rechazado := FALSE;

    BEGIN

        PERFORM public.desactivar_documento_viaje(
            v_visa,
            'QA - Desactivacion no autorizada'
        );

    EXCEPTION WHEN insufficient_privilege THEN
        v_rechazado := TRUE;
    END;

    IF NOT v_rechazado THEN
        RAISE EXCEPTION
            'QA-07C.14 FAIL: Desactivacion documental';
    END IF;

    -- QA-07C.15: Impedir autoescalamiento de rol.

    v_rechazado := FALSE;

    BEGIN

        PERFORM public.cambiar_rol_usuario(
            current_setting('oval.qa.consultor')::UUID,
            'administrador',
            'QA - Escalamiento no autorizado'
        );

    EXCEPTION WHEN insufficient_privilege THEN
        v_rechazado := TRUE;
    END;

    IF NOT v_rechazado THEN
        RAISE EXCEPTION
            'QA-07C.15 FAIL: Escalamiento de privilegios';
    END IF;

    RAISE NOTICE 'QA-07C.12 a QA-07C.15 PASS';

END;
$$;

-- =========================================
-- 4. PRIVACIDAD ENTRE COLABORADORES
-- =========================================

RESET ROLE;

SELECT set_config(
    'request.jwt.claim.sub',
    current_setting('oval.qa.otro_consultor'),
    TRUE
);

SELECT set_config(
    'request.jwt.claims',
    jsonb_build_object(
        'sub',
            current_setting('oval.qa.otro_consultor'),
        'role', 'authenticated'
    )::TEXT,
    TRUE
);

SET LOCAL ROLE authenticated;

DO $$
DECLARE
    v_protegido BOOLEAN := FALSE;
BEGIN

    -- QA-07C.16: No consultar documentos ajenos.

    BEGIN

        v_protegido := NOT EXISTS (
            SELECT 1
            FROM public.listar_documentos_viaje(
                current_setting('oval.qa.empleado')::UUID,
                FALSE
            )
        );

    EXCEPTION WHEN insufficient_privilege THEN
        v_protegido := TRUE;
    END;

    IF NOT v_protegido THEN
        RAISE EXCEPTION
            'QA-07C.16 FAIL: Documentos ajenos visibles';
    END IF;

    RAISE NOTICE 'QA-07C.16 PASS';

END;
$$;

-- =========================================
-- 5. GESTOR SIN ADMINISTRACION DE ROLES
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
DECLARE
    v_rechazado BOOLEAN;
BEGIN

    -- QA-07C.17: Gestor no cambia roles.

    v_rechazado := FALSE;

    BEGIN

        PERFORM public.cambiar_rol_usuario(
            current_setting('oval.qa.consultor')::UUID,
            'gestor',
            'QA - Cambio no autorizado'
        );

    EXCEPTION WHEN insufficient_privilege THEN
        v_rechazado := TRUE;
    END;

    IF NOT v_rechazado THEN
        RAISE EXCEPTION
            'QA-07C.17 FAIL: Gestor cambia roles';
    END IF;

    -- QA-07C.18: Gestor no suspende cuentas.

    v_rechazado := FALSE;

    BEGIN

        PERFORM public.actualizar_estado_cuenta(
            current_setting('oval.qa.consultor')::UUID,
            FALSE,
            'QA - Suspension no autorizada'
        );

    EXCEPTION WHEN insufficient_privilege THEN
        v_rechazado := TRUE;
    END;

    IF NOT v_rechazado THEN
        RAISE EXCEPTION
            'QA-07C.18 FAIL: Gestor suspende cuentas';
    END IF;

    RAISE NOTICE 'QA-07C.17 a QA-07C.18 PASS';

END;
$$;

-- =========================================
-- 6. ADMINISTRACION DE USUARIOS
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
DECLARE

    v_usuario UUID :=
        current_setting('oval.qa.consultor')::UUID;

    v_admin UUID :=
        current_setting('oval.qa.admin')::UUID;

    v_rechazado BOOLEAN;

BEGIN

    -- QA-07C.19: Administrador cambia rol.

    PERFORM public.cambiar_rol_usuario(
        v_usuario,
        'gestor',
        'QA - Promocion temporal'
    );

    -- QA-07C.20: Proteger rol propio del admin.

    v_rechazado := FALSE;

    BEGIN

        PERFORM public.cambiar_rol_usuario(
            v_admin,
            'consultor',
            'QA - Cambio de rol propio'
        );

    EXCEPTION
        WHEN insufficient_privilege
          OR raise_exception
          OR check_violation THEN
            v_rechazado := TRUE;
    END;

    IF NOT v_rechazado THEN
        RAISE EXCEPTION
            'QA-07C.20 FAIL: Admin modifica rol propio';
    END IF;

    -- QA-07C.21: Impedir autosuspension.

    v_rechazado := FALSE;

    BEGIN

        PERFORM public.actualizar_estado_cuenta(
            v_admin,
            FALSE,
            'QA - Autosuspension'
        );

    EXCEPTION
        WHEN insufficient_privilege
          OR raise_exception
          OR check_violation THEN
            v_rechazado := TRUE;
    END;

    IF NOT v_rechazado THEN
        RAISE EXCEPTION
            'QA-07C.21 FAIL: Admin autosuspendido';
    END IF;

    RAISE NOTICE 'QA-07C.19 a QA-07C.21 PASS';

END;
$$;

RESET ROLE;

-- QA-07C.22: Rol actualizado en base de datos.

DO $$
BEGIN

    IF NOT EXISTS (
        SELECT 1
        FROM public.profiles
        WHERE id =
            current_setting('oval.qa.consultor')::UUID
        AND rol = 'gestor'
        AND activo
    )
    THEN
        RAISE EXCEPTION
            'QA-07C.22 FAIL: Rol no actualizado';
    END IF;

    RAISE NOTICE 'QA-07C.22 PASS';

END;
$$;

-- =========================================
-- 7. PERMISOS DEL NUEVO ROL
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

    -- QA-07C.23: Nuevo rol reconocido.

    IF private.rol_actual()
        IS DISTINCT FROM 'gestor'::public.rol_usuario

        OR private.es_gestor()
            IS DISTINCT FROM TRUE

        OR private.es_administrador()
            IS DISTINCT FROM FALSE
    THEN
        RAISE EXCEPTION
            'QA-07C.23 FAIL: Permisos del nuevo rol';
    END IF;

    RAISE NOTICE 'QA-07C.23 PASS';

END;
$$;

-- =========================================
-- 8. SUSPENSION DE CUENTA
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

SELECT public.actualizar_estado_cuenta(
    current_setting('oval.qa.consultor')::UUID,
    FALSE,
    'QA - Suspension temporal'
);

RESET ROLE;

DO $$
BEGIN

    -- QA-07C.24: Cuenta suspendida,
    -- empleado corporativo conservado.

    IF NOT EXISTS (
        SELECT 1
        FROM public.profiles p
        JOIN public.empleados e
            ON e.id = p.empleado_id
        WHERE p.id =
            current_setting('oval.qa.consultor')::UUID
        AND NOT p.activo
        AND e.activo
        AND p.rol = 'gestor'
    )
    THEN
        RAISE EXCEPTION
            'QA-07C.24 FAIL: Suspension de cuenta';
    END IF;

    RAISE NOTICE 'QA-07C.24 PASS';

END;
$$;

-- Simular una sesion previamente autenticada.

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

    -- QA-07C.25: Sesion suspendida sin permisos.

    IF private.empleado_actual() IS NOT NULL

        OR private.es_gestor()
            IS DISTINCT FROM FALSE
    THEN
        RAISE EXCEPTION
            'QA-07C.25 FAIL: Cuenta suspendida activa';
    END IF;

    -- QA-07C.26: Bloquear operaciones del usuario.

    BEGIN

        PERFORM private.exigir_usuario_activo();

    EXCEPTION WHEN insufficient_privilege THEN
        v_rechazado := TRUE;
    END;

    IF NOT v_rechazado THEN
        RAISE EXCEPTION
            'QA-07C.26 FAIL: Usuario suspendido opera';
    END IF;

    RAISE NOTICE 'QA-07C.25 a QA-07C.26 PASS';

END;
$$;

-- =========================================
-- 9. REACTIVACION Y RESTAURACION DEL ROL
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

SELECT public.actualizar_estado_cuenta(
    current_setting('oval.qa.consultor')::UUID,
    TRUE,
    'QA - Reactivacion de cuenta'
);

SELECT public.cambiar_rol_usuario(
    current_setting('oval.qa.consultor')::UUID,
    'consultor',
    'QA - Restauracion del rol original'
);

RESET ROLE;

DO $$
BEGIN

    -- QA-07C.27: Cuenta reactivada.

    IF NOT EXISTS (
        SELECT 1
        FROM public.profiles
        WHERE id =
            current_setting('oval.qa.consultor')::UUID
        AND activo
        AND rol = 'consultor'
    )
    THEN
        RAISE EXCEPTION
            'QA-07C.27 FAIL: Reactivacion';
    END IF;

    -- QA-07C.28: Identidad conservada.

    IF NOT EXISTS (
        SELECT 1
        FROM public.profiles p
        JOIN auth.users u
            ON u.id = p.id
        WHERE p.id =
            current_setting('oval.qa.consultor')::UUID
        AND p.empleado_id =
            current_setting('oval.qa.empleado')::UUID
        AND u.email_confirmed_at IS NOT NULL
    )
    THEN
        RAISE EXCEPTION
            'QA-07C.28 FAIL: Identidad alterada';
    END IF;

    -- QA-07C.29: Administrador conservado.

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
            'QA-07C.29 FAIL: Administrador alterado';
    END IF;

    RAISE NOTICE 'QA-07C.27 a QA-07C.29 PASS';

END;
$$;

-- =========================================
-- 10. AUDITORIA ADMINISTRATIVA
-- =========================================

DO $$
DECLARE

    v_empleado UUID :=
        current_setting('oval.qa.empleado')::UUID;

    v_admin UUID :=
        current_setting('oval.qa.admin')::UUID;

    v_gestor UUID :=
        current_setting('oval.qa.gestor')::UUID;

BEGIN

    -- QA-07C.30: Auditoria de creacion documental.

    IF (
        SELECT count(*)
        FROM public.historial_administrativo
        WHERE empleado_id = v_empleado
        AND actor_id = v_gestor
        AND accion = 'documento_creado'
        AND motivo LIKE 'QA - %'
    ) <> 3
    THEN
        RAISE EXCEPTION
            'QA-07C.30 FAIL: Auditoria de creacion';
    END IF;

    -- QA-07C.31: Auditoria de actualizacion.

    IF (
        SELECT count(*)
        FROM public.historial_administrativo
        WHERE empleado_id = v_empleado
        AND actor_id = v_gestor
        AND accion = 'documento_actualizado'
        AND motivo = 'QA - Renovacion de pasaporte'
    ) <> 1
    THEN
        RAISE EXCEPTION
            'QA-07C.31 FAIL: Auditoria de actualizacion';
    END IF;

    -- QA-07C.32: Auditoria de desactivacion.

    IF (
        SELECT count(*)
        FROM public.historial_administrativo
        WHERE empleado_id = v_empleado
        AND actor_id = v_gestor
        AND accion = 'documento_desactivado'
        AND motivo = 'QA - Documento sustituido'
    ) <> 1
    THEN
        RAISE EXCEPTION
            'QA-07C.32 FAIL: Auditoria de desactivacion';
    END IF;

    -- QA-07C.33: Auditoria de cambios de rol.

    IF (
        SELECT count(*)
        FROM public.historial_administrativo
        WHERE empleado_id = v_empleado
        AND actor_id = v_admin
        AND accion = 'cambio_rol'
        AND motivo IN (
            'QA - Promocion temporal',
            'QA - Restauracion del rol original'
        )
    ) <> 2
    THEN
        RAISE EXCEPTION
            'QA-07C.33 FAIL: Auditoria de roles';
    END IF;

    -- QA-07C.34: Auditoria de suspension.

    IF (
        SELECT count(*)
        FROM public.historial_administrativo
        WHERE empleado_id = v_empleado
        AND actor_id = v_admin
        AND accion = 'suspension_cuenta'
        AND motivo = 'QA - Suspension temporal'
    ) <> 1
    THEN
        RAISE EXCEPTION
            'QA-07C.34 FAIL: Auditoria de suspension';
    END IF;

    -- QA-07C.35: Auditoria de reactivacion.

    IF (
        SELECT count(*)
        FROM public.historial_administrativo
        WHERE empleado_id = v_empleado
        AND actor_id = v_admin
        AND accion = 'reactivacion_cuenta'
        AND motivo = 'QA - Reactivacion de cuenta'
    ) <> 1
    THEN
        RAISE EXCEPTION
            'QA-07C.35 FAIL: Auditoria de reactivacion';
    END IF;

    -- QA-07C.36: No registrar numeros de
    -- documentos sensibles en la auditoria.

    IF EXISTS (
        SELECT 1
        FROM public.historial_administrativo
        WHERE empleado_id = v_empleado
        AND accion IN (
            'documento_creado',
            'documento_actualizado',
            'documento_desactivado'
        )
        AND (
            COALESCE(datos_anteriores::TEXT, '')
                LIKE '%QA-PAS-001%'

            OR COALESCE(datos_nuevos::TEXT, '')
                LIKE '%QA-PAS-001%'

            OR COALESCE(datos_anteriores::TEXT, '')
                LIKE '%QA-VISA-00%'

            OR COALESCE(datos_nuevos::TEXT, '')
                LIKE '%QA-VISA-00%'
        )
    )
    THEN
        RAISE EXCEPTION
            'QA-07C.36 FAIL: Datos sensibles en auditoria';
    END IF;

    RAISE NOTICE 'QA-07C.30 a QA-07C.36 PASS';

END;
$$;

-- =========================================
-- 11. RESULTADO FINAL
-- =========================================

RESET ROLE;

SELECT
    'QA-07C' AS bloque,
    'PASS' AS resultado,
    36 AS pruebas_superadas,
    'Documentos, usuarios, roles y auditoria'
        AS descripcion;

ROLLBACK;
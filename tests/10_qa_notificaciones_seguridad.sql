BEGIN;

-- OVAL TRAVEL
-- QA-08: Notificaciones y seguridad.
-- Datos sinteticos. Sin cambios permanentes.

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

-- =========================================
-- 2. CONFIGURACION DE SEGURIDAD
-- =========================================

DO $$
BEGIN

    -- QA-08.01: Bucket privado.

    IF NOT EXISTS (
        SELECT 1
        FROM storage.buckets
        WHERE id = 'reservas-privadas'
        AND NOT public
    ) THEN
        RAISE EXCEPTION
            'QA-08.01 FAIL: Bucket no privado';
    END IF;

    -- QA-08.02: Limite de almacenamiento.

    IF NOT EXISTS (
        SELECT 1
        FROM storage.buckets
        WHERE id = 'reservas-privadas'
        AND file_size_limit = 20971520
    ) THEN
        RAISE EXCEPTION
            'QA-08.02 FAIL: Limite de archivo';
    END IF;

    -- QA-08.03: Solo PDF.

    IF NOT EXISTS (
        SELECT 1
        FROM storage.buckets
        WHERE id = 'reservas-privadas'
        AND allowed_mime_types =
            ARRAY['application/pdf']::TEXT[]
    ) THEN
        RAISE EXCEPTION
            'QA-08.03 FAIL: Formatos permitidos';
    END IF;

    -- QA-08.04: RLS en almacenamiento.

    IF NOT EXISTS (
        SELECT 1
        FROM pg_class c
        JOIN pg_namespace n
            ON n.oid = c.relnamespace
        WHERE n.nspname = 'storage'
        AND c.relname = 'objects'
        AND c.relrowsecurity
    ) THEN
        RAISE EXCEPTION
            'QA-08.04 FAIL: Storage sin RLS';
    END IF;

    -- QA-08.05: Automatizacion activa.

    IF NOT EXISTS (
        SELECT 1
        FROM cron.job
        WHERE jobname = 'oval-travel-alertas'
        AND active
        AND schedule = '*/30 * * * *'
        AND command ILIKE
            '%private.ejecutar_motor_alertas()%'
    ) THEN
        RAISE EXCEPTION
            'QA-08.05 FAIL: Automatizacion';
    END IF;

    -- QA-08.06: Ejecucion automatica exitosa.

    IF NOT EXISTS (
        SELECT 1
        FROM cron.job_run_details r
        JOIN cron.job j
            ON j.jobid = r.jobid
        WHERE j.jobname = 'oval-travel-alertas'
        AND r.status = 'succeeded'
    ) THEN
        RAISE EXCEPTION
            'QA-08.06 FAIL: Sin ejecuciones exitosas';
    END IF;

    -- QA-08.07: RLS en tablas publicas.

    IF EXISTS (
        SELECT 1
        FROM pg_class c
        JOIN pg_namespace n
            ON n.oid = c.relnamespace
        WHERE n.nspname = 'public'
        AND c.relkind IN ('r', 'p')
        AND NOT c.relrowsecurity
    ) THEN
        RAISE EXCEPTION
            'QA-08.07 FAIL: Tabla publica sin RLS';
    END IF;

    -- QA-08.08: Sin lectura directa de datos sensibles.

    IF EXISTS (
        SELECT 1
        FROM pg_class c
        JOIN pg_namespace n
            ON n.oid = c.relnamespace
        WHERE n.nspname = 'public'
        AND c.relkind IN ('r', 'p')
        AND c.relname IN (
            'empleados',
            'profiles',
            'documentos_viaje',
            'solicitudes',
            'servicios',
            'solicitud_viajeros',
            'servicio_viajeros',
            'reservas',
            'reserva_servicios',
            'reserva_servicio_viajeros',
            'movimientos_costos',
            'adjuntos',
            'historial_solicitudes',
            'historial_importaciones',
            'historial_administrativo'
        )
        AND (
            has_any_column_privilege(
                'authenticated', c.oid, 'SELECT'
            )
            OR has_any_column_privilege(
                'anon', c.oid, 'SELECT'
            )
        )
    ) THEN
        RAISE EXCEPTION
            'QA-08.08 FAIL: Lectura directa sensible';
    END IF;

    RAISE NOTICE 'QA-08.01 a QA-08.08 PASS';

END;
$$;

-- =========================================
-- 3. DOCUMENTOS SINTETICOS
-- =========================================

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

    v_empleado UUID :=
        current_setting('oval.qa.empleado')::UUID;

    v_hoy DATE :=
        timezone('America/Bogota', now())::DATE;

    v_id UUID;

BEGIN

    -- Documento exactamente en el limite de 180 dias.

    v_id := public.guardar_documento_viaje(
        v_empleado,
        NULL,
        'pasaporte',
        'QA08-PAS-180',
        'Colombia',
        NULL,
        v_hoy + 180,
        'QA08 - Limite de alerta'
    );

    PERFORM set_config(
        'oval.qa.doc180', v_id::TEXT, TRUE
    );

    -- Documento fuera del limite.

    v_id := public.guardar_documento_viaje(
        v_empleado,
        NULL,
        'visa',
        'QA08-VISA-181',
        'Estados Unidos',
        'B1/B2',
        v_hoy + 181,
        'QA08 - Fuera de alerta'
    );

    PERFORM set_config(
        'oval.qa.doc181', v_id::TEXT, TRUE
    );

    -- Documento vencido.

    v_id := public.guardar_documento_viaje(
        v_empleado,
        NULL,
        'visa',
        'QA08-VISA-VENCIDA',
        'Canada',
        'Visitante',
        v_hoy - 1,
        'QA08 - Documento vencido'
    );

    PERFORM set_config(
        'oval.qa.docvencido', v_id::TEXT, TRUE
    );

    -- Documento que vence hoy.

    v_id := public.guardar_documento_viaje(
        v_empleado,
        NULL,
        'visa',
        'QA08-VISA-HOY',
        'Mexico',
        'Visitante',
        v_hoy,
        'QA08 - Vencimiento hoy'
    );

    PERFORM set_config(
        'oval.qa.dochoy', v_id::TEXT, TRUE
    );

    -- Documento sin vencimiento registrado.

    v_id := public.guardar_documento_viaje(
        v_empleado,
        NULL,
        'visa',
        'QA08-VISA-SIN-FECHA',
        'Chile',
        'Visitante',
        NULL,
        'QA08 - Sin vencimiento'
    );

    PERFORM set_config(
        'oval.qa.docsinfecha', v_id::TEXT, TRUE
    );

    -- Documento inactivo.

    v_id := public.guardar_documento_viaje(
        v_empleado,
        NULL,
        'visa',
        'QA08-VISA-INACTIVA',
        'Brasil',
        'Visitante',
        v_hoy - 30,
        'QA08 - Documento inactivo'
    );

    PERFORM public.desactivar_documento_viaje(
        v_id,
        'QA08 - Desactivacion documental'
    );

    PERFORM set_config(
        'oval.qa.docinactivo', v_id::TEXT, TRUE
    );

END;
$$;

RESET ROLE;

-- =========================================
-- 4. MOTOR DE ALERTAS DOCUMENTALES
-- =========================================

SELECT private.generar_alertas_documentales();

DO $$
DECLARE

    v_doc180 UUID :=
        current_setting('oval.qa.doc180')::UUID;

    v_doc181 UUID :=
        current_setting('oval.qa.doc181')::UUID;

    v_vencido UUID :=
        current_setting('oval.qa.docvencido')::UUID;

    v_hoy UUID :=
        current_setting('oval.qa.dochoy')::UUID;

    v_sinfecha UUID :=
        current_setting('oval.qa.docsinfecha')::UUID;

    v_inactivo UUID :=
        current_setting('oval.qa.docinactivo')::UUID;

    v_consultor UUID :=
        current_setting('oval.qa.consultor')::UUID;

    v_admin UUID :=
        current_setting('oval.qa.admin')::UUID;

    v_gestor UUID :=
        current_setting('oval.qa.gestor')::UUID;

    v_antes BIGINT;
    v_despues BIGINT;

BEGIN

    -- QA-08.09: Alerta a 180 dias.

    IF NOT EXISTS (
        SELECT 1
        FROM public.notificaciones
        WHERE documento_id = v_doc180
        AND tipo = 'documento_por_vencer'
        AND destinatario_id = v_consultor
    ) THEN
        RAISE EXCEPTION
            'QA-08.09 FAIL: Limite de 180 dias';
    END IF;

    -- QA-08.10: Sin alerta a 181 dias.

    IF EXISTS (
        SELECT 1
        FROM public.notificaciones
        WHERE documento_id = v_doc181
    ) THEN
        RAISE EXCEPTION
            'QA-08.10 FAIL: Alerta anticipada';
    END IF;

    -- QA-08.11: Documento vencido.

    IF NOT EXISTS (
        SELECT 1
        FROM public.notificaciones
        WHERE documento_id = v_vencido
        AND tipo = 'documento_vencido'
        AND destinatario_id = v_consultor
    ) THEN
        RAISE EXCEPTION
            'QA-08.11 FAIL: Alerta de vencimiento';
    END IF;

    -- QA-08.12: Documento que vence hoy.

    IF NOT EXISTS (
        SELECT 1
        FROM public.notificaciones
        WHERE documento_id = v_hoy
        AND tipo = 'documento_por_vencer'
        AND destinatario_id = v_consultor
    ) THEN
        RAISE EXCEPTION
            'QA-08.12 FAIL: Vencimiento hoy';
    END IF;

    -- QA-08.13: Sin fecha, sin alerta.

    IF EXISTS (
        SELECT 1
        FROM public.notificaciones
        WHERE documento_id = v_sinfecha
    ) THEN
        RAISE EXCEPTION
            'QA-08.13 FAIL: Alerta sin vencimiento';
    END IF;

    -- QA-08.14: Documento inactivo sin alerta.

    IF EXISTS (
        SELECT 1
        FROM public.notificaciones
        WHERE documento_id = v_inactivo
    ) THEN
        RAISE EXCEPTION
            'QA-08.14 FAIL: Alerta documento inactivo';
    END IF;

    -- QA-08.15: Gestor recibe alerta.

    IF (
        SELECT count(*)
        FROM public.notificaciones
        WHERE documento_id IN (
            v_doc180, v_vencido, v_hoy
        )
        AND destinatario_id = v_gestor
    ) <> 3 THEN
        RAISE EXCEPTION
            'QA-08.15 FAIL: Destinatario gestor';
    END IF;

    -- QA-08.16: Administrador recibe alerta.

    IF (
        SELECT count(*)
        FROM public.notificaciones
        WHERE documento_id IN (
            v_doc180, v_vencido, v_hoy
        )
        AND destinatario_id = v_admin
    ) <> 3 THEN
        RAISE EXCEPTION
            'QA-08.16 FAIL: Destinatario administrador';
    END IF;

    -- QA-08.17: Consultores ajenos excluidos.

    IF EXISTS (
        SELECT 1
        FROM public.notificaciones
        WHERE documento_id IN (
            v_doc180, v_vencido, v_hoy
        )
        AND destinatario_id NOT IN (
            v_consultor, v_admin, v_gestor
        )
    ) THEN
        RAISE EXCEPTION
            'QA-08.17 FAIL: Destinatario no autorizado';
    END IF;

    -- QA-08.18: No exponer numeros documentales.

    IF EXISTS (
        SELECT 1
        FROM public.notificaciones
        WHERE documento_id IN (
            v_doc180, v_vencido, v_hoy
        )
        AND (
            titulo ILIKE '%QA08-PAS-%'
            OR mensaje ILIKE '%QA08-PAS-%'
            OR titulo ILIKE '%QA08-VISA-%'
            OR mensaje ILIKE '%QA08-VISA-%'
        )
    ) THEN
        RAISE EXCEPTION
            'QA-08.18 FAIL: Datos sensibles en alertas';
    END IF;

    -- QA-08.19: Idempotencia.

    SELECT count(*)
    INTO v_antes
    FROM public.notificaciones
    WHERE documento_id IN (
        v_doc180, v_vencido, v_hoy
    );

    PERFORM private.generar_alertas_documentales();

    SELECT count(*)
    INTO v_despues
    FROM public.notificaciones
    WHERE documento_id IN (
        v_doc180, v_vencido, v_hoy
    );

    IF v_antes <> v_despues THEN
        RAISE EXCEPTION
            'QA-08.19 FAIL: Alertas duplicadas';
    END IF;

    -- QA-08.20: Alertas inicialmente no leidas.

    IF EXISTS (
        SELECT 1
        FROM public.notificaciones
        WHERE documento_id IN (
            v_doc180, v_vencido, v_hoy
        )
        AND leida_at IS NOT NULL
    ) THEN
        RAISE EXCEPTION
            'QA-08.20 FAIL: Estado inicial de lectura';
    END IF;

    RAISE NOTICE 'QA-08.09 a QA-08.20 PASS';

END;
$$;

-- Guardar una notificacion propia.

SELECT set_config(
    'oval.qa.notificacion_propia',
    id::TEXT,
    TRUE
)
FROM public.notificaciones
WHERE documento_id =
    current_setting('oval.qa.doc180')::UUID
AND destinatario_id =
    current_setting('oval.qa.consultor')::UUID;

-- Guardar una notificacion ajena.

SELECT set_config(
    'oval.qa.notificacion_ajena',
    id::TEXT,
    TRUE
)
FROM public.notificaciones
WHERE documento_id =
    current_setting('oval.qa.doc180')::UUID
AND destinatario_id =
    current_setting('oval.qa.gestor')::UUID;

-- =========================================
-- 5. BANDEJA PERSONAL DE NOTIFICACIONES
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

    v_propia UUID :=
        current_setting(
            'oval.qa.notificacion_propia'
        )::UUID;

    v_ajena UUID :=
        current_setting(
            'oval.qa.notificacion_ajena'
        )::UUID;

    v_antes BIGINT;
    v_despues BIGINT;

BEGIN

    -- QA-08.21: Notificacion propia visible.

    IF NOT EXISTS (
        SELECT 1
        FROM public.listar_mis_notificaciones(
            FALSE, NULL, 100, 0
        )
        WHERE notificacion_id = v_propia
    ) THEN
        RAISE EXCEPTION
            'QA-08.21 FAIL: Notificacion propia';
    END IF;

    -- QA-08.22: Notificacion ajena no visible.

    IF EXISTS (
        SELECT 1
        FROM public.listar_mis_notificaciones(
            FALSE, NULL, 100, 0
        )
        WHERE notificacion_id = v_ajena
    ) THEN
        RAISE EXCEPTION
            'QA-08.22 FAIL: Notificacion ajena';
    END IF;

    -- QA-08.23: Conteo de no leidas.

    v_antes :=
        public.contar_notificaciones_no_leidas();

    IF v_antes < 3 THEN
        RAISE EXCEPTION
            'QA-08.23 FAIL: Conteo inicial';
    END IF;

    -- QA-08.24: Filtro de no leidas.

    IF NOT EXISTS (
        SELECT 1
        FROM public.listar_mis_notificaciones(
            TRUE, NULL, 100, 0
        )
        WHERE notificacion_id = v_propia
    ) THEN
        RAISE EXCEPTION
            'QA-08.24 FAIL: Filtro no leidas';
    END IF;

    -- QA-08.25: Filtro por tipo.

    IF EXISTS (
        SELECT 1
        FROM public.listar_mis_notificaciones(
            FALSE,
            'documento_vencido',
            100,
            0
        )
        WHERE tipo <> 'documento_vencido'
    )

    OR NOT EXISTS (
        SELECT 1
        FROM public.listar_mis_notificaciones(
            FALSE,
            'documento_vencido',
            100,
            0
        )
        WHERE documento_id =
            current_setting(
                'oval.qa.docvencido'
            )::UUID
    ) THEN
        RAISE EXCEPTION
            'QA-08.25 FAIL: Filtro por tipo';
    END IF;

    -- QA-08.26: Marcar como leida.

    PERFORM public.marcar_notificacion_leida(
        v_propia
    );

    IF NOT EXISTS (
        SELECT 1
        FROM public.listar_mis_notificaciones(
            FALSE, NULL, 100, 0
        )
        WHERE notificacion_id = v_propia
        AND leida_at IS NOT NULL
    ) THEN
        RAISE EXCEPTION
            'QA-08.26 FAIL: Marcar como leida';
    END IF;

    -- QA-08.27: Actualizar contador.

    v_despues :=
        public.contar_notificaciones_no_leidas();

    IF v_despues IS DISTINCT FROM v_antes - 1
    THEN
        RAISE EXCEPTION
            'QA-08.27 FAIL: Contador no actualizado';
    END IF;

    -- QA-08.28: Lectura idempotente.

    PERFORM public.marcar_notificacion_leida(
        v_propia
    );

    IF public.contar_notificaciones_no_leidas()
        IS DISTINCT FROM v_despues
    THEN
        RAISE EXCEPTION
            'QA-08.28 FAIL: Lectura duplicada';
    END IF;

    -- QA-08.29: No aparece entre no leidas.

    IF EXISTS (
        SELECT 1
        FROM public.listar_mis_notificaciones(
            TRUE, NULL, 100, 0
        )
        WHERE notificacion_id = v_propia
    ) THEN
        RAISE EXCEPTION
            'QA-08.29 FAIL: Filtro de lectura';
    END IF;

    -- Intentar marcar una notificacion ajena.
    -- Se admite rechazo o ausencia de modificacion.

    BEGIN

        PERFORM public.marcar_notificacion_leida(
            v_ajena
        );

    EXCEPTION
        WHEN insufficient_privilege
          OR raise_exception THEN
            NULL;
    END;

    -- QA-08.30: Marcar todas como leidas.

    PERFORM public.marcar_todas_notificaciones_leidas();

    IF public.contar_notificaciones_no_leidas()
        IS DISTINCT FROM 0::BIGINT
    THEN
        RAISE EXCEPTION
            'QA-08.30 FAIL: Lectura masiva';
    END IF;

    RAISE NOTICE 'QA-08.21 a QA-08.30 PASS';

END;
$$;

RESET ROLE;

DO $$
BEGIN

    -- QA-08.31: Notificacion ajena intacta.

    IF NOT EXISTS (
        SELECT 1
        FROM public.notificaciones
        WHERE id =
            current_setting(
                'oval.qa.notificacion_ajena'
            )::UUID
        AND leida_at IS NULL
    ) THEN
        RAISE EXCEPTION
            'QA-08.31 FAIL: Lectura ajena modificada';
    END IF;

    RAISE NOTICE 'QA-08.31 PASS';

END;
$$;

-- =========================================
-- 6. PROTECCION DE IDENTIDAD CORPORATIVA
-- =========================================

DO $$
DECLARE
    v_rechazado BOOLEAN := FALSE;
BEGIN

    -- QA-08.32: Impedir cambiar correo vinculado.

    BEGIN

        UPDATE auth.users
        SET email =
            'qa08-cambio@oval-travel.example'
        WHERE id =
            current_setting('oval.qa.consultor')::UUID;

    EXCEPTION WHEN insufficient_privilege THEN
        v_rechazado := TRUE;
    END;

    IF NOT v_rechazado THEN
        RAISE EXCEPTION
            'QA-08.32 FAIL: Cambio de identidad';
    END IF;

    -- QA-08.33: Identidad original intacta.

    IF NOT EXISTS (
        SELECT 1
        FROM auth.users u
        JOIN public.profiles p
            ON p.id = u.id
        JOIN public.empleados e
            ON e.id = p.empleado_id
        WHERE u.id =
            current_setting('oval.qa.consultor')::UUID
        AND u.email =
            'consultor01@oval-travel.example'
        AND e.correo = u.email
        AND p.activo
        AND e.activo
    ) THEN
        RAISE EXCEPTION
            'QA-08.33 FAIL: Identidad inconsistente';
    END IF;

    RAISE NOTICE 'QA-08.32 a QA-08.33 PASS';

END;
$$;

-- =========================================
-- 7. MOTOR CENTRAL Y TEMPORALIDAD
-- =========================================

DO $$
DECLARE

    v_resultado JSONB;

    v_fecha DATE :=
        timezone('America/Bogota', now())::DATE;

BEGIN

    -- QA-08.34: Conversion horaria correcta.

    IF private.instante_salida_vuelo(
        DATE '2030-06-15',
        TIME '10:00:00',
        'America/Bogota'
    ) IS DISTINCT FROM
        TIMESTAMPTZ '2030-06-15 15:00:00+00'
    THEN
        RAISE EXCEPTION
            'QA-08.34 FAIL: Conversion horaria';
    END IF;

    -- QA-08.35: Hora ausente.

    IF private.instante_salida_vuelo(
        v_fecha,
        NULL,
        'America/Bogota'
    ) IS NOT NULL THEN
        RAISE EXCEPTION
            'QA-08.35 FAIL: Hora ausente';
    END IF;

    -- QA-08.36: Zona horaria invalida.

    IF private.instante_salida_vuelo(
        v_fecha,
        TIME '10:00:00',
        'Zona/Inexistente'
    ) IS NOT NULL THEN
        RAISE EXCEPTION
            'QA-08.36 FAIL: Zona horaria invalida';
    END IF;

    -- QA-08.37: Ejecucion integral del motor.

    v_resultado :=
        private.ejecutar_motor_alertas();

    IF v_resultado->>'estado'
        IS DISTINCT FROM 'completado'
    THEN
        RAISE EXCEPTION
            'QA-08.37 FAIL: Motor central %',
            v_resultado;
    END IF;

    -- QA-08.38: Consistencia del resumen.

    IF (v_resultado->>'total')::INTEGER
        IS DISTINCT FROM (
            (v_resultado->>'alertas_documentales')::INTEGER
            + (v_resultado->>'alertas_viajes')::INTEGER
            + (v_resultado->>'alertas_urgentes')::INTEGER
        )
    THEN
        RAISE EXCEPTION
            'QA-08.38 FAIL: Resumen del motor';
    END IF;

    -- QA-08.39: Segunda ejecucion sin duplicados.

    v_resultado :=
        private.ejecutar_motor_alertas();

    IF (v_resultado->>'total')::INTEGER
        IS DISTINCT FROM 0
    THEN
        RAISE EXCEPTION
            'QA-08.39 FAIL: Motor no idempotente %',
            v_resultado;
    END IF;

    RAISE NOTICE 'QA-08.34 a QA-08.39 PASS';

END;
$$;

-- =========================================
-- 8. SEGURIDAD DE FUNCIONES
-- =========================================

DO $$
BEGIN

    -- QA-08.40: Motor privado no ejecutable
    -- por usuarios autenticados.

    IF has_function_privilege(
        'authenticated',
        'private.ejecutar_motor_alertas()',
        'EXECUTE'
    ) THEN
        RAISE EXCEPTION
            'QA-08.40 FAIL: Motor expuesto';
    END IF;

    -- QA-08.41: Generadores no expuestos.

    IF EXISTS (
        SELECT 1
        FROM pg_proc p
        JOIN pg_namespace n
            ON n.oid = p.pronamespace
        WHERE n.nspname = 'private'
        AND p.proname IN (
            'generar_alertas_documentales',
            'generar_alertas_viajes',
            'generar_alertas_urgentes'
        )
        AND (
            has_function_privilege(
                'authenticated', p.oid, 'EXECUTE'
            )
            OR has_function_privilege(
                'anon', p.oid, 'EXECUTE'
            )
        )
    ) THEN
        RAISE EXCEPTION
            'QA-08.41 FAIL: Generadores expuestos';
    END IF;

    -- QA-08.42: Usuario anonimo sin acceso
    -- a las funciones personales de notificacion.

    IF EXISTS (
        SELECT 1
        FROM pg_proc p
        JOIN pg_namespace n
            ON n.oid = p.pronamespace
        WHERE n.nspname = 'public'
        AND p.proname IN (
            'listar_mis_notificaciones',
            'contar_notificaciones_no_leidas',
            'marcar_notificacion_leida',
            'marcar_todas_notificaciones_leidas'
        )
        AND has_function_privilege(
            'anon', p.oid, 'EXECUTE'
        )
    ) THEN
        RAISE EXCEPTION
            'QA-08.42 FAIL: Funciones anonimas';
    END IF;

    RAISE NOTICE 'QA-08.40 a QA-08.42 PASS';

END;
$$;

-- =========================================
-- 9. PRIVACIDAD DIRECTA DE NOTIFICACIONES
-- =========================================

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
BEGIN

    -- QA-08.43: RLS impide lectura ajena directa.

    IF EXISTS (
        SELECT 1
        FROM public.notificaciones
        WHERE destinatario_id <>
            current_setting(
                'oval.qa.otro_consultor'
            )::UUID
    ) THEN
        RAISE EXCEPTION
            'QA-08.43 FAIL: RLS notificaciones';
    END IF;

    -- QA-08.44: RPC no expone alertas ajenas.

    IF EXISTS (
        SELECT 1
        FROM public.listar_mis_notificaciones(
            FALSE, NULL, 100, 0
        )
        WHERE documento_id IN (
            current_setting('oval.qa.doc180')::UUID,
            current_setting('oval.qa.docvencido')::UUID,
            current_setting('oval.qa.dochoy')::UUID
        )
    ) THEN
        RAISE EXCEPTION
            'QA-08.44 FAIL: RPC expone alertas';
    END IF;

    RAISE NOTICE 'QA-08.43 a QA-08.44 PASS';

END;
$$;

-- =========================================
-- 10. RESULTADO FINAL
-- =========================================

RESET ROLE;

SELECT
    'QA-08' AS bloque,
    'PASS' AS resultado,
    44 AS pruebas_superadas,
    'Notificaciones, automatizacion y seguridad'
        AS descripcion;

ROLLBACK;
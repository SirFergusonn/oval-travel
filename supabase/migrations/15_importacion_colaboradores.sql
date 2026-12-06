BEGIN;

-- OVAL TRAVEL
-- 15_importacion_colaboradores.sql

-- =========================================
-- 1. NORMALIZACION DEL MAESTRO
-- =========================================

CREATE OR REPLACE FUNCTION
private.normalizar_colaboradores(
    p_registros JSONB
)
RETURNS TABLE (
    fila BIGINT,
    nombre TEXT,
    correo TEXT,
    tipo_documento TEXT,
    numero_documento TEXT,
    fecha_nacimiento_texto TEXT,
    nacionalidad TEXT,
    celular TEXT
)
LANGUAGE plpgsql
IMMUTABLE
SET search_path = ''
AS $$
BEGIN

    IF jsonb_typeof(p_registros)
        IS DISTINCT FROM 'array'
    THEN
        RAISE EXCEPTION
            'Formato de registros invalido';
    END IF;

    IF jsonb_array_length(p_registros) = 0
       OR jsonb_array_length(p_registros) > 10000
       OR octet_length(p_registros::TEXT) > 5000000
    THEN
        RAISE EXCEPTION
            'Cantidad o tamano de registros invalido';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM jsonb_array_elements(p_registros) a
        WHERE jsonb_typeof(a.value)
            IS DISTINCT FROM 'object'
    ) THEN
        RAISE EXCEPTION
            'Existen filas con formato invalido';
    END IF;

    RETURN QUERY

    SELECT

        a.ordinality,

        NULLIF(trim(a.value->>'nombre'), ''),

        NULLIF(
            lower(trim(a.value->>'correo')),
            ''
        ),

        NULLIF(
            upper(trim(a.value->>'tipo_documento')),
            ''
        ),

        NULLIF(
            trim(a.value->>'numero_documento'),
            ''
        ),

        NULLIF(
            trim(a.value->>'fecha_nacimiento'),
            ''
        ),

        NULLIF(
            trim(a.value->>'nacionalidad'),
            ''
        ),

        NULLIF(trim(a.value->>'celular'), '')

    FROM jsonb_array_elements(p_registros)
        WITH ORDINALITY AS a(value, ordinality);

END;
$$;

-- =========================================
-- 2. VALIDACION SEGURA DE FECHAS
-- =========================================

CREATE OR REPLACE FUNCTION
private.fecha_iso_valida(
    p_fecha TEXT
)
RETURNS BOOLEAN
LANGUAGE plpgsql
IMMUTABLE
SET search_path = ''
AS $$
DECLARE

    v_fecha DATE;

BEGIN

    IF p_fecha IS NULL THEN
        RETURN TRUE;
    END IF;

    IF p_fecha !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
    THEN
        RETURN FALSE;
    END IF;

    BEGIN

        v_fecha := p_fecha::DATE;

        RETURN isfinite(v_fecha)
            AND to_char(v_fecha, 'YYYY-MM-DD')
                = p_fecha;

    EXCEPTION
        WHEN invalid_datetime_format
          OR datetime_field_overflow
        THEN
            RETURN FALSE;

    END;

END;
$$;

-- =========================================
-- 3. HUELLA DEL MAESTRO VIGENTE
-- =========================================

CREATE OR REPLACE FUNCTION
private.huella_maestro_colaboradores()
RETURNS TEXT
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT encode(

        sha256(

            convert_to(

                COALESCE(

                    jsonb_agg(

                        jsonb_build_array(
                            e.id,
                            e.nombre,
                            e.correo,
                            e.tipo_documento,
                            e.numero_documento,
                            e.fecha_nacimiento,
                            e.nacionalidad,
                            e.celular,
                            e.activo,
                            p.id,
                            p.rol,
                            p.activo
                        )

                        ORDER BY e.id

                    )::TEXT,

                    '[]'

                ),

                'UTF8'

            )

        ),

        'hex'

    )

    FROM public.empleados e

    LEFT JOIN public.profiles p
      ON p.empleado_id = e.id;
$$;

-- =========================================
-- 4. VISTA PREVIA Y VALIDACION
-- =========================================

CREATE OR REPLACE FUNCTION
public.previsualizar_importacion_colaboradores(
    p_registros JSONB
)
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE

    v_errores JSONB;

    v_detalle JSONB;

    v_ausentes JSONB;

    v_resumen JSONB;

    v_huella TEXT;

BEGIN

    PERFORM private.exigir_administrador();

    WITH normalizados AS (

        SELECT *
        FROM private.normalizar_colaboradores(
            p_registros
        )

    ),

    clasificados AS (

        SELECT

            n.*,

            CASE

                WHEN n.nombre IS NULL
                THEN 'Nombre obligatorio'

                WHEN length(n.nombre) > 250
                THEN 'Nombre demasiado largo'

                WHEN n.correo IS NULL
                THEN 'Correo obligatorio'

                WHEN length(n.correo) > 254
                THEN 'Correo demasiado largo'

                WHEN n.correo !~
                    '^[^[:space:]@]+@[^[:space:]@]+[.][^[:space:]@]+$'
                THEN 'Formato de correo invalido'

                WHEN count(*) OVER (
                    PARTITION BY n.correo
                ) > 1
                THEN 'Correo duplicado'

                WHEN (
                    n.tipo_documento IS NULL
                ) <> (
                    n.numero_documento IS NULL
                )
                THEN 'Documento incompleto'

                WHEN length(n.tipo_documento) > 30
                  OR length(n.numero_documento) > 100
                THEN 'Documento demasiado largo'

                WHEN n.numero_documento IS NOT NULL

                 AND count(*) OVER (
                    PARTITION BY
                        n.tipo_documento,
                        n.numero_documento
                 ) > 1

                THEN 'Documento duplicado'

                WHEN NOT private.fecha_iso_valida(
                    n.fecha_nacimiento_texto
                )
                THEN 'Fecha de nacimiento invalida'

                WHEN CASE

                    WHEN private.fecha_iso_valida(
                        n.fecha_nacimiento_texto
                    )

                    THEN
                        n.fecha_nacimiento_texto::DATE
                        >
                        timezone(
                            'America/Bogota',
                            now()
                        )::DATE

                    ELSE FALSE

                END

                THEN 'Fecha de nacimiento futura'

                WHEN length(n.nacionalidad) > 100
                  OR length(n.celular) > 40

                THEN 'Campo demasiado largo'

                -- Documento existente con otro correo.

                WHEN EXISTS (

                    SELECT 1
                    FROM public.empleados e

                    WHERE e.tipo_documento =
                          n.tipo_documento

                      AND e.numero_documento =
                          n.numero_documento

                      AND e.correo <> n.correo

                )

                THEN 'Documento asociado a otro correo'

                -- Correo existente con otro documento.

                WHEN EXISTS (

                    SELECT 1
                    FROM public.empleados e

                    WHERE e.correo = n.correo

                      AND e.numero_documento IS NOT NULL

                      AND n.numero_documento IS NOT NULL

                      AND (

                          e.tipo_documento
                              IS DISTINCT FROM
                              n.tipo_documento

                          OR

                          e.numero_documento
                              IS DISTINCT FROM
                              n.numero_documento

                      )

                )

                THEN 'Conflicto de identidad'

                ELSE NULL

            END AS error

        FROM normalizados n

    )

    SELECT COALESCE(

        jsonb_agg(

            jsonb_build_object(
                'fila', c.fila,
                'error', c.error
            )

            ORDER BY c.fila

        ),

        '[]'::JSONB

    )

    INTO v_errores

    FROM clasificados c

    WHERE c.error IS NOT NULL;

    IF jsonb_array_length(v_errores) > 0 THEN

        RETURN jsonb_build_object(
            'valida', FALSE,
            'total_registros',
                jsonb_array_length(p_registros),
            'errores', v_errores
        );

    END IF;

    -- Comparar con los registros existentes.

    WITH comparacion AS (

        SELECT

            n.fila,
            n.nombre,
            n.correo,

            CASE

                WHEN e.id IS NULL
                THEN 'nuevo'

                WHEN NOT e.activo
                THEN 'reactivado'

                WHEN

                    e.nombre
                        IS DISTINCT FROM n.nombre

                    OR e.tipo_documento
                        IS DISTINCT FROM
                        COALESCE(
                            n.tipo_documento,
                            e.tipo_documento
                        )

                    OR e.numero_documento
                        IS DISTINCT FROM
                        COALESCE(
                            n.numero_documento,
                            e.numero_documento
                        )

                    OR e.fecha_nacimiento
                        IS DISTINCT FROM
                        COALESCE(
                            n.fecha_nacimiento_texto::DATE,
                            e.fecha_nacimiento
                        )

                    OR e.nacionalidad
                        IS DISTINCT FROM
                        COALESCE(
                            n.nacionalidad,
                            e.nacionalidad
                        )

                    OR (
                        e.celular IS NULL
                        AND n.celular IS NOT NULL
                    )

                THEN 'actualizado'

                ELSE 'sin_cambios'

            END AS accion

        FROM private.normalizar_colaboradores(
            p_registros
        ) n

        LEFT JOIN public.empleados e
          ON e.correo = n.correo

    )

    SELECT

        jsonb_build_object(

            'total_registros', count(*),

            'nuevos', count(*) FILTER (
                WHERE accion = 'nuevo'
            ),

            'actualizados', count(*) FILTER (
                WHERE accion = 'actualizado'
            ),

            'reactivados', count(*) FILTER (
                WHERE accion = 'reactivado'
            ),

            'sin_cambios', count(*) FILTER (
                WHERE accion = 'sin_cambios'
            )

        ),

        COALESCE(
            jsonb_agg(
                to_jsonb(c)
                ORDER BY c.fila
            ),
            '[]'::JSONB
        )

    INTO v_resumen, v_detalle

    FROM comparacion c;

    -- Identificar colaboradores ausentes.

    SELECT COALESCE(

        jsonb_agg(

            jsonb_build_object(
                'id', e.id,
                'nombre', e.nombre,
                'correo', e.correo,
                'rol', p.rol,
                'tiene_cuenta', p.id IS NOT NULL,
                'protegido',
                    COALESCE(
                        p.rol = 'administrador',
                        FALSE
                    )
            )

            ORDER BY e.nombre, e.id

        ),

        '[]'::JSONB

    )

    INTO v_ausentes

    FROM public.empleados e

    LEFT JOIN public.profiles p
      ON p.empleado_id = e.id

    WHERE e.activo

      AND NOT EXISTS (

          SELECT 1

          FROM private.normalizar_colaboradores(
              p_registros
          ) n

          WHERE n.correo = e.correo

      );

    -- Vincular vista previa y maestro.

    v_huella := encode(

        sha256(

            convert_to(

                private.huella_maestro_colaboradores()
                || ':' ||
                p_registros::TEXT,

                'UTF8'

            )

        ),

        'hex'

    );

    RETURN v_resumen ||

        jsonb_build_object(
            'valida', TRUE,
            'errores', '[]'::JSONB,
            'detalle', v_detalle,
            'ausentes', v_ausentes,
            'por_desactivar',
                jsonb_array_length(v_ausentes),
            'huella_validacion', v_huella
        );

END;
$$;

-- =========================================
-- 5. APLICACION TRANSACCIONAL
-- =========================================

CREATE OR REPLACE FUNCTION
public.aplicar_importacion_colaboradores(
    p_registros JSONB,
    p_nombre_archivo TEXT,
    p_clave_importacion UUID,
    p_huella_validacion TEXT,
    p_desactivar_ausentes BOOLEAN DEFAULT FALSE
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE

    v_previa JSONB;

    v_importacion
        public.historial_importaciones%ROWTYPE;

    v_hash TEXT;

    v_desactivados INTEGER := 0;

BEGIN

    PERFORM private.exigir_administrador();

    IF p_clave_importacion IS NULL THEN
        RAISE EXCEPTION
            'Se requiere una clave de importacion';
    END IF;

    IF NULLIF(trim(p_nombre_archivo), '') IS NULL
       OR length(p_nombre_archivo) > 250
    THEN
        RAISE EXCEPTION
            'Nombre de archivo invalido';
    END IF;

    -- Serializar cambios del maestro.

    LOCK TABLE public.empleados
    IN SHARE ROW EXCLUSIVE MODE;

    LOCK TABLE public.profiles
    IN SHARE ROW EXCLUSIVE MODE;

    -- Revalidar permisos bajo bloqueo.

    PERFORM private.exigir_administrador();

    v_hash := encode(

        sha256(
            convert_to(
                p_registros::TEXT,
                'UTF8'
            )
        ),

        'hex'

    );

    -- Evitar duplicar importaciones.

    SELECT *
    INTO v_importacion

    FROM public.historial_importaciones

    WHERE importado_por = auth.uid()

      AND clave_importacion =
          p_clave_importacion;

    IF FOUND THEN

        IF v_importacion.tipo <> 'colaboradores'

           OR v_importacion.hash_archivo
               IS DISTINCT FROM v_hash

           OR v_importacion.desactivacion_confirmada
               IS DISTINCT FROM
                   COALESCE(
                       p_desactivar_ausentes,
                       FALSE
                   )

        THEN

            RAISE EXCEPTION
                'La clave pertenece a otra importacion';

        END IF;

        RETURN jsonb_build_object(
            'importacion_id', v_importacion.id,
            'estado', v_importacion.estado,
            'registro_existente', TRUE,
            'resumen', v_importacion.resumen
        );

    END IF;

    -- Revalidar datos antes de aplicar.

    v_previa :=
        public.previsualizar_importacion_colaboradores(
            p_registros
        );

    IF NOT COALESCE(
        (v_previa->>'valida')::BOOLEAN,
        FALSE
    ) THEN

        RAISE EXCEPTION
            'La importacion contiene errores';

    END IF;

    IF p_huella_validacion IS NULL

       OR p_huella_validacion
          IS DISTINCT FROM
              v_previa->>'huella_validacion'

    THEN

        RAISE EXCEPTION
            'El maestro cambio. Genera una nueva vista previa'
            USING ERRCODE = '40001';

    END IF;

    -- Proteger cuentas administrativas.

    IF COALESCE(
        p_desactivar_ausentes,
        FALSE
    )

    AND EXISTS (

        SELECT 1

        FROM jsonb_array_elements(
            v_previa->'ausentes'
        ) a

        WHERE COALESCE(
            (a.value->>'protegido')::BOOLEAN,
            FALSE
        )

    ) THEN

        RAISE EXCEPTION
            'El maestro omite administradores activos. Revisa los registros';

    END IF;

    -- Crear, actualizar o reactivar empleados.
    -- No modificar preferencias ni roles.

    INSERT INTO public.empleados (

        nombre,
        correo,
        tipo_documento,
        numero_documento,
        fecha_nacimiento,
        nacionalidad,
        celular,
        activo

    )

    SELECT

        n.nombre,
        n.correo,
        n.tipo_documento,
        n.numero_documento,
        n.fecha_nacimiento_texto::DATE,
        n.nacionalidad,
        n.celular,
        TRUE

    FROM private.normalizar_colaboradores(
        p_registros
    ) n

    ON CONFLICT (correo)

    DO UPDATE SET

        nombre = EXCLUDED.nombre,

        tipo_documento = COALESCE(
            EXCLUDED.tipo_documento,
            public.empleados.tipo_documento
        ),

        numero_documento = COALESCE(
            EXCLUDED.numero_documento,
            public.empleados.numero_documento
        ),

        fecha_nacimiento = COALESCE(
            EXCLUDED.fecha_nacimiento,
            public.empleados.fecha_nacimiento
        ),

        nacionalidad = COALESCE(
            EXCLUDED.nacionalidad,
            public.empleados.nacionalidad
        ),

        celular = COALESCE(
            public.empleados.celular,
            EXCLUDED.celular
        ),

        activo = TRUE

    WHERE

        public.empleados.nombre
            IS DISTINCT FROM EXCLUDED.nombre

        OR public.empleados.tipo_documento
            IS DISTINCT FROM COALESCE(
                EXCLUDED.tipo_documento,
                public.empleados.tipo_documento
            )

        OR public.empleados.numero_documento
            IS DISTINCT FROM COALESCE(
                EXCLUDED.numero_documento,
                public.empleados.numero_documento
            )

        OR public.empleados.fecha_nacimiento
            IS DISTINCT FROM COALESCE(
                EXCLUDED.fecha_nacimiento,
                public.empleados.fecha_nacimiento
            )

        OR public.empleados.nacionalidad
            IS DISTINCT FROM COALESCE(
                EXCLUDED.nacionalidad,
                public.empleados.nacionalidad
            )

        OR (
            public.empleados.celular IS NULL
            AND EXCLUDED.celular IS NOT NULL
        )

        OR NOT public.empleados.activo;

    -- Desactivar colaboradores ausentes
    -- solamente con autorizacion.

    IF COALESCE(
        p_desactivar_ausentes,
        FALSE
    ) THEN

        UPDATE public.empleados e

        SET activo = FALSE

        WHERE e.activo

          AND NOT EXISTS (

              SELECT 1

              FROM private.normalizar_colaboradores(
                  p_registros
              ) n

              WHERE n.correo = e.correo

          );

        GET DIAGNOSTICS
            v_desactivados = ROW_COUNT;

    END IF;

    -- No modificar profiles.activo.
    -- La desactivacion del empleado impide
    -- el acceso mediante empleado_actual().
    -- Una suspension independiente de cuenta
    -- no debe levantarse por importar un Excel.

    -- Registrar auditoria sin conservar
    -- documentos ni datos personales completos.

    INSERT INTO public.historial_importaciones (

        tipo,
        estado,
        nombre_archivo,
        hash_archivo,
        importado_por,
        clave_importacion,

        total_registros,
        registros_validos,
        registros_nuevos,
        registros_actualizados,
        registros_sin_cambios,
        registros_reactivados,
        registros_por_desactivar,
        registros_desactivados,
        registros_con_error,

        desactivacion_confirmada,
        resumen,
        errores,
        aplicada_at

    )

    VALUES (

        'colaboradores',
        'aplicada',
        trim(p_nombre_archivo),
        v_hash,
        auth.uid(),
        p_clave_importacion,

        (v_previa->>'total_registros')::INTEGER,
        (v_previa->>'total_registros')::INTEGER,
        (v_previa->>'nuevos')::INTEGER,
        (v_previa->>'actualizados')::INTEGER,
        (v_previa->>'sin_cambios')::INTEGER,
        (v_previa->>'reactivados')::INTEGER,
        (v_previa->>'por_desactivar')::INTEGER,
        v_desactivados,
        0,

        COALESCE(
            p_desactivar_ausentes,
            FALSE
        ),

        (
            v_previa
            - 'detalle'
            - 'ausentes'
            - 'huella_validacion'
        ) || jsonb_build_object(
            'desactivados',
            v_desactivados
        ),

        '[]'::JSONB,
        now()

    )

    RETURNING * INTO v_importacion;

    RETURN jsonb_build_object(
        'importacion_id', v_importacion.id,
        'estado', v_importacion.estado,
        'registro_existente', FALSE,
        'resumen', v_importacion.resumen
    );

END;
$$;

-- =========================================
-- 6. DIRECTORIO ADMINISTRATIVO
-- =========================================

CREATE OR REPLACE FUNCTION
public.listar_colaboradores_admin(
    p_busqueda TEXT DEFAULT '',
    p_estado TEXT DEFAULT 'todos',
    p_limite INTEGER DEFAULT 100,
    p_offset INTEGER DEFAULT 0
)
RETURNS TABLE (
    empleado_id UUID,
    nombre TEXT,
    correo TEXT,
    activo BOOLEAN,
    usuario_id UUID,
    rol public.rol_usuario,
    estado_cuenta TEXT,
    total_resultados BIGINT
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN

    PERFORM private.exigir_gestor();

    IF p_estado IS NULL
       OR p_estado NOT IN (
           'todos',
           'activo',
           'inactivo',
           'registrado',
           'pendiente',
           'suspendido'
       )
    THEN
        RAISE EXCEPTION
            'Filtro de estado invalido';
    END IF;

    RETURN QUERY

    WITH directorio AS (

        SELECT

            e.id AS empleado_id,

            e.nombre,
            e.correo,
            e.activo,

            p.id AS usuario_id,

            p.rol,

            CASE

                WHEN NOT e.activo
                THEN 'inactivo'

                WHEN p.id IS NULL
                THEN 'pendiente'

                WHEN NOT p.activo
                THEN 'suspendido'

                WHEN u.email_confirmed_at IS NULL
                THEN 'pendiente'

                WHEN lower(trim(u.email))
                     IS DISTINCT FROM e.correo
                THEN 'suspendido'

                ELSE 'registrado'

            END AS estado_cuenta

        FROM public.empleados e

        LEFT JOIN public.profiles p
          ON p.empleado_id = e.id

        LEFT JOIN auth.users u
          ON u.id = p.id

        WHERE

            e.nombre ILIKE
                '%' || COALESCE(p_busqueda, '') || '%'

            OR e.correo ILIKE
                '%' || COALESCE(p_busqueda, '') || '%'

    )

    SELECT

        d.empleado_id,
        d.nombre,
        d.correo,
        d.activo,
        d.usuario_id,
        d.rol,
        d.estado_cuenta,

        count(*) OVER ()

    FROM directorio d

    WHERE

        p_estado = 'todos'

        OR (
            p_estado = 'activo'
            AND d.activo
        )

        OR d.estado_cuenta = p_estado

    ORDER BY
        d.nombre,
        d.empleado_id

    LIMIT greatest(
        1,
        least(COALESCE(p_limite, 100), 500)
    )

    OFFSET greatest(
        COALESCE(p_offset, 0),
        0
    );

END;
$$;

-- =========================================
-- 7. INDICADORES DE COLABORADORES
-- =========================================

CREATE OR REPLACE FUNCTION
public.resumen_colaboradores()
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE

    v_resultado JSONB;

BEGIN

    PERFORM private.exigir_gestor();

    SELECT jsonb_build_object(

        'total', count(*),

        'activos', count(*) FILTER (
            WHERE e.activo
        ),

        'inactivos', count(*) FILTER (
            WHERE NOT e.activo
        ),

        'cuentas_activas', count(*) FILTER (

            WHERE e.activo

              AND p.activo

              AND u.email_confirmed_at IS NOT NULL

              AND lower(trim(u.email)) = e.correo

        ),

        'pendientes_registro', count(*) FILTER (

            WHERE e.activo

              AND (
                  p.id IS NULL
                  OR (
                      p.activo
                      AND u.email_confirmed_at IS NULL
                  )
              )

        ),

        'cuentas_suspendidas', count(*) FILTER (

            WHERE e.activo

              AND p.id IS NOT NULL

              AND (

                  NOT p.activo

                  OR (
                      u.email_confirmed_at IS NOT NULL
                      AND lower(trim(u.email))
                          IS DISTINCT FROM e.correo
                  )

              )

        )

    )

    INTO v_resultado

    FROM public.empleados e

    LEFT JOIN public.profiles p
      ON p.empleado_id = e.id

    LEFT JOIN auth.users u
      ON u.id = p.id;

    RETURN v_resultado;

END;
$$;

-- =========================================
-- 8. PERMISOS
-- =========================================

REVOKE ALL ON FUNCTION

    private.normalizar_colaboradores(JSONB),

    private.fecha_iso_valida(TEXT),

    private.huella_maestro_colaboradores()

FROM PUBLIC, anon, authenticated;

REVOKE ALL ON FUNCTION

    public.previsualizar_importacion_colaboradores(
        JSONB
    ),

    public.aplicar_importacion_colaboradores(
        JSONB, TEXT, UUID, TEXT, BOOLEAN
    ),

    public.listar_colaboradores_admin(
        TEXT, TEXT, INTEGER, INTEGER
    ),

    public.resumen_colaboradores()

FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION

    public.previsualizar_importacion_colaboradores(
        JSONB
    ),

    public.aplicar_importacion_colaboradores(
        JSONB, TEXT, UUID, TEXT, BOOLEAN
    ),

    public.listar_colaboradores_admin(
        TEXT, TEXT, INTEGER, INTEGER
    ),

    public.resumen_colaboradores()

TO authenticated;

COMMIT;
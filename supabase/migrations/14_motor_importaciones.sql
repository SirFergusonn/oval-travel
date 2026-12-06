BEGIN;

-- OVAL TRAVEL
-- 14_motor_importaciones.sql

-- =========================================
-- 1. CONTROL DE IMPORTACIONES
-- =========================================

ALTER TABLE public.historial_importaciones
ADD COLUMN clave_importacion UUID;

CREATE UNIQUE INDEX importaciones_clave_unica
ON public.historial_importaciones (
    importado_por,
    clave_importacion
)
WHERE clave_importacion IS NOT NULL;

-- =========================================
-- 2. VALIDACION DE ADMINISTRADOR
-- =========================================

CREATE OR REPLACE FUNCTION
private.exigir_administrador()
RETURNS VOID
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN

    PERFORM private.exigir_usuario_activo();

    IF NOT private.es_administrador() THEN
        RAISE EXCEPTION
            'Se requieren permisos de administrador'
            USING ERRCODE = '42501';
    END IF;

END;
$$;

-- =========================================
-- 3. NORMALIZACION DE PROYECTOS
-- =========================================

CREATE OR REPLACE FUNCTION
private.normalizar_proyectos(
    p_registros JSONB
)
RETURNS TABLE (
    fila BIGINT,
    codigo TEXT,
    nombre TEXT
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
        NULLIF(trim(a.value->>'codigo'), ''),
        NULLIF(trim(a.value->>'nombre'), '')

    FROM jsonb_array_elements(p_registros)
        WITH ORDINALITY AS a(value, ordinality);

END;
$$;

-- =========================================
-- 4. HUELLA DEL MAESTRO VIGENTE
-- =========================================

CREATE OR REPLACE FUNCTION
private.huella_maestro_proyectos()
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
                            p.id,
                            p.codigo,
                            p.nombre,
                            p.activo
                        )
                        ORDER BY p.id
                    )::TEXT,
                    '[]'
                ),
                'UTF8'
            )
        ),
        'hex'
    )
    FROM public.proyectos p;
$$;

-- =========================================
-- 5. VALIDACION Y VISTA PREVIA
-- =========================================

CREATE OR REPLACE FUNCTION
public.previsualizar_importacion_proyectos(
    p_registros JSONB
)
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE

    v_resultado JSONB;

    v_errores JSONB;

    v_ausentes JSONB;

    v_detalle JSONB;

    v_huella TEXT;

BEGIN

    PERFORM private.exigir_administrador();

    WITH normalizados AS (

        SELECT *
        FROM private.normalizar_proyectos(
            p_registros
        )

    ),

    clasificados AS (

        SELECT
            n.*,

            CASE

                WHEN n.codigo IS NULL
                THEN 'Codigo obligatorio'

                WHEN n.nombre IS NULL
                THEN 'Nombre obligatorio'

                WHEN length(n.codigo) > 100
                THEN 'Codigo demasiado largo'

                WHEN length(n.nombre) > 500
                THEN 'Nombre demasiado largo'

                WHEN count(*) OVER (
                    PARTITION BY n.codigo
                ) > 1
                THEN 'Codigo duplicado'

                ELSE NULL

            END AS error

        FROM normalizados n

    )

    SELECT COALESCE(
        jsonb_agg(
            jsonb_build_object(
                'fila', c.fila,
                'codigo', c.codigo,
                'error', c.error
            )
            ORDER BY c.fila
        ),
        '[]'::JSONB
    )

    INTO v_errores

    FROM clasificados c
    WHERE c.error IS NOT NULL;

    -- No aplicar importaciones con errores.

    IF jsonb_array_length(v_errores) > 0 THEN

        RETURN jsonb_build_object(
            'valida', FALSE,
            'total_registros',
                jsonb_array_length(p_registros),
            'errores', v_errores
        );

    END IF;

    -- Clasificar registros recibidos.

    WITH comparacion AS (

        SELECT

            n.fila,
            n.codigo,
            n.nombre,

            p.nombre AS nombre_anterior,

            CASE

                WHEN p.id IS NULL
                THEN 'nuevo'

                WHEN NOT p.activo
                THEN 'reactivado'

                WHEN p.nombre
                    IS DISTINCT FROM n.nombre
                THEN 'actualizado'

                ELSE 'sin_cambios'

            END AS accion

        FROM private.normalizar_proyectos(
            p_registros
        ) n

        LEFT JOIN public.proyectos p
          ON p.codigo = n.codigo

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

    INTO v_resultado, v_detalle

    FROM comparacion c;

    -- Identificar proyectos activos ausentes.

    SELECT COALESCE(

        jsonb_agg(
            jsonb_build_object(
                'id', p.id,
                'codigo', p.codigo,
                'nombre', p.nombre
            )
            ORDER BY p.codigo
        ),

        '[]'::JSONB

    )

    INTO v_ausentes

    FROM public.proyectos p

    WHERE p.activo

      AND NOT EXISTS (

          SELECT 1

          FROM private.normalizar_proyectos(
              p_registros
          ) n

          WHERE n.codigo = p.codigo

      );

    -- Vincular la vista previa al maestro
    -- y al contenido recibido.

    v_huella := encode(

        sha256(

            convert_to(

                private.huella_maestro_proyectos()
                || ':' ||
                p_registros::TEXT,

                'UTF8'

            )

        ),

        'hex'

    );

    RETURN v_resultado ||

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
-- 6. APLICACION TRANSACCIONAL
-- =========================================

CREATE OR REPLACE FUNCTION
public.aplicar_importacion_proyectos(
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

    v_desactivados INTEGER := 0;

    v_hash TEXT;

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

    -- Serializar importaciones del maestro.

    LOCK TABLE public.proyectos
    IN SHARE ROW EXCLUSIVE MODE;

    v_hash := encode(
        sha256(
            convert_to(
                p_registros::TEXT,
                'UTF8'
            )
        ),
        'hex'
    );

    -- Verificar reintentos.

    SELECT *
    INTO v_importacion

    FROM public.historial_importaciones

    WHERE importado_por = auth.uid()

      AND clave_importacion =
          p_clave_importacion;

    IF FOUND THEN

        IF v_importacion.tipo <> 'proyectos'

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

    -- Revalidar bajo bloqueo.

    v_previa :=
        public.previsualizar_importacion_proyectos(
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

    -- Crear, actualizar o reactivar.

    INSERT INTO public.proyectos (
        codigo,
        nombre,
        activo
    )

    SELECT
        n.codigo,
        n.nombre,
        TRUE

    FROM private.normalizar_proyectos(
        p_registros
    ) n

    ON CONFLICT (codigo)

    DO UPDATE SET

        nombre = EXCLUDED.nombre,

        activo = TRUE

    WHERE public.proyectos.nombre
          IS DISTINCT FROM EXCLUDED.nombre

       OR NOT public.proyectos.activo;

    -- Desactivar ausentes solo si
    -- existe confirmacion expresa.

    IF COALESCE(
        p_desactivar_ausentes,
        FALSE
    ) THEN

        UPDATE public.proyectos p

        SET activo = FALSE

        WHERE p.activo

          AND NOT EXISTS (

              SELECT 1

              FROM private.normalizar_proyectos(
                  p_registros
              ) n

              WHERE n.codigo = p.codigo

          );

        GET DIAGNOSTICS
            v_desactivados = ROW_COUNT;

    END IF;

    -- Registrar auditoria sin almacenar
    -- una copia completa del Excel.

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

        'proyectos',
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
-- 7. HISTORIAL DE IMPORTACIONES
-- =========================================

CREATE OR REPLACE FUNCTION
public.listar_importaciones(
    p_tipo public.tipo_importacion DEFAULT NULL,
    p_limite INTEGER DEFAULT 30,
    p_offset INTEGER DEFAULT 0
)
RETURNS TABLE (
    importacion_id UUID,
    tipo public.tipo_importacion,
    estado public.estado_importacion,
    nombre_archivo TEXT,
    responsable TEXT,
    total_registros INTEGER,
    registros_nuevos INTEGER,
    registros_actualizados INTEGER,
    registros_reactivados INTEGER,
    registros_sin_cambios INTEGER,
    registros_desactivados INTEGER,
    registros_con_error INTEGER,
    created_at TIMESTAMPTZ
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN

    PERFORM private.exigir_administrador();

    RETURN QUERY

    SELECT

        i.id,
        i.tipo,
        i.estado,
        i.nombre_archivo,
        e.nombre,
        i.total_registros,
        i.registros_nuevos,
        i.registros_actualizados,
        i.registros_reactivados,
        i.registros_sin_cambios,
        i.registros_desactivados,
        i.registros_con_error,
        i.created_at

    FROM public.historial_importaciones i

    JOIN public.profiles p
      ON p.id = i.importado_por

    JOIN public.empleados e
      ON e.id = p.empleado_id

    WHERE p_tipo IS NULL
       OR i.tipo = p_tipo

    ORDER BY
        i.created_at DESC,
        i.id

    LIMIT greatest(
        1,
        least(COALESCE(p_limite, 30), 100)
    )

    OFFSET greatest(
        COALESCE(p_offset, 0),
        0
    );

END;
$$;

-- =========================================
-- 8. SEGURIDAD
-- =========================================

DROP POLICY IF EXISTS importaciones_lectura_gestor
ON public.historial_importaciones;

CREATE POLICY importaciones_lectura_administrador
ON public.historial_importaciones
FOR SELECT
TO authenticated
USING (
    private.es_administrador()
);

REVOKE ALL ON FUNCTION
    private.exigir_administrador(),
    private.normalizar_proyectos(JSONB),
    private.huella_maestro_proyectos()
FROM PUBLIC, anon, authenticated;

REVOKE ALL ON FUNCTION
    public.previsualizar_importacion_proyectos(
        JSONB
    ),
    public.aplicar_importacion_proyectos(
        JSONB, TEXT, UUID, TEXT, BOOLEAN
    ),
    public.listar_importaciones(
        public.tipo_importacion,
        INTEGER,
        INTEGER
    )
FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION
    public.previsualizar_importacion_proyectos(
        JSONB
    ),
    public.aplicar_importacion_proyectos(
        JSONB, TEXT, UUID, TEXT, BOOLEAN
    ),
    public.listar_importaciones(
        public.tipo_importacion,
        INTEGER,
        INTEGER
    )
TO authenticated;

COMMIT;
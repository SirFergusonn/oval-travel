BEGIN;

-- OVAL TRAVEL
-- 16_motor_usuarios_documentos.sql

-- =========================================
-- 1. INTEGRIDAD DE DOCUMENTOS
-- =========================================

ALTER TABLE public.documentos_viaje

ADD CONSTRAINT documentos_pasaporte_vencimiento

CHECK (
    tipo <> 'pasaporte'
    OR fecha_vencimiento IS NOT NULL
);

ALTER TABLE public.documentos_viaje

ADD CONSTRAINT documentos_fecha_finita

CHECK (
    fecha_vencimiento IS NULL
    OR isfinite(fecha_vencimiento)
);

-- =========================================
-- 2. AUDITORIA ADMINISTRATIVA
-- =========================================

CREATE TABLE public.historial_administrativo (

    id UUID PRIMARY KEY
        DEFAULT gen_random_uuid(),

    actor_id UUID NOT NULL
        REFERENCES public.profiles(id),

    empleado_id UUID NOT NULL
        REFERENCES public.empleados(id),

    accion TEXT NOT NULL,

    motivo TEXT NOT NULL,

    datos_anteriores JSONB,

    datos_nuevos JSONB,

    created_at TIMESTAMPTZ NOT NULL
        DEFAULT now(),

    CHECK (
        accion IN (
            'cambio_rol',
            'suspension_cuenta',
            'reactivacion_cuenta',
            'documento_creado',
            'documento_actualizado',
            'documento_desactivado'
        )
    ),

    CHECK (
        length(trim(motivo))
        BETWEEN 1 AND 2000
    )

);

CREATE INDEX historial_admin_empleado_idx

ON public.historial_administrativo (
    empleado_id,
    created_at DESC
);

ALTER TABLE public.historial_administrativo

ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON public.historial_administrativo

FROM PUBLIC, anon, authenticated;

CREATE POLICY historial_admin_lectura

ON public.historial_administrativo

FOR SELECT

TO authenticated

USING (
    private.es_administrador()
);

GRANT SELECT

ON public.historial_administrativo

TO authenticated;

-- =========================================
-- 3. REGISTRAR EVENTO ADMINISTRATIVO
-- =========================================

CREATE OR REPLACE FUNCTION
private.registrar_evento_administrativo(

    p_empleado_id UUID,
    p_accion TEXT,
    p_motivo TEXT,
    p_anteriores JSONB DEFAULT NULL,
    p_nuevos JSONB DEFAULT NULL

)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN

    PERFORM private.exigir_gestor();

    INSERT INTO public.historial_administrativo (

        actor_id,
        empleado_id,
        accion,
        motivo,
        datos_anteriores,
        datos_nuevos

    )

    VALUES (

        auth.uid(),
        p_empleado_id,
        p_accion,
        private.validar_motivo(p_motivo),
        p_anteriores,
        p_nuevos

    );

END;
$$;

-- =========================================
-- 4. ADMINISTRADORES HABILITADOS
-- =========================================

CREATE OR REPLACE FUNCTION
private.contar_administradores_activos()
RETURNS BIGINT
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$

    SELECT count(*)

    FROM public.profiles p

    JOIN public.empleados e
      ON e.id = p.empleado_id

    JOIN auth.users u
      ON u.id = p.id

    WHERE p.rol = 'administrador'

      AND p.activo

      AND e.activo

      AND u.email_confirmed_at IS NOT NULL

      AND lower(trim(u.email)) = e.correo;

$$;

-- =========================================
-- 5. CAMBIAR ROL DE USUARIO
-- =========================================

CREATE OR REPLACE FUNCTION
public.cambiar_rol_usuario(

    p_usuario_id UUID,
    p_nuevo_rol public.rol_usuario,
    p_motivo TEXT

)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE

    v_perfil public.profiles%ROWTYPE;

    v_motivo TEXT;

BEGIN

    PERFORM private.exigir_administrador();

    v_motivo :=
        private.validar_motivo(p_motivo);

    IF p_nuevo_rol IS NULL THEN

        RAISE EXCEPTION
            'Selecciona un rol valido';

    END IF;

    -- Mantener el orden de bloqueo
    -- utilizado en las importaciones.

    LOCK TABLE public.empleados
    IN SHARE ROW EXCLUSIVE MODE;

    LOCK TABLE public.profiles
    IN SHARE ROW EXCLUSIVE MODE;

    PERFORM private.exigir_administrador();

    SELECT *

    INTO v_perfil

    FROM public.profiles

    WHERE id = p_usuario_id

    FOR UPDATE;

    IF NOT FOUND THEN

        RAISE EXCEPTION
            'Usuario no disponible';

    END IF;

    IF v_perfil.rol = p_nuevo_rol THEN

        RETURN;

    END IF;

    -- Evitar cambios sobre el propio rol.

    IF p_usuario_id = auth.uid() THEN

        RAISE EXCEPTION
            'No puedes modificar tu propio rol';

    END IF;

    IF NOT private.empleado_elegible(
        v_perfil.empleado_id
    ) THEN

        RAISE EXCEPTION
            'El usuario debe tener una cuenta habilitada';

    END IF;

    IF v_perfil.rol = 'administrador'

       AND p_nuevo_rol <> 'administrador'

       AND private.contar_administradores_activos()
           <= 1

    THEN

        RAISE EXCEPTION
            'Debe permanecer un administrador activo';

    END IF;

    UPDATE public.profiles

    SET rol = p_nuevo_rol

    WHERE id = p_usuario_id;

    PERFORM private.registrar_evento_administrativo(

        v_perfil.empleado_id,

        'cambio_rol',

        v_motivo,

        jsonb_build_object(
            'rol', v_perfil.rol
        ),

        jsonb_build_object(
            'rol', p_nuevo_rol
        )

    );

END;
$$;

-- =========================================
-- 6. SUSPENDER O REACTIVAR CUENTAS
-- =========================================

CREATE OR REPLACE FUNCTION
public.actualizar_estado_cuenta(

    p_usuario_id UUID,
    p_activo BOOLEAN,
    p_motivo TEXT

)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE

    v_perfil public.profiles%ROWTYPE;

    v_motivo TEXT;

BEGIN

    PERFORM private.exigir_administrador();

    v_motivo :=
        private.validar_motivo(p_motivo);

    IF p_activo IS NULL THEN

        RAISE EXCEPTION
            'Estado de cuenta invalido';

    END IF;

    LOCK TABLE public.empleados
    IN SHARE ROW EXCLUSIVE MODE;

    LOCK TABLE public.profiles
    IN SHARE ROW EXCLUSIVE MODE;

    PERFORM private.exigir_administrador();

    SELECT *

    INTO v_perfil

    FROM public.profiles

    WHERE id = p_usuario_id

    FOR UPDATE;

    IF NOT FOUND THEN

        RAISE EXCEPTION
            'Usuario no disponible';

    END IF;

    IF v_perfil.activo = p_activo THEN

        RETURN;

    END IF;

    IF p_usuario_id = auth.uid() THEN

        RAISE EXCEPTION
            'No puedes suspender tu propia cuenta';

    END IF;

    IF NOT p_activo

       AND v_perfil.rol = 'administrador'

       AND private.contar_administradores_activos()
           <= 1

    THEN

        RAISE EXCEPTION
            'Debe permanecer un administrador activo';

    END IF;

    IF p_activo

       AND NOT EXISTS (

           SELECT 1

           FROM public.empleados e

           JOIN auth.users u
             ON u.id = p_usuario_id

           WHERE e.id = v_perfil.empleado_id

             AND e.activo

             AND u.email_confirmed_at IS NOT NULL

             AND lower(trim(u.email)) = e.correo

       )

    THEN

        RAISE EXCEPTION
            'El colaborador no cumple las condiciones de acceso';

    END IF;

    UPDATE public.profiles

    SET activo = p_activo

    WHERE id = p_usuario_id;

    PERFORM private.registrar_evento_administrativo(

        v_perfil.empleado_id,

        CASE

            WHEN p_activo
            THEN 'reactivacion_cuenta'

            ELSE 'suspension_cuenta'

        END,

        v_motivo,

        jsonb_build_object(
            'activo', v_perfil.activo
        ),

        jsonb_build_object(
            'activo', p_activo
        )

    );

END;
$$;

-- =========================================
-- 7. ESTADO DE DOCUMENTOS
-- =========================================

CREATE OR REPLACE FUNCTION
private.estado_documento(

    p_fecha_vencimiento DATE,
    p_activo BOOLEAN

)
RETURNS TEXT
LANGUAGE sql
STABLE
SET search_path = ''
AS $$

    SELECT CASE

        WHEN NOT p_activo
        THEN 'inactivo'

        WHEN p_fecha_vencimiento IS NULL
        THEN 'sin_vencimiento_registrado'

        WHEN p_fecha_vencimiento <
            timezone(
                'America/Bogota',
                now()
            )::DATE

        THEN 'vencido'

        WHEN p_fecha_vencimiento <=

            timezone(
                'America/Bogota',
                now()
            )::DATE + 180

        THEN 'por_vencer'

        ELSE 'vigente'

    END;

$$;

-- =========================================
-- 8. CREAR O ACTUALIZAR DOCUMENTOS
-- =========================================

CREATE OR REPLACE FUNCTION
public.guardar_documento_viaje(

    p_empleado_id UUID,
    p_documento_id UUID,
    p_tipo TEXT,
    p_numero TEXT,
    p_pais TEXT,
    p_tipo_visa TEXT,
    p_fecha_vencimiento DATE,
    p_motivo TEXT

)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE

    v_anterior
        public.documentos_viaje%ROWTYPE;

    v_nuevo
        public.documentos_viaje%ROWTYPE;

    v_tipo TEXT;

    v_numero TEXT;

    v_pais TEXT;

    v_tipo_visa TEXT;

    v_motivo TEXT;

BEGIN

    PERFORM private.exigir_gestor();

    v_motivo :=
        private.validar_motivo(p_motivo);

    v_tipo :=
        lower(trim(p_tipo));

    v_numero :=
        NULLIF(upper(trim(p_numero)), '');

    v_pais :=
        NULLIF(trim(p_pais), '');

    v_tipo_visa :=
        NULLIF(trim(p_tipo_visa), '');

    IF v_tipo IS NULL

       OR v_tipo NOT IN (
           'pasaporte',
           'visa'
       )

    THEN

        RAISE EXCEPTION
            'Tipo de documento invalido';

    END IF;

    IF v_numero IS NULL
       OR length(v_numero) > 100
    THEN

        RAISE EXCEPTION
            'Numero de documento invalido';

    END IF;

    IF v_pais IS NULL
       OR length(v_pais) > 100
    THEN

        RAISE EXCEPTION
            'Pais emisor invalido';

    END IF;

    IF v_tipo = 'pasaporte'

       AND p_fecha_vencimiento IS NULL

    THEN

        RAISE EXCEPTION
            'El pasaporte requiere fecha de vencimiento';

    END IF;

    IF p_fecha_vencimiento IS NOT NULL

       AND NOT isfinite(p_fecha_vencimiento)

    THEN

        RAISE EXCEPTION
            'Fecha de vencimiento invalida';

    END IF;

    IF length(COALESCE(v_tipo_visa, '')) > 100
    THEN

        RAISE EXCEPTION
            'Tipo de visa demasiado largo';

    END IF;

    IF v_tipo = 'pasaporte' THEN

        v_tipo_visa := NULL;

    END IF;

    -- Serializar modificaciones documentales
    -- del mismo colaborador.

    PERFORM 1

    FROM public.empleados

    WHERE id = p_empleado_id

      AND activo

    FOR UPDATE;

    IF NOT FOUND THEN

        RAISE EXCEPTION
            'Colaborador no disponible';

    END IF;

    IF p_documento_id IS NULL THEN

        INSERT INTO public.documentos_viaje (

            empleado_id,
            tipo,
            numero,
            pais,
            tipo_visa,
            fecha_vencimiento,
            activo

        )

        VALUES (

            p_empleado_id,
            v_tipo,
            v_numero,
            v_pais,
            v_tipo_visa,
            p_fecha_vencimiento,
            TRUE

        )

        RETURNING * INTO v_nuevo;

        PERFORM private.registrar_evento_administrativo(

            p_empleado_id,

            'documento_creado',

            v_motivo,

            NULL,

            jsonb_build_object(

                'documento_id', v_nuevo.id,
                'tipo', v_nuevo.tipo,
                'pais', v_nuevo.pais,
                'fecha_vencimiento',
                    v_nuevo.fecha_vencimiento

            )

        );

    ELSE

        SELECT *

        INTO v_anterior

        FROM public.documentos_viaje

        WHERE id = p_documento_id

          AND empleado_id = p_empleado_id

        FOR UPDATE;

        IF NOT FOUND THEN

            RAISE EXCEPTION
                'Documento no disponible';

        END IF;

        IF NOT v_anterior.activo THEN

            RAISE EXCEPTION
                'El documento se encuentra inactivo';

        END IF;

        -- Una renovacion con otro numero
        -- debe registrarse como documento nuevo.

        IF v_anterior.tipo
            IS DISTINCT FROM v_tipo

           OR v_anterior.numero
            IS DISTINCT FROM v_numero

           OR v_anterior.pais
            IS DISTINCT FROM v_pais

        THEN

            RAISE EXCEPTION
                'Registra un nuevo documento si cambia su identidad';

        END IF;

        UPDATE public.documentos_viaje

        SET

            tipo_visa = v_tipo_visa,

            fecha_vencimiento =
                p_fecha_vencimiento

        WHERE id = p_documento_id

        RETURNING * INTO v_nuevo;

        PERFORM private.registrar_evento_administrativo(

            p_empleado_id,

            'documento_actualizado',

            v_motivo,

            jsonb_build_object(

                'documento_id', v_anterior.id,

                'tipo_visa',
                    v_anterior.tipo_visa,

                'fecha_vencimiento',
                    v_anterior.fecha_vencimiento

            ),

            jsonb_build_object(

                'documento_id', v_nuevo.id,

                'tipo_visa',
                    v_nuevo.tipo_visa,

                'fecha_vencimiento',
                    v_nuevo.fecha_vencimiento

            )

        );

    END IF;

    RETURN v_nuevo.id;

END;
$$;

-- =========================================
-- 9. DESACTIVAR DOCUMENTOS
-- =========================================

CREATE OR REPLACE FUNCTION
public.desactivar_documento_viaje(

    p_documento_id UUID,
    p_motivo TEXT

)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE

    v_documento
        public.documentos_viaje%ROWTYPE;

    v_empleado_id UUID;

    v_motivo TEXT;

BEGIN

    PERFORM private.exigir_gestor();

    v_motivo :=
        private.validar_motivo(p_motivo);

    SELECT empleado_id

    INTO v_empleado_id

    FROM public.documentos_viaje

    WHERE id = p_documento_id;

    IF NOT FOUND THEN

        RAISE EXCEPTION
            'Documento no disponible';

    END IF;

    PERFORM 1

    FROM public.empleados

    WHERE id = v_empleado_id

    FOR UPDATE;

    SELECT *

    INTO v_documento

    FROM public.documentos_viaje

    WHERE id = p_documento_id

    FOR UPDATE;

    IF NOT FOUND THEN

        RAISE EXCEPTION
            'Documento no disponible';

    END IF;

    IF NOT v_documento.activo THEN

        RETURN;

    END IF;

    UPDATE public.documentos_viaje

    SET activo = FALSE

    WHERE id = p_documento_id;

    PERFORM private.registrar_evento_administrativo(

        v_documento.empleado_id,

        'documento_desactivado',

        v_motivo,

        jsonb_build_object(

            'documento_id', v_documento.id,
            'activo', TRUE

        ),

        jsonb_build_object(

            'documento_id', v_documento.id,
            'activo', FALSE

        )

    );

END;
$$;

-- =========================================
-- 10. CONSULTAR DOCUMENTOS
-- =========================================

CREATE OR REPLACE FUNCTION
public.listar_documentos_viaje(

    p_empleado_id UUID DEFAULT NULL,
    p_incluir_inactivos BOOLEAN DEFAULT FALSE

)
RETURNS TABLE (

    documento_id UUID,
    empleado_id UUID,
    tipo TEXT,
    numero TEXT,
    pais TEXT,
    tipo_visa TEXT,
    fecha_vencimiento DATE,
    activo BOOLEAN,
    estado TEXT,
    dias_restantes INTEGER

)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE

    v_empleado_id UUID;

    v_actual UUID;

BEGIN

    v_actual :=
        private.exigir_usuario_activo();

    v_empleado_id :=
        COALESCE(p_empleado_id, v_actual);

    IF v_empleado_id <> v_actual

       AND NOT private.es_gestor()

    THEN

        RAISE EXCEPTION
            'Acceso no autorizado'

            USING ERRCODE = '42501';

    END IF;

    RETURN QUERY

    SELECT

        d.id,
        d.empleado_id,
        d.tipo,
        d.numero,
        d.pais,
        d.tipo_visa,
        d.fecha_vencimiento,
        d.activo,

        private.estado_documento(
            d.fecha_vencimiento,
            d.activo
        ),

        d.fecha_vencimiento -

            timezone(
                'America/Bogota',
                now()
            )::DATE

    FROM public.documentos_viaje d

    WHERE d.empleado_id = v_empleado_id

      AND (

          d.activo

          OR COALESCE(
              p_incluir_inactivos,
              FALSE
          )

      )

    ORDER BY

        d.activo DESC,

        d.fecha_vencimiento NULLS LAST,

        d.tipo,

        d.id;

END;
$$;

-- =========================================
-- 11. PERFIL PERSONAL
-- =========================================

CREATE OR REPLACE FUNCTION
public.mi_perfil()
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE

    v_empleado_id UUID;

    v_resultado JSONB;

BEGIN

    v_empleado_id :=
        private.exigir_usuario_activo();

    SELECT jsonb_build_object(

        'empleado_id', e.id,

        'usuario_id', p.id,

        'rol', p.rol,

        'nombre', e.nombre,

        'correo', e.correo,

        'tipo_documento', e.tipo_documento,

        'numero_documento', e.numero_documento,

        'fecha_nacimiento', e.fecha_nacimiento,

        'nacionalidad', e.nacionalidad,

        'celular', e.celular,

        'programa_frecuente_1',
            e.programa_frecuente_1,

        'numero_frecuente_1',
            e.numero_frecuente_1,

        'programa_frecuente_2',
            e.programa_frecuente_2,

        'numero_frecuente_2',
            e.numero_frecuente_2,

        'preferencia_asiento',
            e.preferencia_asiento,

        'aerolinea_preferida',
            e.aerolinea_preferida,

        'hotel_preferido',
            e.hotel_preferido,

        'preferencias_adicionales',
            e.preferencias_adicionales,

        'equipaje_mochila',
            e.equipaje_mochila,

        'equipaje_10kg',
            e.equipaje_10kg,

        'equipaje_15kg',
            e.equipaje_15kg,

        'equipaje_23kg',
            e.equipaje_23kg

    )

    INTO v_resultado

    FROM public.empleados e

    JOIN public.profiles p

      ON p.empleado_id = e.id

    WHERE e.id = v_empleado_id

      AND p.id = auth.uid();

    RETURN v_resultado;

END;
$$;

-- =========================================
-- 12. PERMISOS
-- =========================================

REVOKE ALL ON FUNCTION

    private.registrar_evento_administrativo(
        UUID, TEXT, TEXT, JSONB, JSONB
    ),

    private.contar_administradores_activos(),

    private.estado_documento(
        DATE, BOOLEAN
    )

FROM PUBLIC, anon, authenticated;

REVOKE ALL ON FUNCTION

    public.cambiar_rol_usuario(
        UUID, public.rol_usuario, TEXT
    ),

    public.actualizar_estado_cuenta(
        UUID, BOOLEAN, TEXT
    ),

    public.guardar_documento_viaje(
        UUID, UUID, TEXT, TEXT,
        TEXT, TEXT, DATE, TEXT
    ),

    public.desactivar_documento_viaje(
        UUID, TEXT
    ),

    public.listar_documentos_viaje(
        UUID, BOOLEAN
    ),

    public.mi_perfil()

FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION

    public.cambiar_rol_usuario(
        UUID, public.rol_usuario, TEXT
    ),

    public.actualizar_estado_cuenta(
        UUID, BOOLEAN, TEXT
    ),

    public.guardar_documento_viaje(
        UUID, UUID, TEXT, TEXT,
        TEXT, TEXT, DATE, TEXT
    ),

    public.desactivar_documento_viaje(
        UUID, TEXT
    ),

    public.listar_documentos_viaje(
        UUID, BOOLEAN
    ),

    public.mi_perfil()

TO authenticated;

COMMIT;
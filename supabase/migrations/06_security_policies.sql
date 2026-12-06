BEGIN;

-- OVAL TRAVEL
-- 06_security_policies.sql
-- Politicas de lectura y acceso autorizado

-- =========================================
-- 1. FUNCIONES AUXILIARES DE ACCESO
-- =========================================

CREATE OR REPLACE FUNCTION private.puede_ver_solicitud(
    p_solicitud_id UUID
)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM public.solicitudes s
        WHERE s.id = p_solicitud_id
          AND private.empleado_actual() IS NOT NULL
          AND (
              s.solicitante_id = auth.uid()
              OR (
                  s.estado <> 'borrador'
                  AND (
                      private.es_gestor()
                      OR EXISTS (
                          SELECT 1
                          FROM public.solicitud_viajeros sv
                          WHERE sv.solicitud_id = s.id
                            AND sv.empleado_id =
                                private.empleado_actual()
                      )
                  )
              )
          )
    );
$$;

CREATE OR REPLACE FUNCTION private.puede_ver_servicio(
    p_servicio_id UUID
)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM public.servicios se
        JOIN public.solicitudes s
          ON s.id = se.solicitud_id
        WHERE se.id = p_servicio_id
          AND private.puede_ver_solicitud(s.id)
          AND (
              s.solicitante_id = auth.uid()
              OR private.es_gestor()
              OR EXISTS (
                  SELECT 1
                  FROM public.servicio_viajeros sev
                  JOIN public.solicitud_viajeros sv
                    ON sv.id = sev.solicitud_viajero_id
                  WHERE sev.servicio_id = se.id
                    AND sv.empleado_id =
                        private.empleado_actual()
              )
          )
    );
$$;

CREATE OR REPLACE FUNCTION private.puede_ver_viajero(
    p_solicitud_viajero_id UUID
)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM public.solicitud_viajeros sv
        JOIN public.solicitudes s
          ON s.id = sv.solicitud_id
        WHERE sv.id = p_solicitud_viajero_id
          AND private.puede_ver_solicitud(s.id)
          AND (
              s.solicitante_id = auth.uid()
              OR private.es_gestor()
              OR sv.empleado_id =
                 private.empleado_actual()
          )
    );
$$;

-- =========================================
-- 2. PERMISOS DE FUNCIONES INTERNAS
-- =========================================

GRANT USAGE ON SCHEMA private
TO authenticated;

GRANT EXECUTE ON FUNCTION
    private.empleado_actual(),
    private.rol_actual(),
    private.es_gestor(),
    private.es_administrador(),
    private.puede_ver_solicitud(UUID),
    private.puede_ver_servicio(UUID),
    private.puede_ver_viajero(UUID)
TO authenticated;

-- =========================================
-- 3. EMPLEADOS
-- =========================================

CREATE POLICY empleados_lectura
ON public.empleados
FOR SELECT
TO authenticated
USING (
    id = private.empleado_actual()
    OR private.es_gestor()
);

GRANT SELECT ON public.empleados
TO authenticated;

-- =========================================
-- 4. PERFILES
-- =========================================

CREATE POLICY profiles_lectura
ON public.profiles
FOR SELECT
TO authenticated
USING (
    private.empleado_actual() IS NOT NULL
    AND (
        id = auth.uid()
        OR private.es_gestor()
    )
);

GRANT SELECT ON public.profiles
TO authenticated;

-- =========================================
-- 5. DOCUMENTOS DE VIAJE
-- =========================================

CREATE POLICY documentos_lectura
ON public.documentos_viaje
FOR SELECT
TO authenticated
USING (
    empleado_id = private.empleado_actual()
    OR private.es_gestor()
);

GRANT SELECT ON public.documentos_viaje
TO authenticated;

-- =========================================
-- 6. PROYECTOS
-- =========================================

CREATE POLICY proyectos_lectura
ON public.proyectos
FOR SELECT
TO authenticated
USING (
    private.empleado_actual() IS NOT NULL
    AND (
        activo = TRUE
        OR private.es_gestor()
        OR EXISTS (
            SELECT 1
            FROM public.solicitudes s
            WHERE s.proyecto_id = proyectos.id
              AND private.puede_ver_solicitud(s.id)
        )
    )
);

GRANT SELECT ON public.proyectos
TO authenticated;

-- =========================================
-- 7. SOLICITUDES
-- =========================================

CREATE POLICY solicitudes_lectura
ON public.solicitudes
FOR SELECT
TO authenticated
USING (
    private.puede_ver_solicitud(id)
);

GRANT SELECT ON public.solicitudes
TO authenticated;

-- =========================================
-- 8. VIAJEROS
-- =========================================

CREATE POLICY solicitud_viajeros_lectura
ON public.solicitud_viajeros
FOR SELECT
TO authenticated
USING (
    private.puede_ver_viajero(id)
);

GRANT SELECT ON public.solicitud_viajeros
TO authenticated;

-- =========================================
-- 9. SERVICIOS
-- =========================================

CREATE POLICY servicios_lectura
ON public.servicios
FOR SELECT
TO authenticated
USING (
    private.puede_ver_servicio(id)
);

GRANT SELECT ON public.servicios
TO authenticated;

-- =========================================
-- 10. ASIGNACIONES DE SERVICIOS
-- =========================================

CREATE POLICY servicio_viajeros_lectura
ON public.servicio_viajeros
FOR SELECT
TO authenticated
USING (
    private.puede_ver_servicio(servicio_id)
    AND private.puede_ver_viajero(
        solicitud_viajero_id
    )
);

GRANT SELECT ON public.servicio_viajeros
TO authenticated;

-- =========================================
-- 11. RESERVAS
-- =========================================

-- Acceso directo reservado a gestores.
-- Los consultores recibiran una version
-- filtrada mediante funciones especificas.

CREATE POLICY reservas_lectura_gestor
ON public.reservas
FOR SELECT
TO authenticated
USING (
    private.es_gestor()
    AND private.puede_ver_solicitud(
        solicitud_id
    )
);

GRANT SELECT ON public.reservas
TO authenticated;

-- =========================================
-- 12. RELACION RESERVAS Y SERVICIOS
-- =========================================

CREATE POLICY reserva_servicios_lectura
ON public.reserva_servicios
FOR SELECT
TO authenticated
USING (
    private.es_gestor()
    AND private.puede_ver_solicitud(
        solicitud_id
    )
);

GRANT SELECT ON public.reserva_servicios
TO authenticated;

-- =========================================
-- 13. ADJUNTOS
-- =========================================

CREATE POLICY adjuntos_lectura_gestor
ON public.adjuntos
FOR SELECT
TO authenticated
USING (
    private.es_gestor()
    AND EXISTS (
        SELECT 1
        FROM public.reservas r
        WHERE r.id = adjuntos.reserva_id
          AND private.puede_ver_solicitud(
              r.solicitud_id
          )
    )
);

GRANT SELECT ON public.adjuntos
TO authenticated;

-- =========================================
-- 14. MOVIMIENTOS FINANCIEROS
-- =========================================

CREATE POLICY movimientos_costos_lectura
ON public.movimientos_costos
FOR SELECT
TO authenticated
USING (
    private.es_gestor()
    AND EXISTS (
        SELECT 1
        FROM public.reservas r
        WHERE r.id = movimientos_costos.reserva_id
          AND private.puede_ver_solicitud(
              r.solicitud_id
          )
    )
);

GRANT SELECT ON public.movimientos_costos
TO authenticated;

-- =========================================
-- 15. HISTORIAL
-- =========================================

-- El historial tecnico completo solo
-- estara disponible para gestores.

CREATE POLICY historial_lectura_gestor
ON public.historial_solicitudes
FOR SELECT
TO authenticated
USING (
    private.es_gestor()
    AND private.puede_ver_solicitud(
        solicitud_id
    )
);

GRANT SELECT ON public.historial_solicitudes
TO authenticated;

-- =========================================
-- 16. NOTIFICACIONES
-- =========================================

CREATE POLICY notificaciones_lectura_propia
ON public.notificaciones
FOR SELECT
TO authenticated
USING (
    private.empleado_actual() IS NOT NULL
    AND destinatario_id = auth.uid()
);

GRANT SELECT ON public.notificaciones
TO authenticated;

-- =========================================
-- 17. IMPORTACIONES
-- =========================================

CREATE POLICY importaciones_lectura_gestor
ON public.historial_importaciones
FOR SELECT
TO authenticated
USING (
    private.es_gestor()
);

GRANT SELECT ON public.historial_importaciones
TO authenticated;

-- =========================================
-- 18. DIRECTORIO SEGURO DE COLABORADORES
-- =========================================

CREATE OR REPLACE FUNCTION
public.listar_colaboradores_elegibles(
    p_busqueda TEXT DEFAULT ''
)
RETURNS TABLE (
    id UUID,
    nombre TEXT
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT e.id, e.nombre
    FROM public.empleados e
    JOIN public.profiles p
      ON p.empleado_id = e.id
    JOIN auth.users u
      ON u.id = p.id
    WHERE private.empleado_actual() IS NOT NULL
      AND e.activo = TRUE
      AND p.activo = TRUE
      AND u.email_confirmed_at IS NOT NULL
      AND lower(trim(u.email)) = e.correo
      AND (
          COALESCE(trim(p_busqueda), '') = ''
          OR e.nombre ILIKE
             '%' || trim(p_busqueda) || '%'
      )
    ORDER BY e.nombre, e.id
    LIMIT 100;
$$;

REVOKE ALL ON FUNCTION
public.listar_colaboradores_elegibles(TEXT)
FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION
public.listar_colaboradores_elegibles(TEXT)
TO authenticated;

-- =========================================
-- 19. IDENTIFICACION DE SESION
-- =========================================

CREATE OR REPLACE FUNCTION public.mi_sesion()
RETURNS TABLE (
    usuario_id UUID,
    empleado_id UUID,
    nombre TEXT,
    correo TEXT,
    rol public.rol_usuario
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT
        p.id,
        e.id,
        e.nombre,
        e.correo,
        p.rol
    FROM public.profiles p
    JOIN public.empleados e
      ON e.id = p.empleado_id
    WHERE p.id = auth.uid()
      AND e.id = private.empleado_actual();
$$;

REVOKE ALL ON FUNCTION public.mi_sesion()
FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION public.mi_sesion()
TO authenticated;

-- =========================================
-- 20. CIERRE PREVENTIVO DE ESCRITURA
-- =========================================

REVOKE INSERT, UPDATE, DELETE, TRUNCATE
ON ALL TABLES IN SCHEMA public
FROM PUBLIC, anon, authenticated;

ALTER DEFAULT PRIVILEGES IN SCHEMA public
REVOKE EXECUTE ON FUNCTIONS FROM PUBLIC;

COMMIT;
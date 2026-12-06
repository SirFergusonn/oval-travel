BEGIN;

-- OVAL TRAVEL
-- 05_security_auth.sql
-- Autenticacion y control de acceso

-- =========================================
-- 1. ESQUEMA PRIVADO
-- =========================================

CREATE SCHEMA IF NOT EXISTS private;

REVOKE ALL ON SCHEMA private
FROM PUBLIC, anon, authenticated;

-- =========================================
-- 2. IDENTIFICACION DEL USUARIO ACTIVO
-- =========================================

CREATE OR REPLACE FUNCTION private.empleado_actual()
RETURNS UUID
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT p.empleado_id
    FROM public.profiles p
    JOIN public.empleados e
        ON e.id = p.empleado_id
    JOIN auth.users u
        ON u.id = p.id
    WHERE p.id = auth.uid()
      AND p.activo = TRUE
      AND e.activo = TRUE
      AND u.email_confirmed_at IS NOT NULL
      AND lower(trim(u.email)) = e.correo;
$$;

CREATE OR REPLACE FUNCTION private.rol_actual()
RETURNS public.rol_usuario
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT p.rol
    FROM public.profiles p
    WHERE p.id = auth.uid()
      AND p.empleado_id =
          private.empleado_actual();
$$;

CREATE OR REPLACE FUNCTION private.es_gestor()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT COALESCE(
        private.rol_actual() IN (
            'gestor',
            'administrador'
        ),
        FALSE
    );
$$;

CREATE OR REPLACE FUNCTION private.es_administrador()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT COALESCE(
        private.rol_actual() = 'administrador',
        FALSE
    );
$$;

-- =========================================
-- 3. REGISTRO RESTRINGIDO
-- =========================================

CREATE OR REPLACE FUNCTION private.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_empleado_id UUID;
BEGIN

    IF NEW.email IS NULL THEN
        RAISE EXCEPTION
            'Se requiere un correo autorizado';
    END IF;

    SELECT e.id
    INTO v_empleado_id
    FROM public.empleados e
    WHERE e.correo = lower(trim(NEW.email))
      AND e.activo = TRUE;

    IF v_empleado_id IS NULL THEN
        RAISE EXCEPTION
            'Registro no autorizado';
    END IF;

    INSERT INTO public.profiles (
        id,
        empleado_id,
        rol,
        activo
    )
    VALUES (
        NEW.id,
        v_empleado_id,
        'consultor',
        TRUE
    );

    RETURN NEW;

END;
$$;

CREATE TRIGGER oval_travel_new_user
AFTER INSERT ON auth.users
FOR EACH ROW
EXECUTE FUNCTION private.handle_new_user();

-- =========================================
-- 4. ACTUALIZACION AUTOMATICA DE FECHAS
-- =========================================

CREATE OR REPLACE FUNCTION private.set_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
    NEW.updated_at := now();
    RETURN NEW;
END;
$$;

CREATE TRIGGER empleados_updated_at
BEFORE UPDATE ON public.empleados
FOR EACH ROW
EXECUTE FUNCTION private.set_updated_at();

CREATE TRIGGER profiles_updated_at
BEFORE UPDATE ON public.profiles
FOR EACH ROW
EXECUTE FUNCTION private.set_updated_at();

CREATE TRIGGER documentos_updated_at
BEFORE UPDATE ON public.documentos_viaje
FOR EACH ROW
EXECUTE FUNCTION private.set_updated_at();

CREATE TRIGGER proyectos_updated_at
BEFORE UPDATE ON public.proyectos
FOR EACH ROW
EXECUTE FUNCTION private.set_updated_at();

CREATE TRIGGER solicitudes_updated_at
BEFORE UPDATE ON public.solicitudes
FOR EACH ROW
EXECUTE FUNCTION private.set_updated_at();

CREATE TRIGGER servicios_updated_at
BEFORE UPDATE ON public.servicios
FOR EACH ROW
EXECUTE FUNCTION private.set_updated_at();

CREATE TRIGGER reservas_updated_at
BEFORE UPDATE ON public.reservas
FOR EACH ROW
EXECUTE FUNCTION private.set_updated_at();

-- =========================================
-- 5. PROTECCION DE FUNCIONES INTERNAS
-- =========================================

REVOKE ALL ON ALL FUNCTIONS IN SCHEMA private
FROM PUBLIC, anon, authenticated;

ALTER DEFAULT PRIVILEGES IN SCHEMA private
REVOKE EXECUTE ON FUNCTIONS FROM PUBLIC;

COMMIT;
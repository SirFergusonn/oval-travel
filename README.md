# Oval Travel

Aplicación interna para la gestión de viajes corporativos
de Oval Consultoría.

## Funcionalidades

### Consultores

- Solicitudes de viajes individuales y grupales.
- Viajes de ida, ida y regreso y multidestino.
- Itinerarios diferenciados por viajero.
- Vuelos, alojamiento y movilidad.
- Borradores, edición y duplicación de solicitudes.
- Consulta de viajes y reservas.
- Preferencias de viaje y programas de viajero frecuente.
- Notificaciones operativas.

### Gestores

- Bandeja de solicitudes.
- Asignación de responsables.
- Gestión de itinerarios y reservas.
- Comprobantes de reserva.
- Modificaciones y cancelaciones.
- Calendario de viajes.
- Costos por proyecto.
- Devoluciones y penalidades.
- Consulta de colaboradores y documentos de viaje.

### Administradores

- Importación de colaboradores y proyectos.
- Gestión de usuarios, roles y cuentas.

## Arquitectura

- Frontend: React, TypeScript y Vite.
- Estilos: Tailwind CSS.
- Consultas: TanStack React Query.
- Backend: Supabase y PostgreSQL.
- Autenticación: Supabase Auth.
- Almacenamiento: Supabase Storage.
- Despliegue previsto: Vercel.

## Desarrollo local

Instalar dependencias:

    npm ci

Iniciar aplicación:

    npm run dev

Validar código:

    npm run lint

Compilar para producción:

    npm run build

## Configuración

Configurar las variables de entorno requeridas
por src/lib/supabase.ts.

No almacenar credenciales privadas, bases de
colaboradores ni claves administrativas en Git.

## Seguridad

Los permisos efectivos deben aplicarse en Supabase.
La navegación del frontend no sustituye las políticas
de seguridad ni las validaciones del backend.

Las migraciones históricas y pruebas SQL se conservan.

## Mantenimiento

Priorizar simplicidad, estabilidad y facilidad de uso.

No incorporar dependencias ni funcionalidades que
no respondan a una necesidad operativa de Oval.

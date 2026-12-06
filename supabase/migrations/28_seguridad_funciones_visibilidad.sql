BEGIN;

REVOKE EXECUTE ON FUNCTION
    private.puede_ver_servicio(uuid),
    private.puede_ver_solicitud(uuid),
    private.puede_ver_viajero(uuid)
FROM PUBLIC, anon;

GRANT EXECUTE ON FUNCTION
    private.puede_ver_servicio(uuid),
    private.puede_ver_solicitud(uuid),
    private.puede_ver_viajero(uuid)
TO authenticated;

COMMIT;

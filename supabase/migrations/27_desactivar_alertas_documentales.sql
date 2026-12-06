BEGIN;

CREATE OR REPLACE FUNCTION
private.generar_alertas_documentales()
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
BEGIN
    RETURN 0;
END;
$function$;

COMMIT;

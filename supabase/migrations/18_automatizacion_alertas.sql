BEGIN;

CREATE EXTENSION IF NOT EXISTS pg_cron;

SELECT cron.schedule(
    'oval-travel-alertas',
    '*/30 * * * *',
    'SELECT private.ejecutar_motor_alertas();'
);

COMMIT;
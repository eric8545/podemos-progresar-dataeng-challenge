

-- Propuesta de solucion
-- Se ofrecen dos rutas: Ruta uno (higiene + realineación) 
-- otra solucion o ruta seria (ajuste de modelo + vistas/materializadas), escogiendo según el riesgo y las ventanas de mantenimiento que existan.




-- RUTA UNO — Higiene + realineación (bajo riesgo)
-- 3 Pasos

-- Paso 1
--Actualizar stats y ordenar físicamente
ANALYZE payments;
VACUUM SORT ONLY payments;  -- si unsorted alto; evaluar FULL si hay mucho bloat


/*
Paso 2

Ajustar dist/sort/encoding según patrón de acceso presente.
Patrón de reporteo: por el rango de fecha + agregación por grupo/crédito/sucursal (en caso de pagos semanales).
DISTKEY: group_id (o la entidad donde más se use el “join” con dimensión de créditos/grupos/etc).
SORTKEY (compound): (payment_date, group_id) para evitar lectura innecesaria por rango temporal y estabilidad en el orden.
ENCODE: ZSTD en VARCHAR/NUMERIC grandes; AZ64 en NUMERIC/DATE/INT (compatibilidad).

*/

CREATE TABLE payments_new
DISTKEY (group_id)
SORTKEY (payment_date, group_id)
AS
SELECT *
FROM payments
ENCODE AUTO;  -- O especificar columnas con ZSTD/AZ64 según tipo

-- Opcional: forzar encodes explícitos si AUTO no da lo óptimo:
-- ALTER TABLE payments_new ALTER COLUMN amount ENCODE AZ64; ...

-- Swap sin downtime prolongado:
BEGIN;
ALTER TABLE payments RENAME TO payments_old;
ALTER TABLE payments_new RENAME TO payments;
COMMIT;



/*

Paso 3.

Pasos de higiene continua
ANALYZE automático habilitado y VACUUM periódico (post-cargas grandes).
WLM: asignar/consolidar slots para la ventana de reporteo; revisar query_queue_time.

*/
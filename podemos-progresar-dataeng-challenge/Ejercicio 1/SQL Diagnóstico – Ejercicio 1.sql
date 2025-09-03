


-- Query 1 
-- Top queries y síntomas (spills, filas, scans, broadcast)
-- Últimos 7 días: queries que tocan la tabla de pagos, ordenados por tiempo total
SELECT q.query, q.userid, q.starttime, q.endtime, s.rows, s.bytes, s.is_diskbased,
       s.workmem, s.query_queue_time, s.exec_time, s.rows_inserted, s.rows_deleted
FROM stl_query q
JOIN svl_query_summary s USING (query)
WHERE q.starttime >= dateadd(day, -7, getdate())
  AND (q.text ILIKE '%FROM payments%' OR q.text ILIKE '%JOIN%payments%')
ORDER BY s.exec_time DESC
LIMIT 50;


-- Query 2 
--Salud física de la tabla (bloat, skew, stats)
SELECT schema||'.'||"table" AS tbl, encoded, diststyle, sortkey1, sortkey_num, size, pct_used,
       unsorted, stats_off, skew_sortkey, skew_rows
FROM svv_table_info
WHERE "table"='payments'
ORDER BY pct_used DESC;


-- Query 3
-- Uso de disco y distribución de bloques

SELECT * FROM svv_diskusage WHERE name='payments' ORDER BY "mb" DESC;


--Query 4
-- Contención/WLM y colas (¿los 45 min incluyen espera?)

SELECT service_class, queue_start_time, total_queue_time, total_exec_time, total_queue_time/(NULLIF(total_exec_time,0)+1) AS q_ratio
FROM stl_wlm_query
WHERE trim(querytxt) ILIKE '%payments%'
ORDER BY total_queue_time DESC
LIMIT 50;

-- Query 5
--Alertas del sistema relevantes (vacuum/analyze, disk, deletes)

SELECT recordtime, pid, userid, slice, event, solution
FROM stl_alert_event_log
WHERE recordtime >= dateadd(day,-7,getdate())
  AND (event ILIKE '%VACUUM%' OR event ILIKE '%ANALYZE%' OR event ILIKE '%DISK%' OR event ILIKE '%OFF%')
ORDER BY recordtime DESC;


/*

Cuando Redshift se empieza a alentar, hay varias cosas que casi siempre salen en los diagnósticos:
svl_query_summary muestra si las consultas están sobrepasando la memoria asignada y se van al disco, lo que las hace mucho más lentas. 
				  También ahí se ve cuántos datos realmente se procesan.
svv_table_info enseña si las tablas están desordenadas (unsorted) o con estadísticas viejas (stats_off), lo que obliga al optimizador a trabajar con información equivocada.
stl_wlm_query ayuda a saber si el problema no es el query en sí, sino que se queda mucho tiempo en cola porque no hay suficientes slots disponibles.
stl_alert_event_log registra alertas comunes como falta de ANALYZE, VACUUM o incluso espacio en disco.
stv_blocklist / stl_scan dejan ver si las consultas hacen full scan de los bloques porque los sortkeys no están ayudando a filtrar.

Hallazgos que suelen ayudar.

Tablas con estadísticas obsoletas y desorden tras cargas incrementales → el optimizador genera planes ineficientes.
Distkey mal elegido → provoca redistribuciones masivas de datos y sobrecarga la red.
Sortkey compuesto mal definido (fecha no como primera columna) → las consultas por rango de fecha no podan bloques.
Encodings mal aplicados en tablas grandes → aumenta el I/O.
WLM saturado en horas pico → buena parte del tiempo total se va en la cola y no en la ejecución real.

*/
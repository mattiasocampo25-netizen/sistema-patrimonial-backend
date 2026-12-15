-- Diagnóstico de solo lectura para identificar el formato real de los 160
-- rótulos anteriores. No modifica bienes ni auditoría.
WITH codigos AS (
  SELECT n::text AS rotulo_actual,
         '28-01-07-01-' || lpad((n - 118)::text, 4, '0') AS rotulo_correcto
  FROM generate_series(166, 325) AS serie(n)
), coincidencias AS (
  SELECT c.rotulo_actual,
         c.rotulo_correcto,
         b.id,
         b.data->>'rotulo' AS rotulo_guardado,
         b.data->>'descripcion' AS descripcion_guardada,
         b.data->>'fechaAdquisicion' AS fecha_guardada,
         b.data->>'dependencia' AS dependencia
  FROM codigos c
  LEFT JOIN bens b ON b.data->>'rotulo' = c.rotulo_actual
)
SELECT rotulo_actual,
       rotulo_correcto,
       count(id) AS cantidad_encontrada,
       string_agg(DISTINCT coalesce(descripcion_guardada, '[sin descripción]'), ' | ') AS descripcion_en_sistema,
       string_agg(DISTINCT coalesce(fecha_guardada, '[sin fecha]'), ' | ') AS fecha_en_sistema,
       string_agg(DISTINCT coalesce(dependencia, '[sin dependencia]'), ' | ') AS dependencia
FROM coincidencias
GROUP BY rotulo_actual, rotulo_correcto
HAVING count(id) <> 1
    OR bool_or(id IS NOT NULL AND lower(trim(coalesce(descripcion_guardada, ''))) NOT LIKE '%silla%apilable%')
    OR bool_or(id IS NOT NULL AND coalesce(fecha_guardada, '') NOT ILIKE '%1995%')
ORDER BY rotulo_actual::integer;

-- Resumen para interpretar el resultado anterior.
WITH codigos AS (
  SELECT n::text AS rotulo_actual FROM generate_series(166, 325) AS serie(n)
), coincidencias AS (
  SELECT c.rotulo_actual, b.id, b.data->>'descripcion' AS descripcion,
         b.data->>'fechaAdquisicion' AS fecha
  FROM codigos c LEFT JOIN bens b ON b.data->>'rotulo' = c.rotulo_actual
)
SELECT count(*) AS codigos_evaluados,
       count(*) FILTER (WHERE cantidad = 1) AS codigos_con_un_bien,
       count(*) FILTER (WHERE cantidad = 0) AS codigos_sin_bien,
       count(*) FILTER (WHERE cantidad > 1) AS codigos_duplicados,
       count(*) FILTER (WHERE cantidad = 1 AND descripcion_ok) AS unicos_con_descripcion_silla_apilable,
       count(*) FILTER (WHERE cantidad = 1 AND fecha_ok) AS unicos_con_fecha_1995
FROM (
  SELECT rotulo_actual,
         count(id) AS cantidad,
         bool_or(lower(trim(coalesce(descripcion, ''))) LIKE '%silla%apilable%') AS descripcion_ok,
         bool_or(coalesce(fecha, '') ILIKE '%1995%') AS fecha_ok
  FROM coincidencias
  GROUP BY rotulo_actual
) resumen;

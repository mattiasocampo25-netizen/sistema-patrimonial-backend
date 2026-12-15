-- Consulta única, de solo lectura. Devuelve las filas candidatas para comparar
-- bienes con rótulos repetidos; no realiza modificaciones.
SELECT
  b.id,
  b.data->>'rotulo' AS rotulo_actual,
  '28-01-07-01-' || lpad(((b.data->>'rotulo')::integer - 118)::text, 4, '0') AS rotulo_correcto_propuesto,
  b.data->>'descripcion' AS descripcion,
  b.data->>'fechaAdquisicion' AS fecha_adquisicion,
  b.data->>'dependencia' AS dependencia,
  b.data->>'ubicacion' AS ubicacion,
  b.data->>'funcionario' AS funcionario
FROM bens b
WHERE b.data->>'rotulo' ~ '^[0-9]+$'
  AND (b.data->>'rotulo')::integer BETWEEN 166 AND 325
  AND (
    coalesce(b.data->>'descripcion', '') ILIKE '%silla%'
    OR coalesce(b.data->>'fechaAdquisicion', '') ILIKE '%1995%'
  )
ORDER BY (b.data->>'rotulo')::integer, b.data->>'descripcion', b.id;

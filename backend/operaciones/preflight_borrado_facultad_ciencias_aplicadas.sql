-- Solo lectura: muestra el alcance potencial de depurar el inventario de
-- Facultad de Ciencias Aplicadas. No modifica ni elimina datos.
-- Ejecutar en Supabase SQL Editor con una cuenta con permiso de lectura.
WITH objetivo AS (
  SELECT id
  FROM public.bens
  WHERE lower(btrim(coalesce(data ->> 'dependencia', ''))) =
        lower(btrim('Facultad de Ciencias Aplicadas'))
)
SELECT 'Bienes en inventario (bens)' AS registro, count(*)::bigint AS cantidad
FROM objetivo
UNION ALL
SELECT 'FC-10 de la dependencia o vinculados a sus bienes', count(*)::bigint
FROM public.fc10 f
WHERE lower(btrim(coalesce(f.data ->> 'dependencia', ''))) =
      lower(btrim('Facultad de Ciencias Aplicadas'))
   OR coalesce(f.data ->> 'bienId', f.data ->> 'bien_id') IN (SELECT id FROM objetivo)
UNION ALL
SELECT 'FC-11 de la dependencia o con bienes asociados', count(DISTINCT f.id)::bigint
FROM public.fc11 f
LEFT JOIN LATERAL jsonb_array_elements(
  CASE WHEN jsonb_typeof(f.data -> 'bienesSnapshot') = 'array'
       THEN f.data -> 'bienesSnapshot' ELSE '[]'::jsonb END
) AS item(value) ON true
WHERE lower(btrim(coalesce(f.data ->> 'dependenciaRemitente', ''))) =
        lower(btrim('Facultad de Ciencias Aplicadas'))
   OR lower(btrim(coalesce(f.data ->> 'dependenciaDestinataria', ''))) =
        lower(btrim('Facultad de Ciencias Aplicadas'))
   OR coalesce(item.value ->> 'id', item.value ->> 'bienId') IN (SELECT id FROM objetivo)
   OR coalesce(f.data ->> 'bienId', f.data ->> 'bien_id') IN (SELECT id FROM objetivo)
   OR coalesce(f.data #>> '{bienSnapshot,id}', f.data #>> '{bienSnapshot,bienId}') IN (SELECT id FROM objetivo)
UNION ALL
SELECT 'FC-04 de la dependencia o con bienes asociados', count(DISTINCT f.id)::bigint
FROM public.fc04 f
LEFT JOIN LATERAL jsonb_array_elements(
  CASE WHEN jsonb_typeof(f.data -> 'bienesSnapshot') = 'array'
       THEN f.data -> 'bienesSnapshot' ELSE '[]'::jsonb END
) AS item(value) ON true
WHERE lower(btrim(coalesce(f.data ->> 'dependencia', ''))) =
      lower(btrim('Facultad de Ciencias Aplicadas'))
   OR coalesce(item.value ->> 'id', item.value ->> 'bienId') IN (SELECT id FROM objetivo)
UNION ALL
SELECT 'Notificaciones/solicitudes de la dependencia', count(*)::bigint
FROM public.notificaciones n
WHERE lower(btrim(coalesce(n.data ->> 'dependencia', ''))) =
      lower(btrim('Facultad de Ciencias Aplicadas'))
   OR coalesce(n.data ->> 'bienId', n.data ->> 'bien_id') IN (SELECT id FROM objetivo);

-- Borrado permanente solicitado para Facultad de Ciencias Aplicadas.
-- Ejecutar como postgres desde Supabase SQL Editor tras autorización final.
-- El script aborta si la cantidad ya no es 2.331 o si aparece algún formulario
-- o notificación asociada. Solo elimina filas de public.bens.
BEGIN;

DO $$
DECLARE
  v_dependencia CONSTANT text := 'Facultad de Ciencias Aplicadas';
  v_esperados CONSTANT bigint := 2331;
  v_bienes bigint;
  v_fc10 bigint;
  v_fc11 bigint;
  v_fc04 bigint;
  v_notificaciones bigint;
  v_eliminados bigint;
BEGIN
  -- Evita que esos bienes cambien mientras se comprueban y eliminan.
  PERFORM 1
  FROM public.bens
  WHERE lower(btrim(coalesce(data ->> 'dependencia', ''))) = lower(btrim(v_dependencia))
  FOR UPDATE;

  SELECT count(*) INTO v_bienes
  FROM public.bens
  WHERE lower(btrim(coalesce(data ->> 'dependencia', ''))) = lower(btrim(v_dependencia));

  IF v_bienes <> v_esperados THEN
    RAISE EXCEPTION 'Borrado cancelado: se esperaban % bienes y ahora hay %.', v_esperados, v_bienes;
  END IF;

  SELECT count(*) INTO v_fc10
  FROM public.fc10 f
  WHERE lower(btrim(coalesce(f.data ->> 'dependencia', ''))) = lower(btrim(v_dependencia))
     OR coalesce(f.data ->> 'bienId', f.data ->> 'bien_id') IN (
       SELECT b.id FROM public.bens b
       WHERE lower(btrim(coalesce(b.data ->> 'dependencia', ''))) = lower(btrim(v_dependencia))
     );

  SELECT count(DISTINCT f.id) INTO v_fc11
  FROM public.fc11 f
  LEFT JOIN LATERAL jsonb_array_elements(
    CASE WHEN jsonb_typeof(f.data -> 'bienesSnapshot') = 'array'
         THEN f.data -> 'bienesSnapshot' ELSE '[]'::jsonb END
  ) AS item(value) ON true
  WHERE lower(btrim(coalesce(f.data ->> 'dependenciaRemitente', ''))) = lower(btrim(v_dependencia))
     OR lower(btrim(coalesce(f.data ->> 'dependenciaDestinataria', ''))) = lower(btrim(v_dependencia))
     OR coalesce(item.value ->> 'id', item.value ->> 'bienId') IN (
       SELECT b.id FROM public.bens b
       WHERE lower(btrim(coalesce(b.data ->> 'dependencia', ''))) = lower(btrim(v_dependencia))
     )
     OR coalesce(f.data ->> 'bienId', f.data ->> 'bien_id') IN (
       SELECT b.id FROM public.bens b
       WHERE lower(btrim(coalesce(b.data ->> 'dependencia', ''))) = lower(btrim(v_dependencia))
     )
     OR coalesce(f.data #>> '{bienSnapshot,id}', f.data #>> '{bienSnapshot,bienId}') IN (
       SELECT b.id FROM public.bens b
       WHERE lower(btrim(coalesce(b.data ->> 'dependencia', ''))) = lower(btrim(v_dependencia))
     );

  SELECT count(DISTINCT f.id) INTO v_fc04
  FROM public.fc04 f
  LEFT JOIN LATERAL jsonb_array_elements(
    CASE WHEN jsonb_typeof(f.data -> 'bienesSnapshot') = 'array'
         THEN f.data -> 'bienesSnapshot' ELSE '[]'::jsonb END
  ) AS item(value) ON true
  WHERE lower(btrim(coalesce(f.data ->> 'dependencia', ''))) = lower(btrim(v_dependencia))
     OR coalesce(item.value ->> 'id', item.value ->> 'bienId') IN (
       SELECT b.id FROM public.bens b
       WHERE lower(btrim(coalesce(b.data ->> 'dependencia', ''))) = lower(btrim(v_dependencia))
     );

  SELECT count(*) INTO v_notificaciones
  FROM public.notificaciones n
  WHERE lower(btrim(coalesce(n.data ->> 'dependencia', ''))) = lower(btrim(v_dependencia))
     OR coalesce(n.data ->> 'bienId', n.data ->> 'bien_id') IN (
       SELECT b.id FROM public.bens b
       WHERE lower(btrim(coalesce(b.data ->> 'dependencia', ''))) = lower(btrim(v_dependencia))
     );

  IF v_fc10 + v_fc11 + v_fc04 + v_notificaciones <> 0 THEN
    RAISE EXCEPTION 'Borrado cancelado: aparecieron registros asociados (FC-10 %, FC-11 %, FC-04 %, notificaciones %).',
      v_fc10, v_fc11, v_fc04, v_notificaciones;
  END IF;

  DELETE FROM public.bens
  WHERE lower(btrim(coalesce(data ->> 'dependencia', ''))) = lower(btrim(v_dependencia));
  GET DIAGNOSTICS v_eliminados = ROW_COUNT;

  IF v_eliminados <> v_esperados THEN
    RAISE EXCEPTION 'Borrado cancelado: se eliminaron % filas, no las % esperadas.', v_eliminados, v_esperados;
  END IF;

  RAISE NOTICE 'Se eliminaron % bienes de %; no había formularios ni notificaciones asociados.',
    v_eliminados, v_dependencia;
END
$$;

COMMIT;

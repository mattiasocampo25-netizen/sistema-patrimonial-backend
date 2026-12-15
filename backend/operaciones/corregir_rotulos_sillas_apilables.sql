-- Corrección controlada de 160 bienes del Rectorado: "Silla apilables".
-- Ejecutar en Supabase SQL Editor. La transacción aborta completa si algún
-- código/fila no coincide de forma única o si algún rótulo destino ya existe.
BEGIN;

CREATE TEMP TABLE _mapa_rotulos_sillas ON COMMIT DROP AS
SELECT n::text AS rotulo_actual,
       '28-01-07-01-' || lpad((n - 118)::text, 4, '0') AS rotulo_correcto
FROM generate_series(166, 325) AS serie(n);

DO $$
DECLARE
  cantidad_esperada integer;
  cantidad_coincidencias integer;
  cantidad_conflictos integer;
  codigos_no_unicos integer;
BEGIN
  SELECT count(*) INTO cantidad_esperada FROM _mapa_rotulos_sillas;

  SELECT count(*) INTO cantidad_coincidencias
  FROM _mapa_rotulos_sillas m
  JOIN bens b
    ON ltrim(coalesce(b.data->>'rotulo', ''), '0') = m.rotulo_actual
   AND lower(trim(coalesce(b.data->>'descripcion', ''))) = 'silla apilables'
   AND left(coalesce(b.data->>'fechaAdquisicion', ''), 10) = '1995-10-17'
   AND lower(trim(coalesce(b.data->>'dependencia', ''))) = 'rectorado';

  IF cantidad_esperada <> 160 OR cantidad_coincidencias <> cantidad_esperada THEN
    RAISE EXCEPTION 'Se cancela: se esperaban 160 bienes únicos y coincidentes; mapa %, coincidencias %. No se modificó ningún registro.',
      cantidad_esperada, cantidad_coincidencias;
  END IF;

  SELECT count(*) INTO codigos_no_unicos
  FROM (
    SELECT m.rotulo_actual
    FROM _mapa_rotulos_sillas m
    LEFT JOIN bens b
      ON ltrim(coalesce(b.data->>'rotulo', ''), '0') = m.rotulo_actual
     AND lower(trim(coalesce(b.data->>'descripcion', ''))) = 'silla apilables'
     AND left(coalesce(b.data->>'fechaAdquisicion', ''), 10) = '1995-10-17'
     AND lower(trim(coalesce(b.data->>'dependencia', ''))) = 'rectorado'
    GROUP BY m.rotulo_actual
    HAVING count(b.id) <> 1
  ) AS codigos_incorrectos;

  IF codigos_no_unicos > 0 THEN
    RAISE EXCEPTION 'Se cancela: % de los códigos actuales no identifican exactamente un bien. No se modificó ningún registro.', codigos_no_unicos;
  END IF;

  SELECT count(*) INTO cantidad_conflictos
  FROM _mapa_rotulos_sillas m
  JOIN bens b ON b.data->>'rotulo' = m.rotulo_correcto
  WHERE NOT EXISTS (
    SELECT 1 FROM bens origen
    WHERE ltrim(coalesce(origen.data->>'rotulo', ''), '0') = m.rotulo_actual
      AND lower(trim(coalesce(origen.data->>'descripcion', ''))) = 'silla apilables'
      AND left(coalesce(origen.data->>'fechaAdquisicion', ''), 10) = '1995-10-17'
      AND lower(trim(coalesce(origen.data->>'dependencia', ''))) = 'rectorado'
  );

  IF cantidad_conflictos > 0 THEN
    RAISE EXCEPTION 'Se cancela: % rótulos correctos ya están ocupados por otros bienes. No se modificó ningún registro.', cantidad_conflictos;
  END IF;
END $$;

CREATE TEMP TABLE _bienes_rotulos_actualizados ON COMMIT DROP AS
SELECT b.id,
       m.rotulo_actual,
       m.rotulo_correcto,
       b.data->>'dependencia' AS dependencia
FROM bens b
JOIN _mapa_rotulos_sillas m ON ltrim(coalesce(b.data->>'rotulo', ''), '0') = m.rotulo_actual
WHERE lower(trim(coalesce(b.data->>'descripcion', ''))) = 'silla apilables'
  AND left(coalesce(b.data->>'fechaAdquisicion', ''), 10) = '1995-10-17'
  AND lower(trim(coalesce(b.data->>'dependencia', ''))) = 'rectorado';

DO $$
DECLARE
  actualizados integer;
BEGIN
  UPDATE bens b
  SET data = jsonb_set(b.data, '{rotulo}', to_jsonb(t.rotulo_correcto), true),
      updated_at = now()
  FROM _bienes_rotulos_actualizados t
  WHERE b.id = t.id;

  GET DIAGNOSTICS actualizados = ROW_COUNT;
  IF actualizados <> 160 THEN
    RAISE EXCEPTION 'Se cancela: se actualizaron % de 160 filas esperadas.', actualizados;
  END IF;

  SELECT count(*) INTO actualizados FROM _bienes_rotulos_actualizados;
  IF actualizados <> 160 THEN
    RAISE EXCEPTION 'Se cancela: se identificaron % de 160 filas esperadas.', actualizados;
  END IF;
END $$;

INSERT INTO auditoria
  (id, tiporegistro, usuariodestino, titulo, mensaje, leido, fecha, bienid, accion, usuario, dependencia)
SELECT gen_random_uuid()::text,
       'AUDITORIA',
       NULL,
       'CORRECCION_MASIVA - BIEN',
       jsonb_build_object(
         'descripcion', 'Silla apilables',
         'fechaAdquisicion', '17/10/1995',
         'rotulo', jsonb_build_object('antes', rotulo_actual, 'despues', rotulo_correcto)
       )::text,
       0,
       now()::text,
       id,
       'CORRECCION_MASIVA_ROTULOS',
       'correccion_masiva_rotulos',
       dependencia
FROM _bienes_rotulos_actualizados;

SELECT count(*) AS bienes_corregidos FROM _bienes_rotulos_actualizados;
SELECT rotulo_actual, rotulo_correcto FROM _bienes_rotulos_actualizados ORDER BY rotulo_actual::integer;

COMMIT;

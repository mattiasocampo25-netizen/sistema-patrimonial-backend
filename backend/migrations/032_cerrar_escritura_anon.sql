-- El rol anon solo necesita leer el muro global y ejecutar la vista pública
-- del QR mediante su RPC. No debe tener escritura directa sobre ninguna tabla.
DO $$
DECLARE
  tabla text;
BEGIN
  FOREACH tabla IN ARRAY ARRAY[
    'app_config','audit_logs','auditoria','bens','configuracion_sistema',
    'dependencias','enlaces_inventario','estructuras','fc04','fc10','fc11',
    'funcionarios','notificaciones','resumen_inventario_dependencia',
    'schema_migrations','ubicaciones','usuarios'
  ] LOOP
    EXECUTE format('REVOKE INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER ON TABLE public.%I FROM anon', tabla);
  END LOOP;
END $$;

GRANT SELECT ON TABLE public.app_config TO anon;

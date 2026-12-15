-- Rol de solo lectura para consultar bienes de cualquier dependencia.
-- El cargo `inventory_viewer` solo concede SELECT en public.bens. No otorga
-- privilegios de administrador/desarrollador ni acceso a documentos de baja,
-- FC-10, FC-11, padrón de funcionarios, ubicaciones o perfiles ajenos.
-- Aplicar una sola vez en Supabase SQL Editor como postgres.
BEGIN;

CREATE OR REPLACE FUNCTION public.es_consultor_inventario_actual()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
  SELECT lower(btrim(coalesce(public.cargo_actual(), ''))) IN (
    'inventory_viewer', 'consulta de inventario',
    'consultor de inventario', 'visor de inventario'
  );
$$;
REVOKE ALL ON FUNCTION public.es_consultor_inventario_actual() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.es_consultor_inventario_actual() TO authenticated;

-- Inventario: los consultores pueden leer todas las dependencias. La escritura
-- sigue limitada al admin o al usuario normal de su dependencia.
DROP POLICY IF EXISTS "Bienes: lectura por dependencia" ON public.bens;
CREATE POLICY "Bienes: lectura por dependencia"
  ON public.bens FOR SELECT TO authenticated
  USING (
    public.es_privilegiado_actual()
    OR public.es_consultor_inventario_actual()
    OR lower(coalesce(data ->> 'dependencia', ''))
       = lower(coalesce(public.dependencia_actual(), ''))
  );

DROP POLICY IF EXISTS "Bienes: edición por dependencia" ON public.bens;
CREATE POLICY "Bienes: edición por dependencia"
  ON public.bens FOR UPDATE TO authenticated
  USING (
    public.es_privilegiado_actual()
    OR (
      NOT public.es_consultor_inventario_actual()
      AND lower(coalesce(data ->> 'dependencia', ''))
          = lower(coalesce(public.dependencia_actual(), ''))
    )
  )
  WITH CHECK (
    public.es_privilegiado_actual()
    OR (
      NOT public.es_consultor_inventario_actual()
      AND lower(coalesce(data ->> 'dependencia', ''))
          = lower(coalesce(public.dependencia_actual(), ''))
    )
  );

-- FC-04, FC-10 y FC-11 no son parte del rol de consulta. El usuario normal
-- conserva su lectura por dependencia; admins y desarrolladores conservan todo.
DROP POLICY IF EXISTS "FC-04: lectura por dependencia" ON public.fc04;
CREATE POLICY "FC-04: lectura por dependencia"
  ON public.fc04 FOR SELECT TO authenticated
  USING (
    public.es_privilegiado_actual()
    OR (
      NOT public.es_consultor_inventario_actual()
      AND lower(coalesce(data ->> 'dependencia', ''))
          = lower(coalesce(public.dependencia_actual(), ''))
    )
  );

DROP POLICY IF EXISTS "FC-10: lectura por dependencia" ON public.fc10;
CREATE POLICY "FC-10: lectura por dependencia"
  ON public.fc10 FOR SELECT TO authenticated
  USING (
    public.es_privilegiado_actual()
    OR (
      NOT public.es_consultor_inventario_actual()
      AND lower(coalesce(data ->> 'dependencia', ''))
          = lower(coalesce(public.dependencia_actual(), ''))
    )
  );

DROP POLICY IF EXISTS "FC-11: admin ve todo, funcionario solo su dependencia (origen o destino)" ON public.fc11;
DROP POLICY IF EXISTS "FC-11: lectura por dependencia" ON public.fc11;
CREATE POLICY "FC-11: admin ve todo, funcionario solo su dependencia (origen o destino)"
  ON public.fc11 FOR SELECT TO authenticated
  USING (
    public.es_privilegiado_actual()
    OR (
      NOT public.es_consultor_inventario_actual()
      AND (
        lower(coalesce(data ->> 'dependenciaRemitente', ''))
          = lower(coalesce(public.dependencia_actual(), ''))
        OR lower(coalesce(data ->> 'dependenciaDestinataria', ''))
          = lower(coalesce(public.dependencia_actual(), ''))
      )
    )
  );

DROP POLICY IF EXISTS "FC-11: alta por dependencia remitente" ON public.fc11;
CREATE POLICY "FC-11: alta por dependencia remitente"
  ON public.fc11 FOR INSERT TO authenticated
  WITH CHECK (
    public.es_privilegiado_actual()
    OR (
      NOT public.es_consultor_inventario_actual()
      AND lower(coalesce(data ->> 'dependenciaRemitente', ''))
          = lower(coalesce(public.dependencia_actual(), ''))
      AND coalesce(data ->> 'estado', 'PENDIENTE_FIRMAS') = 'PENDIENTE_FIRMAS'
    )
  );

-- El consultor no recibe el padrón de personal ni la lista de perfiles ajenos.
DROP POLICY IF EXISTS "Funcionarios: privileged leen todo, el resto su dependencia" ON public.funcionarios;
CREATE POLICY "Funcionarios: privileged leen todo, el resto su dependencia"
  ON public.funcionarios FOR SELECT TO authenticated
  USING (
    public.es_privilegiado_actual()
    OR (
      NOT public.es_consultor_inventario_actual()
      AND lower(coalesce(funcionarios.dependencia, ''))
          = lower(coalesce(public.dependencia_actual(), ''))
    )
  );

DROP POLICY IF EXISTS "Funcionarios: cada quien registra en su dependencia" ON public.funcionarios;
CREATE POLICY "Funcionarios: cada quien registra en su dependencia"
  ON public.funcionarios FOR INSERT TO authenticated
  WITH CHECK (
    public.es_privilegiado_actual()
    OR (
      NOT public.es_consultor_inventario_actual()
      AND lower(coalesce(funcionarios.dependencia, ''))
          = lower(coalesce(public.dependencia_actual(), ''))
    )
  );

DROP POLICY IF EXISTS "Funcionarios: privileged modifican, el resto los suyos" ON public.funcionarios;
CREATE POLICY "Funcionarios: privileged modifican, el resto los suyos"
  ON public.funcionarios FOR UPDATE TO authenticated
  USING (
    public.es_privilegiado_actual()
    OR (
      NOT public.es_consultor_inventario_actual()
      AND lower(coalesce(funcionarios.dependencia, ''))
          = lower(coalesce(public.dependencia_actual(), ''))
    )
  )
  WITH CHECK (
    public.es_privilegiado_actual()
    OR (
      NOT public.es_consultor_inventario_actual()
      AND lower(coalesce(funcionarios.dependencia, ''))
          = lower(coalesce(public.dependencia_actual(), ''))
    )
  );

DROP POLICY IF EXISTS "Funcionarios: privileged borran, el resto los suyos" ON public.funcionarios;
CREATE POLICY "Funcionarios: privileged borran, el resto los suyos"
  ON public.funcionarios FOR DELETE TO authenticated
  USING (
    public.es_privilegiado_actual()
    OR (
      NOT public.es_consultor_inventario_actual()
      AND lower(coalesce(funcionarios.dependencia, ''))
          = lower(coalesce(public.dependencia_actual(), ''))
    )
  );

DROP POLICY IF EXISTS "Usuarios: privileged leen todo, el resto por dependencia" ON public.usuarios;
CREATE POLICY "Usuarios: privileged leen todo, el resto por dependencia"
  ON public.usuarios FOR SELECT TO authenticated
  USING (
    public.es_privilegiado_actual()
    OR lower(coalesce(usuarios.username, ''))
       = lower(coalesce(public.usuario_actual(), ''))
    OR (
      NOT public.es_consultor_inventario_actual()
      AND lower(coalesce(usuarios.dependencia, ''))
          = lower(coalesce(public.dependencia_actual(), ''))
    )
  );

-- Una selección de dependencia en pantalla nunca abre catálogos o trámites.
DROP POLICY IF EXISTS "Ubicaciones: privileged leen todo, el resto su dependencia" ON public.ubicaciones;
CREATE POLICY "Ubicaciones: privileged leen todo, el resto su dependencia"
  ON public.ubicaciones FOR SELECT TO authenticated
  USING (
    public.es_privilegiado_actual()
    OR (
      NOT public.es_consultor_inventario_actual()
      AND lower(coalesce(ubicaciones.dependencia, ''))
          = lower(coalesce(public.dependencia_actual(), ''))
    )
  );

DROP POLICY IF EXISTS "Estructuras: cualquiera puede proponer una unidad" ON public.estructuras;
CREATE POLICY "Estructuras: cualquiera puede proponer una unidad"
  ON public.estructuras FOR INSERT TO authenticated
  WITH CHECK (NOT public.es_consultor_inventario_actual());

DROP POLICY IF EXISTS "Notificaciones: lectura por dependencia" ON public.notificaciones;
CREATE POLICY "Notificaciones: lectura por dependencia"
  ON public.notificaciones FOR SELECT TO authenticated
  USING (
    public.es_privilegiado_actual()
    OR (
      NOT public.es_consultor_inventario_actual()
      AND lower(coalesce(data ->> 'dependencia', ''))
          = lower(coalesce(public.dependencia_actual(), ''))
    )
    OR (
      data ->> 'tipoRegistro' = 'NOTIFICACION'
      AND lower(coalesce(data ->> 'usuarioDestino', '')) IN (
        lower(coalesce(public.usuario_actual(), '')), 'todos'
      )
    )
  );

DROP POLICY IF EXISTS "Notificaciones: alta propia o privilegiada" ON public.notificaciones;
CREATE POLICY "Notificaciones: alta propia o privilegiada"
  ON public.notificaciones FOR INSERT TO authenticated
  WITH CHECK (
    public.es_privilegiado_actual()
    OR (
      NOT public.es_consultor_inventario_actual()
      AND lower(coalesce(data ->> 'dependencia', ''))
          = lower(coalesce(public.dependencia_actual(), ''))
      AND lower(coalesce(data ->> 'solicitante', ''))
          = lower(coalesce(public.usuario_actual(), ''))
    )
  );

DROP POLICY IF EXISTS "Notificaciones: actualiza administración o avisos propios" ON public.notificaciones;
CREATE POLICY "Notificaciones: actualiza administración o avisos propios"
  ON public.notificaciones FOR UPDATE TO authenticated
  USING (
    public.es_privilegiado_actual()
    OR (
      NOT public.es_consultor_inventario_actual()
      AND coalesce(data ->> 'tipo', '') NOT IN ('BAJA_BIEN', 'BAJA_FUNCIONARIO')
      AND (
        (
          lower(coalesce(data ->> 'dependencia', ''))
            = lower(coalesce(public.dependencia_actual(), ''))
          AND lower(coalesce(data ->> 'usuarioDestino', 'todos'))
            IN (lower(coalesce(public.usuario_actual(), '')), 'todos')
        )
        OR (
          data ->> 'tipoRegistro' = 'NOTIFICACION'
          AND lower(coalesce(data ->> 'usuarioDestino', ''))
              = lower(coalesce(public.usuario_actual(), ''))
        )
      )
    )
  )
  WITH CHECK (
    public.es_privilegiado_actual()
    OR (
      NOT public.es_consultor_inventario_actual()
      AND coalesce(data ->> 'tipo', '') NOT IN ('BAJA_BIEN', 'BAJA_FUNCIONARIO')
      AND (
        (
          lower(coalesce(data ->> 'dependencia', ''))
            = lower(coalesce(public.dependencia_actual(), ''))
          AND lower(coalesce(data ->> 'usuarioDestino', 'todos'))
            IN (lower(coalesce(public.usuario_actual(), '')), 'todos')
        )
        OR (
          data ->> 'tipoRegistro' = 'NOTIFICACION'
          AND lower(coalesce(data ->> 'usuarioDestino', ''))
              = lower(coalesce(public.usuario_actual(), ''))
        )
      )
    )
  );

DROP POLICY IF EXISTS "Notificaciones: elimina administración o avisos comunes" ON public.notificaciones;
CREATE POLICY "Notificaciones: elimina administración o avisos comunes"
  ON public.notificaciones FOR DELETE TO authenticated
  USING (
    public.es_privilegiado_actual()
    OR (
      NOT public.es_consultor_inventario_actual()
      AND coalesce(data ->> 'tipo', '') NOT IN ('BAJA_BIEN', 'BAJA_FUNCIONARIO')
      AND coalesce(data ->> 'accion', '') <> 'anuncio'
      AND data ->> 'tipoRegistro' = 'NOTIFICACION'
      AND lower(coalesce(data ->> 'usuarioDestino', ''))
          = lower(coalesce(public.usuario_actual(), ''))
    )
  );

-- La RPC de solicitud es SECURITY DEFINER y evita las policies de INSERT.
-- Revalida el rol dentro de la propia función para que el perfil de consulta
-- tampoco pueda crear bajas llamándola directamente.
CREATE OR REPLACE FUNCTION public.crear_solicitud_baja(
  p_solicitud_id text,
  p_tipo text,
  p_entidad_id text,
  p_motivo text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
  v_usuario text;
  v_dependencia_usuario text;
  v_dependencia_objetivo text;
  v_bien jsonb;
  v_funcionario record;
  v_solicitud jsonb;
BEGIN
  v_usuario := public.usuario_actual();
  v_dependencia_usuario := public.dependencia_actual();

  IF public.es_consultor_inventario_actual() THEN
    RAISE EXCEPTION 'El perfil de consulta de inventario no puede crear solicitudes.'
      USING ERRCODE = '42501';
  END IF;
  IF v_usuario IS NULL OR btrim(v_usuario) = '' THEN
    RAISE EXCEPTION 'No se pudo verificar al usuario autenticado. Cierra sesión y vuelve a ingresar.';
  END IF;
  IF p_solicitud_id IS NULL OR btrim(p_solicitud_id) = '' THEN
    RAISE EXCEPTION 'Falta el identificador de la solicitud.';
  END IF;
  IF p_tipo IS NULL OR p_tipo NOT IN ('BAJA_BIEN', 'BAJA_FUNCIONARIO') THEN
    RAISE EXCEPTION 'El tipo de solicitud de baja no es válido.';
  END IF;
  IF p_entidad_id IS NULL OR btrim(p_entidad_id) = '' THEN
    RAISE EXCEPTION 'No se indicó el bien o funcionario relacionado.';
  END IF;
  IF p_motivo IS NULL OR btrim(p_motivo) = '' THEN
    RAISE EXCEPTION 'Indica el motivo de la solicitud.';
  END IF;

  IF p_tipo = 'BAJA_BIEN' THEN
    SELECT b.data INTO v_bien FROM public.bens b WHERE b.id = p_entidad_id;
    IF NOT FOUND THEN RAISE EXCEPTION 'El bien ya no existe o no está disponible.'; END IF;
    v_dependencia_objetivo := v_bien ->> 'dependencia';
    IF NOT public.es_privilegiado_actual()
       AND (coalesce(btrim(v_dependencia_objetivo), '') = ''
         OR coalesce(btrim(v_dependencia_usuario), '') = ''
         OR lower(btrim(v_dependencia_objetivo)) <> lower(btrim(v_dependencia_usuario))) THEN
      RAISE EXCEPTION 'El bien no pertenece a tu dependencia actual. Actualiza el inventario y vuelve a intentarlo.';
    END IF;
    v_solicitud := jsonb_build_object(
      'id', p_solicitud_id, 'bienId', p_entidad_id,
      'rotulo', v_bien ->> 'rotulo', 'descripcion', v_bien ->> 'descripcion',
      'ubicacion', v_bien ->> 'ubicacion', 'funcionario', v_bien ->> 'funcionario',
      'solicitante', v_usuario, 'dependencia', v_dependencia_objetivo,
      'tipo', p_tipo, 'estado', 'PENDIENTE', 'motivo', btrim(p_motivo), 'created_at', now()
    );
  ELSE
    SELECT f.id::text AS id, f.nombre, f.cedula, f.dependencia INTO v_funcionario
      FROM public.funcionarios f WHERE f.id::text = p_entidad_id;
    IF NOT FOUND THEN RAISE EXCEPTION 'El funcionario ya no existe o no está disponible.'; END IF;
    v_dependencia_objetivo := v_funcionario.dependencia;
    IF NOT public.es_privilegiado_actual()
       AND (coalesce(btrim(v_dependencia_objetivo), '') = ''
         OR coalesce(btrim(v_dependencia_usuario), '') = ''
         OR lower(btrim(v_dependencia_objetivo)) <> lower(btrim(v_dependencia_usuario))) THEN
      RAISE EXCEPTION 'El funcionario no pertenece a tu dependencia actual. Actualiza el inventario y vuelve a intentarlo.';
    END IF;
    v_solicitud := jsonb_build_object(
      'id', p_solicitud_id, 'funcionarioId', v_funcionario.id,
      'nombre', v_funcionario.nombre, 'cedula', v_funcionario.cedula,
      'solicitante', v_usuario, 'dependencia', v_dependencia_objetivo,
      'tipo', p_tipo, 'estado', 'PENDIENTE', 'motivo', btrim(p_motivo), 'created_at', now()
    );
  END IF;

  INSERT INTO public.notificaciones (id, data) VALUES (p_solicitud_id, v_solicitud);
  RETURN v_solicitud;
END;
$$;

REVOKE ALL ON FUNCTION public.crear_solicitud_baja(text, text, text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.crear_solicitud_baja(text, text, text, text) TO authenticated;

COMMIT;

-- Validación sugerida como postgres: para un usuario con cargo
-- `inventory_viewer`, `SELECT count(*) FROM public.bens` debe incluir todas las
-- dependencias; `UPDATE public.bens ...` debe afectar cero filas; las lecturas
-- de fc04/fc10/fc11/funcionarios deben devolver cero filas.

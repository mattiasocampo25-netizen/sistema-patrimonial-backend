-- Ejecutar en Supabase SQL Editor antes de iniciar el trabajo en producción.
-- El frontend consulta esta fila al abrir y vuelve a consultarla cada minuto.
-- El rol desarrollador conserva acceso para verificar los cambios.
UPDATE public.app_config
SET en_mantenimiento = true,
    titulo = 'Estamos mejorando el sistema',
    mensaje = 'El inventario patrimonial estará disponible nuevamente al terminar la actualización.'
WHERE id = 'global';

-- Comprobar que la fila existe y el muro quedó activo.
SELECT id, en_mantenimiento, titulo, mensaje
FROM public.app_config
WHERE id = 'global';

-- Al finalizar y verificar el despliegue, ejecutar por separado:
-- UPDATE public.app_config SET en_mantenimiento = false WHERE id = 'global';

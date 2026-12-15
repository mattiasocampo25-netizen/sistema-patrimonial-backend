# SIGEP Print Agent

Agente local para imprimir etiquetas Brother QL-800 desde cualquier notebook Windows.

## Instalación

1. Instalar Node.js LTS, el controlador de Brother y b-PAC SDK/Client.
2. Abrir PowerShell como administrador en esta carpeta.
3. Ejecutar `Set-ExecutionPolicy -Scope Process Bypass` y luego `./install-agent.ps1`.
4. El instalador copia la plantilla a `C:\ProgramData\SIGEP\PrintAgent` y crea el inicio automático.

El agente escucha únicamente en `127.0.0.1:49190`; no expone la impresora a Internet ni consulta Supabase. Para quitarlo, ejecutar `./uninstall-agent.ps1` como administrador.

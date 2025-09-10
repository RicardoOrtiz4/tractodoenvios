@echo off
title TracTodo Server - LocalTunnel
color 0A
echo.
echo ========================================
echo    TRACTODO - SERVIDOR DE EVIDENCIAS
echo ========================================
echo.
echo ­ƒÜÇ Iniciando servidor TracTodo...
start /min "TracTodo Server" cmd /c "cd /d D:\tractodo-server && npm start"

echo.
echo ­ƒôÖ Esperando que el servidor inicie...
timeout /t 8 /nobreak > nul

echo.
echo ­ƒîÉ Creando t├║nel p├║blico...
echo ­ƒôì URL FIJA: https://tractodo-envios.loca.lt
echo ­ƒôì Health Check: https://tractodo-envios.loca.lt/api/health
echo.
echo ÔÜá´©Å  MANTENER ESTA VENTANA ABIERTA
echo    El servidor funcionar├í mientras esta ventana est├® abierta
echo.
echo ­ƒÜü Presiona Ctrl+C para detener
echo.

lt --port 3000 --subdomain tractodo-envios

# ========================================
# ­ƒÄë RESULTADO ESPERADO:
# ========================================

# your url is: https://tractodo-envios.loca.lt

# ========================================
# ­ƒôÜ ACTUALIZACIONES EN LA APP (TU PC)
# ========================================

# evidencia_service.dart:
static const String _serverUrl = 'https://tractodo-envios.loca.lt';

# evidencias_viewer_widget.dart:
static const String _serverUrl = 'https://tractodo-envios.loca.lt';
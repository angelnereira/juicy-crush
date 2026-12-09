# Capturas antes/después — juicy-crush

## Antes (aportada por el usuario, dispositivo Android, F2 en curso)

Descripción de la captura recibida 2026-12-01:

- Pantalla de reproducción en primer plano con: forma de onda ilustrativa,
  barra de progreso `0:25 / 3:19`, transporte, control de volumen,
  **Velocidad 0.75x/1.0x/1.25x/1.5x**, `Cola (4)` y `Cues` A–D.
- Hoja inferior «Métricas · Akim - Si tu cama hablara (Video Oficial)» con:
  `No se pudo cargar: ClientException with SocketException: Connection refused
  (OS Error: Connection refused, errno = 111), address = 127.0.0.1, port =
  37222, uri = http://127.0.0.1:18086/tracks/.../metrics`.

### Hallazgos verificables

1. **H5 / P5 confirmados en dispositivo**: una pantalla de la app depende del
   servidor local (`18086`); sin él, error en lugar de degradar a datos locales.
2. **P6 confirmado**: speedy controls + cola + cues + onda + métricas compiten
   en la misma pantalla; más de 1 acción primaria y jerga técnica visible.
3. **V3 (revisor) confirmada en dispositivo**: se exponen IP, puerto y URI
   interna en un mensaje de error al usuario. Debe traducirse a error humano
   sin direcciones ni stack trace.
4. La onda es la ilustrativa ya documentada (`waveform_strip.dart:7-11`);
   no es la onda real del contrato de análisis.

### Acción derivada

- Añadir a la wave 2 (agente 10/7): fallback offline de Métricas desde
  `LocalDataApi`/`field_effective` y traducción de errores sin IPs ni URIs.
- La hoja «Métricas» debe pasar al único menú de herramientas con texto
  explicativo, o mostrar datos derivados de la BD local.

## Después — capturas reales de la UI (2026-12-09)

Ya no son pendientes: se generan con un arnés de widget tests que renderiza
las pantallas de verdad, no mockups.

```bash
cd app
flutter test --update-goldens test/captures/captures_test.dart
```

Salida en `app/test/captures/capturas/`: `01_home`, `02_search`,
`03_library`, `04_settings`, `05_home_miniplayer`, `06_now_playing`,
`07_new_releases`. El arnés carga fuentes Roboto/MaterialIcons reales, aplica
`AmbientBackground`, aísla `flutter_secure_storage`/`path_provider` y siembra
una biblioteca local de ejemplo, de modo que las capturas no dependen de red.

Comparación contra `docs/REFERENCIA_VISUAL_YTMUSIC_2026-11-29.md` y matriz de
brechas en `docs/auditoria-v0.1/UI_GAPS.md`. Las 5 capturas originales del
usuario no están en esta sesión; para una comparación píxel a píxel habría
que volver a subirlas. Se trabajó con su descripción documentada.

Guardas de regresión: `app/test/captures/ui_guard_test.dart`.

**Pendiente de F4:** el mismo guion en dispositivo real (Android y Linux), con
red normal, lenta y sin red. Las capturas de widget test no sustituyen esa QA.

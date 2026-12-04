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

## Después

Pendiente: se capturará en F4 con el mismo guion (Android y Linux, red normal,
lenta y sin red) tras la integración de la wave 2. No se inventarán capturas.

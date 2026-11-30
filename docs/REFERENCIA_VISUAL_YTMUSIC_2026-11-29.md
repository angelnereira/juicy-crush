# Referencia visual aportada por el usuario — YouTube Music (2026-11-29)

Descripción de las 5 capturas compartidas. **Es material de referencia, no
instrucción automática**: se preservan patrones, no se copia marca, arte ni
contenido de terceros.

## 1. Reproductor a pantalla completa

- Arte a sangre completa con degradado oscuro derivado de la portada (rojo
  oscuro en el ejemplo «Peli De Terror»).
- Barra superior: chevron abajo, icono de auriculares, icono de *cast*, menú
  de tres puntos.
- Título grande con chevron → abre detalles; línea de artista debajo.
- Barra de progreso fina con tiempos `0:04 / 2:43`.
- Transporte: shuffle, anterior, **botón central grande de play/pause**,
  siguiente, repeat.
- Sección de cola «Peli De Terror Mix» con icono de lista.
- Chips de modo: Familiar / Discover / Popular / Deep cuts / Romance.
- Lista de pistas con mini-portada, título, artista y handle de reordenar.

## 2. Novedades («New releases»)

- Back + título grande en dos líneas.
- Tarjeta destacada «New Release Mix» con portada grande.
- Carrusel horizontal «Albums & singles» con portadas y etiqueta `E`.
- Mini-player persistente arriba de la barra de navegación.

## 3. Búsqueda

- Campo «Type to search» con micrófono y botón de filtros.
- «Recent searches»: miniaturas + historial de consultas.
-tiles de categoría: New releases / Charts / Moods & genres.
- Fila «New music videos».
- Mini-player + navegación inferior.

## 4. Reproductor alternativo con métricas

- Portada en tarjeta + banner publicitario (no replicar).
- Título/artista y chips: **like 447K**, dislike, **Lyrics**, comentarios 2.3K,
  guardar.
- Progreso `0:09 / 2:43` y transporte.
- **Aprendizaje clave:** las métricas (visualizaciones/me gusta/comentarios)
  son información de primera clase junto al reproductor.

## 5. Inicio

- Cabecera «Music», notificación con badge, avatar.
- Chips de ánimo: Podcasts / Energize / Relax / Feel good / Party.
- «Quick picks» con **conteo de reproducciones** por pista (46M, 38K, 4.8M,
  182K plays).
- Cuadrícula «Speed dial» de portadas coloridas.
- Mini-player + navegación: Home / Search / Library / Upgrade.

## Dirección de diseño Juicy Crush (a adaptar, no copiar)

- Mantener **reproductor en primer plano**, **acceso a letras**, **portadas de
  tema/álbum**, **cola**, **mini-player persistente** y **chips de métricas**.
- Sabor «juicy/frutal»: acento cálido tipo mango/coral como **token del tema**
  (nunca color literal en widgets), junto a los tokens violet/cian/ámbar ya
  existentes para cues A-D. Superficie oscura por defecto (UI_DECISION).
- Jerarquía tipo YT Music (arte dominante + tipografía grande + chips) con
  nuestra simplificación: filtros colapsados, 4 pestañas, sin configuración
  técnica en la UI principal.
- **Offline-first visible:** cada dato online debe llevar procedencia y fecha
  de corte (`source`, `fetched_at`); si no hay conexión, mostrar el valor local
  con etiqueta «sin sincronizar». Nada de «tiempo real» fingido.
- **Sin publicidad** (el banner de la captura 4 no aplica).

## Tensión con decisiones ya tomadas (requiere humano)

El usuario pide métricas (visualizaciones) actualizadas en tiempo real, pero
ya decidió **D1 = diferir API oficial** y **D2 = sin OAuth, sólo contenido
público**. Sin Data API/Analytics, las visualizaciones sólo se pueden
**refrescar bajo demanda** vía el adaptador actual (yt-dlp), con caché y TTL;
no hay push en tiempo real. Además no existe aún un backend de nube propio: la
sincronía es remoto→local desde YouTube Music, no "nube Juicy Crush".
Si se quiere tiempo real, hay que reabrir D1 (API key) y aceptar cuota/ToS.

## Dispositivo disponible para QA

`flutter devices` → **Pixel 8 Pro**, id `41191FDJG002UT`, Android 17 (API 37),
android-arm64. También Linux desktop y Chrome. Se usará para QA como usuario
normal tras estabilizar las escuadras en curso.

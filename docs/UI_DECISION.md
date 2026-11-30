# Decisión de diseño UI — juicy-crush

## Decisión

Adoptar **estilo C (app de música streaming) como base**, con **tema oscuro por defecto**
(laboratorio / cabina), más:

- de **A (banca oscura)**: densidad de filas y tarjetas, chips de métricas compactos;
- de **B (hogar inteligente)**: el dial **sólo dentro de "Editar detalles"** para BPM/key,
  switches con etiqueta clara y código de color violeta/cian/ámbar.

No se adoptan: numeración financiera, dial como eje de navegación, tema claro por defecto.

## Razón

El usuario final es un DJ/productor que **trae listas, las ordena, las enriquece y las descarga**.
Necesita reconocer el modelo musical de inmediato (C), escanear muchas pistas con datos técnicos (A)
y editar BPM/key/cues con controles grandes (B). Ninguna de las tres referencias tal cual sirve:
C es la única que hace intuitivo "importar y escuchar", pero debe ocultar su lado de consumidor
pasivo y exponer las herramientas pro en hojas, no en la fila.

## Estructura objetivo (4 pestañas)

1. **Biblioteca** — importar, playlists/mixes, archivos locales, orden y exportación.
2. **Buscar** — búsqueda única con chips de filtro (BPM, key, género, etiquetas, descargadas).
3. **Ahora suena** — reproductor, forma de onda, 4 cues, metadata editable, letra y métricas.
4. **Ajustes** — preferencias del DJ; lo técnico detrás de *Acerca de → 5 toques en versión → Diagnóstico*.

## Principios

- El DJ nunca ve tokens, IPs, puertos, endpoints ni estados de servidor en la UI principal.
- Onboarding de 3 pasos: traer listas → elegir calidad → listo para pinchar.
- Autoguardado de orden; "Restaurar orden original" con un toque.
- Chips de BPM/key/energía/métricas son contexto; los campos pro van en hojas modales.
- Cues A/B/C/D con letra + forma + color; área táctil ≥44 dp.
- Todo objetivo táctil ≥48 dp, contraste AA, estados vacíos con un solo CTA.
- Errores en lenguaje humano: problema + acción, sin códigos.
- Progreso determinado ("12 de 24") y cancelable para tareas >500 ms.

## Criterio de aceptación

Un DJ nuevo, sin leer nada, debe poder pegar un enlace, ver sus canciones en orden,
fijar 4 cues, cambiar BPM/key y descargar en menos de 2 minutos sin ver configuración técnica.

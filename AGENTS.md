# AGENTS.md — Juicy Crush

Gobernanza persistente para agentes que trabajen en este repositorio.

**Fuentes de verdad:** `docs/auditoria-v0.1/BASELINE_V0.1_TEXT.md` (texto derivado de la
línea base v0.1; fuente canónica: el DOCX `Juicy Crush — Requerimientos y dirección de
producto v0.1`, SHA-256 `7a32311b6a4f4c8f1349ef7c7e1bcd85f0eea9fa950e830be401d750856971f1`),
`docs/auditoria-v0.1/CONSOLIDACION.md` (auditoría cerrada) y `DECISIONS.md`.
Este archivo **no introduce objetivos nuevos**, no contradice la línea base y no aprueba
nada en nombre del humano. Ante un conflicto entre código actual, documentación y línea
base: registrar la ambigüedad como pregunta/ADR y esperar decisión humana; nunca
reinterpretar la misión por cuenta propia.

## Misión y reglas permanentes (baseline §14.1)

- **Misión única:** mantener una biblioteca musical local, persistente, portable y
  offline-first, con preparación DJ y Mixxx como primera integración. El activo central
  es la biblioteca de archivos que el usuario puede usar legítimamente, no un
  descargador ni un clon de streaming.
- **Biblioteca = núcleo.** YouTube, Mixxx e IA son integraciones desacopladas; la
  biblioteca funciona sin YouTube y YouTube no es dependencia para reproducir.
- **Servicio de adquisición independiente** (Rust preferente), con adaptadores de
  fuentes, cola, reanudación, integridad y validación de autorización. Primer adaptador:
  archivos del usuario, reutilizando los grants existentes; sin credenciales de YouTube
  para importar archivos locales. No evadir DRM, autenticación, controles técnicos ni
  endpoints no documentados.
- **YouTube es sólo descubrimiento/metadatos/tendencias.** Puede enlazar y mostrar
  información con fecha de consulta; un adaptador de YouTube **no habilita por sí mismo**
  la descarga ni la reproducción offline: se requiere autorización escrita aplicable.
- **Playlists = referencias ordenadas**, no copias de audio. El hash del contenido
  identifica la copia canónica; se conservan el nombre y los tags originales.
- **Offline-first:** buscar, reproducir, editar y preparar música local no depende de
  backend remoto, YouTube ni IA; las funciones remotas fallan de forma aislada y
  recuperable.
- **Mixxx primero**, por carpeta vigilada y playlists portables. No modificar directamente
  su base SQLite sin ADR, tests y estrategia de rollback.
- **IA sugiere:** no publica, elimina, sobrescribe ni distribuye audio sin permiso del
  usuario; las acciones destructivas/sociales requieren confirmación reforzada.
- **Flutter es la UI; Rust es el core preferente.** Go se añade sólo cuando exista una
  responsabilidad separada y una ventaja demostrable; no dos servicios que hagan lo mismo.
- Preservar archivos originales y metadata embebida; toda escritura destructiva exige
  intención explícita, verificación y reversibilidad cuando sea posible.
- No eliminar ni reescribir módulos existentes sin inventario, tests y evidencia de que no
  sirven al objetivo. Reutilizar primero lo que funciona; cambios graduales.
- Toda tarea incluye tests, migraciones cuando corresponda, documentación y validación
  visual en UI si cambia la interfaz. Los conectores no escriben directamente en el
  catálogo central: envían eventos/comandos validados.
- Toda ambigüedad se registra como pregunta/ADR; el agente no inventa alcance ni cambia
  la misión. Las puertas humanas (H-1…H-7, `CONSOLIDACION.md` §7) sólo las cierra el
  humano; su estado se reporta como `BLOQUEADO_HUMANO`.

## Procedimiento obligatorio antes de modificar el repositorio (baseline §14.2)

1. Inspeccionar el árbol del repositorio, README, AGENTS.md, dependencias, CI, módulos
   y tests.
2. Construir un mapa «existente / funciona / incompleto / obsoleto / desconocido». No
   asumir que algo está roto por una UI deficiente.
3. Identificar los componentes sólidos que deben preservarse y sus contratos públicos.
4. Comparar el estado actual con los FR/NFR de `docs/product/JUICY_CRUSH_REQUIREMENTS.md`
   y elaborar una matriz de brechas con evidencia `ruta:línea` leída hoy.
5. Proponer cambios por lotes pequeños: alcance, archivos afectados, riesgos, plan de
   prueba y rollback (véase `docs/product/ROADMAP.md`).
6. Actualizar la documentación de arquitectura/ADRs antes o junto con cambios que
   alteren contratos.
7. No realizar refactor masivo, cambio de stack ni sustitución de librerías sin
   justificación y aprobación.

## Definition of Done por cambio (baseline §15.1)

- ID de requisito/FR/NFR relacionado en el commit o PR.
- Pruebas automatizadas correspondientes: unitarias, integración y regresión.
- Migraciones versionadas cuando cambie el catálogo o los manifiestos.
- Prueba offline cuando afecte a funciones del núcleo.
- Prueba de transferencia/integridad cuando afecte a audio o sincronización.
- Capturas o revisión visual cuando se cambie la UI.
- Documentación y ADR actualizados cuando cambie una decisión técnica o un contrato.
- Sin aprobaciones emitidas por agentes: lo que requiere humano queda registrado como
  `BLOQUEADO_HUMANO` en `DECISIONS.md`.

## Referencias

- Línea base canónica derivada y DOCX fuente: `docs/auditoria-v0.1/BASELINE_V0.1_TEXT.md`.
- Auditoría cerrada, veredicto y puertas: `docs/auditoria-v0.1/CONSOLIDACION.md`.
- Requisitos: `docs/product/JUICY_CRUSH_REQUIREMENTS.md` · UX: `docs/product/UX_GUIDELINES.md`.
- Hoja de ruta: `docs/product/ROADMAP.md` · Decisiones: `DECISIONS.md` (no modificar).

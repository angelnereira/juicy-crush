# Equipo Kaizen — juicy-crush

Coordinador: `kaizen-equipo`. No se lanza a sí mismo ni a `kaizen-installer`.

| # | Rol | Subagente | F0 |
|---|-----|-----------|----|
| 1 | Arquitecto líder / arbitraje | `architect` | `docs/f0/01-arquitecto.md` |
| 2 | Investigador UX / flujos DJ | `analista-negocios` | `docs/f0/02-flujos-dj.md` |
| 3 | Diseño UI / interacción | `flutter-m3-design-specialist` | `docs/f0/03-ui-diseno.md` |
| 4 | Datos local-first | `data-expert` | `docs/f0/04-datos.md` |
| 5 | Análisis de audio (Rust) | `researcher` | `docs/f0/05-analisis-audio.md` |
| 6 | Importación / jobs | `dev2-api` | `docs/f0/06-import-jobs.md` |
| 7 | Búsqueda / organización | `dev4-data` | `docs/f0/07-busqueda-organizacion.md` |
| 8 | Sets / compatibilidad | `dev1-core` | `docs/f0/08-sets-compat.md` |
| 9 | Reproducción / preescucha | `dev3-ui` | `docs/f0/09-reproduccion.md` |
| 10 | Estado / errores / nav | `dev5-glue` | `docs/f0/10-estado-errores-nav.md` |
| 11 | QA | `qa` | `docs/f0/11-qa.md` |
| 12 | Revisor (veto técnico) | `security` | `docs/f0/12-revisor.md` |

## Reglas de recursión

- Cada especialista puede delegar en **un** subagente; se incrementa
  `KAZEN_AGENT_DEPTH`. Al llegar a `KR_MAX_DEPTH` consolida y reporta.
- Archivos disjuntos por escuadra para evitar colisiones. Un único integrador
  (`kaizen-equipo`) consolida.
- Sin gasto, pagos, seguridad ofensiva ni cambios regulatorios sin humano.

---
name: feature-en-herdr
description: Usar cuando el usuario pide implementar un feature en cualquier repositorio. Abre un worktree en Herdr, delega implementación y PR, pide una revisión independiente y limpia los recursos locales después del merge si es seguro. No usar para consultas, planificación sola ni encargos ya delegados por otro agente.
---

# Feature en Herdr

## Preparar y delegar

1. Leé el skill `../herdr/SKILL.md`. Verificá `HERDR_ENV=1` antes de usar Herdr; si no estás adentro, avisá y frená. No uses `--trust-repository` para saltear una verificación. Respetá las instrucciones y el proceso de PR del repo.
2. Definí alcance, qué queda afuera, criterios de aceptación y pruebas. Si falta una decisión relevante que no podés resolver con el contexto, preguntale al usuario. Identificá el repo, remoto y branch base correctos; no asumas `main` si el proyecto usa otro. Creá un branch nuevo y un worktree con `herdr worktree create` y `--no-focus`, desde la base acordada y sin tocar el checkout del usuario. Guardá branch, ruta e ID devueltos; verificá que el pane del implementador esté en ese worktree.
3. Usá Sonnet 4.6 para implementar (`claude-code/claude-sonnet-4-6` en Pi), salvo que el usuario pida ChatGPT Sol 6.2 (`openai/gpt-6.2-sol`). Para iniciar en Herdr, elegí `--kind pi` y pasá `-- --model <proveedor/modelo>`. Verificá la disponibilidad del modelo exacto; si no se puede usar, avisá, sin sustituirlo por tu cuenta.
4. Mandale la especificación y pedile implementar, probar, subir su branch y abrir el PR hacia la base acordada. No debe mergear ni limpiar el worktree. Pedile que consulte antes de tomar decisiones fuera de alcance y que en cada entrega devuelva un estado explícito: `PR listo`, `bloqueado` o `no se pudo completar` (o `corrección lista` en una iteración). Que incluya enlace al PR, SHA del head, pruebas (incluidas las no corridas y por qué) y pendientes; si está bloqueado, que diga qué necesita. Respondé dudas que puedas resolver dentro del alcance; elevá al usuario las decisiones de producto, cambios de alcance y riesgos importantes.
5. Esperá y leé el informe siguiendo el skill de Herdr. `done` o `idle` no es evidencia de que se completó el encargo. Si hay timeout o bloqueo, inspeccioná el pane antes de reenviar o decidir. Si la sesión se interrumpe, retomá desde el estado real de Herdr y del PR; no crees otro branch o PR por reflejo.

## Revisar el PR

- Con PR abierto, pedí revisión a un agente distinto: ChatGPT Sol 6.2 (`openai/gpt-6.2-sol`) si implementó Sonnet, u Opus 5.5 (`claude-code/claude-opus-5-5`) si implementó ChatGPT. Pasale el PR, alcance, base y SHA exacto a revisar. Pedile revisar sin editar, publicar, mergear ni cambiar el checkout del implementador; si necesita archivos, que lea el diff o use un checkout aislado. Que devuelva el SHA revisado y un veredicto explícito, con hallazgos accionables por severidad y archivo/línea, o diga que no encontró ninguno.
- Revisá los hallazgos, enviá los válidos al implementador y pedile que actualice el mismo PR y vuelva a reportar. Volvé a pedir revisión en el nuevo SHA. Si queda un desacuerdo importante, traéselo al usuario.
- Si el reviewer no tiene créditos, no está disponible o no entrega un veredicto verificable, informá que el PR sigue **sin revisión** en ese SHA y explicá el motivo. El usuario decide si esperar, autorizar otro reviewer o autorizar merge sin esa revisión. No cambies de modelo ni des por aprobada una revisión incompleta.
- Un PR está listo para merge cuando el último SHA tiene revisión satisfactoria y los checks requeridos pasan. Informá enlace, pruebas, revisión y pendientes. No hagas merge sin autorización explícita, incluso estando listo. No des por hecho que podrás detectar un merge externo con la sesión inactiva: verificá al retomar o cuando el usuario avise.

## Limpiar después del merge

Una vez confirmado en el servidor que **ese PR** fue mergeado, limpiá automáticamente solo los recursos locales que creó este flujo para ese feature:

1. Verificá que ruta, workspace y branch sigan siendo los registrados, que el worktree esté limpio (incluidos archivos no trackeados) y que no haya agentes o tareas trabajando ahí. Confirmá que la punta local corresponde al head del PR al momento del merge o es ancestro de ese head, y que no hay commits locales que hayan quedado afuera. Si falta evidencia, frená y preguntá.
2. Quitá primero el worktree a través de Herdr, sin `--force` y sin cerrar recursos ajenos. Verificá qué quedó; si el branch local sigue existiendo, borralo con `git branch -d` desde otro checkout. Si Git rechaza el borrado (por ejemplo después de squash/rebase), no uses `-D` ni cambies el upstream para sortear el rechazo: preguntale al usuario. No borres el branch remoto.
3. Avisá qué se limpió o qué quedó pendiente. Un cierre sin merge, cambios locales, commits que no entraron al PR o cualquier necesidad de forzar el borrado requieren consultar antes.

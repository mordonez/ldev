# Glosario de ldev

Términos del dominio, uno por entrada. Los agentes los usan tal cual (skill `domain-modeling`). Los términos de Liferay
se dejan en inglés, como los nombra el producto.

## Términos de Liferay

**Portal**:
Una instancia de Liferay en marcha, accesible por HTTP.

**Site**:
Un sitio (grupo) de Liferay, que se nombra por su URL amigable (`/global`) o por su id numérico.
_Evitar_: grupo, sitio web

**Page**:
Una página de un Site, que se nombra por la ruta de su URL.
_Evitar_: layout

**Structure**:
La definición de datos de un contenido web. En los nombres antiguos de Liferay es una estructura DDM.

**Template**:
La plantilla de un contenido web, normalmente en FreeMarker y asociada a una Structure.

**ADT**:
Application Display Template: la lógica de presentación de un widget. No es una Template de contenido web.

**Fragment**:
Un fragmento de página, el artefacto que usa el editor de páginas.

**OSGi bundle**:
Una unidad de ejecución desplegada en el Portal, que se inspecciona con la consola Gogo y los diagnósticos del Portal.

**Headless API**:
La API REST de Liferay. Se prefiere cuando ofrece la operación que hace falta.

**JSONWS**:
Los servicios web JSON antiguos de Liferay. Sirven de recurso cuando la Headless API no cubre la operación.

**Document Library**:
Los ficheros y contenidos binarios de Liferay, que se tratan con los flujos de base de datos y de ficheros.

## Términos de ldev

**Project type**:
El modelo de entorno local que detecta `ldev`: `ldev-native`, `blade-workspace` o `unknown`.

**ldev-native**:
Un proyecto cuyo entorno local en Docker gestiona `ldev`, detectado por la estructura de `docker/` y `liferay/`.

**blade-workspace**:
Un Liferay Workspace estándar. `ldev` trabaja sobre él y no sustituye sus convenciones.

**Runtime adapter**:
El módulo que ejecuta las acciones del ciclo de vida del entorno (preparar, arrancar, parar, estado, registros).

**Worktree**:
Una copia de trabajo aislada de una rama, normalmente en `.worktrees/<nombre>`, con su propio estado de entorno local si
hace falta.

**Preflight**:
La comprobación en caché de que las API y las credenciales necesarias están disponibles antes de un flujo largo sobre el
Portal.

**Inventory**:
El descubrimiento estructurado del estado del Portal: Sites, Pages, Structures y Templates.

**Page evidence**:
Las referencias normalizadas y buscables que aparecen al inspeccionar una Page (Fragment, widget, Structure, Template o
artículo).

**Portal resource**:
Un contenido de Liferay que `ldev` gestiona con un flujo estable: Structures, Templates, ADTs y Fragments.

**Resource workflow**:
Una operación de `ldev resource` basada en ficheros para leer, exportar, importar o sincronizar Portal resources.

**Resource migration**:
El flujo estructurado que cambia las Structures conservando o limpiando el contenido existente.

**Migration pipeline**:
El flujo completo de una Resource migration, dirigido por un fichero descriptor.

**Bootstrap**:
El contexto del proyecto y de su estado, pensado para agentes, que genera `ldev ai bootstrap`.

**Skill**:
Una skill de agente que enseña el flujo correcto para una tarea de Liferay (desplegar, diagnosticar, trabajar con
recursos). Es la vía principal de integración con agentes.

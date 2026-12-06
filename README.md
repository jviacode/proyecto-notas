# API de notas

Aplicación de ejemplo para el trabajo de CESA7000. Es un pequeño servidor HTTP en Node.js, sin dependencias, que hace cálculos sobre notas de 0 a 10.

## Requisitos

Node.js 24.

## Cómo arrancarla

```
npm start
```

El servidor escucha en http://localhost:3000. El puerto se puede cambiar con la variable de entorno `PORT`.

## Docker

Construye la imagen local y ejecuta el contenedor:

```bash
docker build -t api-notas:local .
docker run --rm --name api-notas -p 3000:3000 api-notas:local
```

Comprueba las rutas desde otra terminal:

```bash
curl http://localhost:3000/
curl "http://localhost:3000/media?notas=5,7,9"
```

Para usar otro puerto, configura `PORT` dentro del contenedor y mapea el mismo
puerto, por ejemplo: `docker run --rm -p 8080:8080 -e PORT=8080
api-notas:local`. La imagen usa Node.js 24, instala solo dependencias de
producción y ejecuta como usuario no root; las pruebas y reportes no se copian.

## Rutas

| Ruta | Ejemplo | Respuesta |
| --- | --- | --- |
| `/` | `/` | `{"mensaje":"API de notas CESA7000"}` |
| `/media` | `/media?notas=5,7,9` | `{"media":7,"aprobado":true}` |
| `/calificacion` | `/calificacion?nota=7.5` | `{"nota":7.5,"calificacion":"Notable"}` |

Las notas se escriben con punto para los decimales (6.5) y, en `/media`, separadas por comas.

Si los datos no son válidos (falta la nota, lista vacía, una nota fuera de 0 a 10, texto en lugar de números), responde con el código 400 y un mensaje de error. Una ruta que no existe devuelve 404, y cualquier método que no sea GET, 405.

## Estructura

```
src/notas.js      funciones de cálculo: media, aprobado y calificación
src/server.js     servidor HTTP que publica las funciones
tests/            algunos tests de ejemplo
```

La escala de calificaciones es la habitual: Suspenso (menos de 5), Aprobado (de 5 a menos de 6), Bien (de 6 a menos de 7), Notable (de 7 a menos de 9) y Sobresaliente (9 o más).

## Tests

Se requiere Node.js 24. Instala las dependencias de forma reproducible y
ejecuta las pruebas con:

```bash
npm ci
npm test
npm run test:coverage
```

Jest y `jest-junit` se declaran como dependencias de desarrollo. La cobertura
se genera en `coverage/` (LCOV y HTML) y debe alcanzar al menos el 80 % en
líneas, funciones, ramas y sentencias. El reporte JUnit se guarda en
`reports/junit.xml`. Las pruebas HTTP utilizan un puerto efímero. `node_modules/`,
`coverage/`, `reports/` y los artefactos Sonar se excluyen de Git.

## Pipelines CI

GitHub Actions presenta tres jobs secuenciales —pruebas, SonarCloud y Docker—
cada uno en un runner independiente. El reporte de cobertura se transfiere
como artefacto al job de SonarCloud. Jenkins ejecuta las mismas etapas en su
pipeline. Ambos se activan en pull requests a `main` y en cambios a `main`.
Antes de publicar, ambos escanean la imagen con Trivy 0.77.0 (vulnerabilidades
de sistema operativo y librerías); hallazgos HIGH o CRITICAL bloquean la
publicación, incluidos los que todavía no tienen fix. GitHub usa
`aquasecurity/trivy-action`; Jenkins ejecuta `aquasec/trivy:0.77.0` mediante
Docker.
Solo un cambio validado en `main` publica `DOCKERHUB_NAMESPACE/api-notas` con
etiquetas de commit y `latest`; estos pipelines no despliegan la aplicación.

Antes de ejecutar GitHub Actions, configura en **Settings > Secrets and
variables > Actions** los secretos `SONAR_TOKEN`, `DOCKERHUB_USERNAME` y
`DOCKERHUB_TOKEN`, y la variable `DOCKERHUB_NAMESPACE`.

Configura Jenkins como un Multibranch Pipeline con el `Jenkinsfile` del
repositorio y un agente Linux con Docker, `curl` y acceso a Node.js 24.
Si Jenkins se ejecuta en Docker con `container_name: jenkins` y el socket
Docker montado, el smoke test comparte temporalmente su espacio de red con el
contenedor de la API; así puede probar `127.0.0.1:3000` aunque el puerto
publicado en el host no sea accesible desde Jenkins.
Configura la herramienta NodeJS como `NodeJS-24`, el scanner como
`SonarQubeScanner` y el servidor SonarQube como `SonarQube`. Añade la
credencial Docker Hub de tipo username/password con ID
`dockerhub-credentials` y define `DOCKERHUB_NAMESPACE` en Jenkins. El agente
debe poder acceder al servidor SonarQube; configura también su webhook a
`https://<JENKINS_URL>/sonarqube-webhook/` para recibir el resultado del
quality gate.
Configura el webhook de GitHub/Branch Source para descubrir pull requests y
cambios en `main`.

Protege `main` requiriendo los checks de GitHub Actions `CI / Test / coverage`,
`CI / SonarCloud` y `CI / Docker / smoke, Trivy and publish`, además del
estado de Jenkins que publique la integración configurada. Las credenciales y
tokens no deben añadirse al repositorio.

## Especificación guiada por diseño (SDD)

La especificación y el plan de trabajo para el repositorio GitHub, las
dependencias, Jest/JUnit, cobertura, Sonar y Docker se encuentran en
[`docs/sdd/`](docs/sdd/):

- Repositorio remoto: [jviacode/proyecto-notas](https://github.com/jviacode/proyecto-notas)
- [Especificación SDD de la API](docs/sdd/01-especificacion-sdd-api-notas.md)
- [Plan de implementación](docs/sdd/02-plan-implementacion.md)
- [Tareas técnicas y ramas](docs/sdd/03-tareas-tecnicas.md)

Cada tarea debe desarrollarse en su propia rama y llegar a `main` mediante un
pull request. El alcance ahora incluye pipelines equivalentes de Jenkins y
GitHub Actions para automatizar pruebas/reportes, SonarCloud (GitHub Actions),
SonarQube (Jenkins), build y smoke test de Docker. Tras una ejecución exitosa
en `main`, ambos publicarán la imagen en Docker Hub con etiquetas de commit y
`latest`; los pull requests no publican.
El despliegue está fuera de alcance y el uso de IaC sigue pendiente de
decisión. Los pipelines están definidos; su validación integral y publicación
requieren configurar primero las credenciales, herramientas y webhooks
descritos arriba.
Test de namespace configurado en variables. 

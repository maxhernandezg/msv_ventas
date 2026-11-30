# Microservicio Venta — Springboot API REST

Microservicio **venta** (Spring Boot 3 / Java 17) del sistema de gestion de
Innovatech. Expone una API REST para registrar y consultar las compras que
luego originan un despacho, y se despliega en un cluster **Kubernetes (AWS EKS)**
mediante un pipeline **CI/CD** en GitHub Actions. El servicio esta instrumentado
con Micrometer y se monitorea con Prometheus, Grafana y cAdvisor en local y con
CloudWatch en el cluster, con las limitaciones del laboratorio AWS Academy que
se detallan en [Observabilidad](#observabilidad).

---

## Equipo

| Integrante | Usuario de GitHub | Rol en el encargo |
|------------|-------------------|-------------------|
| Maximiliano Hernandez Gallardo | [@maxhernandezg](https://github.com/maxhernandezg) | Configuracion del repositorio, pipeline de CI/CD y revision de PRs |
| Marcos del Canto Vargas | [@MarcosdelCanto](https://github.com/MarcosdelCanto) | Documentacion de convenciones, pruebas y revision de PRs |

Ambos integrantes figuran como *code owners* del repositorio
(`.github/CODEOWNERS`), por lo que GitHub solicita automaticamente su
revision en cada Pull Request.

Asignatura **DOY0101 — Ingenieria DevOps** · Evaluaciones Parciales N°2 y N°3 ·
Repositorio: `maxhernandezg/msv_ventas`

La Evaluacion Parcial N°2 cubre la estrategia de ramificacion y el pipeline
CI/CD. La Evaluacion Parcial N°3 agrega la observabilidad del sistema
(instrumentacion, metricas y tableros) y los controles de cumplimiento del
pipeline, documentados en [Observabilidad](#observabilidad) y
[Cumplimiento y calidad](#cumplimiento-y-calidad). El despliegue real en el
cluster, las limitaciones del laboratorio AWS Academy y las decisiones tecnicas
que se tomaron a partir de lo que mostro la observabilidad estan en esas mismas
secciones y en [Despliegue en el cluster EKS](#despliegue-en-el-cluster-eks).

---

## Estrategia de ramificacion

### Modelos evaluados

| Modelo | Como funciona | Donde rinde mejor | Limitaciones |
|--------|---------------|-------------------|--------------|
| **Git Flow** | Dos ramas permanentes (`main` y `develop`) y ramas temporales `feature/`, `release/` y `hotfix/`. | Equipos con versiones identificables y despliegues planificados; separa con claridad lo que esta en produccion de lo que esta en desarrollo. Permite corregir produccion (`hotfix/`) sin arrastrar trabajo a medio terminar. | Mas ramas que administrar; si las `feature/` viven mucho tiempo aparecen conflictos grandes al integrar. |
| **GitHub Flow** | Una sola rama permanente (`main`) y ramas cortas por cambio, integradas por Pull Request y desplegadas de inmediato. | Aplicaciones web y servicios en la nube con despliegue continuo varias veces al dia. | No distingue "listo para probar" de "listo para produccion": todo lo integrado esta publicado. Exige alta cobertura de pruebas automatizadas. |
| **Trunk-Based Development** | Todo el equipo integra al tronco (`main`) al menos una vez al dia, con ramas de muy corta vida y *feature flags* para lo inconcluso. | Equipos maduros con integracion continua estricta, despliegues automatizados y pruebas confiables. Minimiza el costo de integracion. | Requiere disciplina y automatizacion alta; sin ellas se rompe la rama principal con facilidad. |

### Modelo adoptado: Git Flow

Este repositorio implementa **Git Flow** con las ramas `main`, `develop`,
`feature/*` y `hotfix/*`. Los criterios de la decision fueron:

1. **Separacion entre produccion y desarrollo.** `main` refleja lo que esta
   corriendo en el cluster EKS: cada push a esa rama dispara el despliegue real
   (`deploy-eks.yml`). Contar con `develop` permite integrar y probar trabajo
   del equipo sin tocar el ambiente desplegado.
2. **Trabajo en paralelo de dos personas.** Cada integrante desarrolla en su
   propia rama `feature/` y la integracion ocurre en un punto unico y revisado
   (el Pull Request hacia `develop`), lo que evita pisar el trabajo del otro.
3. **Correcciones urgentes sin arrastrar cambios.** Una rama `hotfix/` nace de
   `main`, se corrige el defecto y vuelve a `main` y a `develop`, sin publicar
   funcionalidades a medio terminar que esten en `develop`.
4. **Trazabilidad exigida por el encargo.** Los merge commit (`--no-ff`) dejan
   en el historial el punto exacto de integracion de cada Pull Request, con su
   revision y el resultado del pipeline asociado.

Se descarto **trunk-based development** porque el equipo despliega sobre un
laboratorio AWS Academy cuyas credenciales son temporales y la cadencia de
integracion no es diaria; y **GitHub Flow** porque no ofrece una rama de
integracion previa a produccion, que es justamente la que permite acumular y
validar varios cambios antes de desplegar.

### Ramas del repositorio

| Rama | Proposito | Nace de | Se integra a | Automatizacion asociada |
|------|-----------|---------|--------------|-------------------------|
| `main` | Codigo en produccion (desplegado en EKS) | — | — | `CD` (build, push a ECR, deploy a EKS) |
| `develop` | Integracion del trabajo del equipo | `main` | `main` | `CI` en cada push |
| `feature/pipeline-ci` | Pipeline de integracion continua | `develop` | `develop` | `CI` en el Pull Request |
| `feature/documentacion-git` | Convenciones y guia de buenas practicas | `develop` | `develop` | `CI` en el Pull Request |
| `hotfix/location-header-post` | Correccion urgente del encabezado `Location` | `main` | `main` y `develop` | `CI` en el PR + `CD` al integrar |

```
main       ──●──────────────────────────────●───────────────●──────► (produccion / EKS)
              \                            /↑              /↑
               \                          /  \            /  \
develop     ────●────●────●──────────────●─────\──────────●    \    (integracion)
                 ↑    ↑                          \             \
      feature/pipeline-ci  feature/documentacion-git    hotfix/location-header-post
```

### Convenciones de trabajo

El detalle completo (naming de ramas, mensajes de commit, estructura de
carpetas, control de versiones, flujo de merge y estrategia de revision) esta
en **[CONTRIBUTING.md](CONTRIBUTING.md)**. En resumen:

- **Ramas:** `feature/<nombre-corto>` y `hotfix/<nombre-corto>`, en minusculas
  y separadas por guion medio.
- **Commits:** Conventional Commits — `feat`, `fix`, `docs`, `test`, `ci`,
  `build`, `refactor`, `chore` — en imperativo y con un cambio logico por commit.
- **Merge:** solo por Pull Request, con merge commit (`--no-ff`), CI en verde y
  revision cruzada del otro integrante. Sin `push` directo a `main` ni `develop`.
- **Revision:** se verifica que el CI pase, que el cambio corresponda al titulo
  del PR, que se respeten las convenciones y que no se filtren credenciales ni
  artefactos generados.

La trazabilidad del flujo colaborativo (comandos ejecutados y Pull Requests
integrados) esta documentada en **[docs/bitacora-git.md](docs/bitacora-git.md)**.

---

## Automatizacion: rol de GitHub Actions en el CI/CD

El repositorio tiene dos workflows con responsabilidades separadas:

| Workflow | Archivo | Se dispara con | Que hace | Etapa |
|----------|---------|----------------|----------|-------|
| **CI - venta** | `.github/workflows/ci.yml` | push a `main` y a `develop`, pull request a `main` y a `develop` | Compila con JDK 17, ejecuta las pruebas, corre la auditoria de cumplimiento (`scripts/auditoria.sh`), escanea dependencias con Snyk, analiza el codigo en SonarCloud con quality gate bloqueante, construye la imagen Docker y levanta el stack completo en un entorno simulado | Integracion continua |
| **CD - venta** | `.github/workflows/deploy-eks.yml` | push a `main` (merge de un PR) | Construye la imagen, la publica en Amazon ECR etiquetada con el SHA del commit y actualiza el Deployment en el cluster EKS | Entrega continua |

### Etapas del pipeline de integracion continua

`ci.yml` esta dividido en cuatro jobs encadenados con `needs`, de manera que
cada etapa solo arranca si la anterior termino en verde:

| Job | Que ejecuta | Depende de |
|-----|-------------|------------|
| `build-test` | Compila con JDK 17 y corre las pruebas automatizadas (JUnit 5 + Mockito) con `./mvnw -B verify`. JaCoCo instrumenta la ejecucion y genera el reporte de cobertura, y el detalle de Surefire se publica como artefacto del workflow | — |
| `analisis-seguridad` | Tres controles en cadena dentro del mismo job: la auditoria de cumplimiento (`scripts/auditoria.sh`), el escaneo de dependencias con Snyk (`--severity-threshold=high`) y el analisis estatico en SonarCloud (`sonar:sonar` con `-Dsonar.qualitygate.wait=true`). El job espera el veredicto del quality gate y falla el pipeline si no se cumple: bugs, vulnerabilidades, code smells o cobertura bajo el umbral | `build-test` |
| `docker-build` | Construye la imagen con el `Dockerfile` multi-stage y la etiqueta con el SHA del commit. Solo valida que la imagen se arme; la publicacion ocurre en el CD | `build-test`, `analisis-seguridad` |
| `despliegue-simulado` | Clona el repositorio hermano `msv-despacho`, levanta el stack completo con `docker compose up -d --build` (PostgreSQL, venta, despacho, Prometheus, Grafana y cAdvisor) y comprueba con `curl` que los dos endpoints respondan. Publica el tiempo de despliegue en el resumen del job y al terminar baja el stack con `docker compose down -v` | `docker-build` |

El escaneo de dependencias lo cubren Snyk dentro del pipeline y Dependabot
(`.github/dependabot.yml`), que
revisa semanalmente las dependencias Maven y las acciones de GitHub Actions y
abre un Pull Request por cada actualizacion disponible. Cada uno de esos PR pasa
por el mismo pipeline antes de poder integrarse. Las actualizaciones de version
mayor estan excluidas (`ignore` con `version-update:semver-major`) porque
implican migraciones que rompen la compilacion y se evaluan por separado.

**La cadena de dependencias es la barrera.** Como `docker-build` declara
`needs: [build-test, analisis-seguridad]`, si una prueba falla, si la auditoria
detecta un incumplimiento, si Snyk encuentra una vulnerabilidad alta o critica o
si SonarCloud no supera el quality gate, el job que construye la imagen no se
ejecuta, y el de despliegue simulado tampoco porque depende de el. Y como el CD solo se dispara
con un push a `main`, al que unicamente se llega por Pull Request con el CI en
verde, un cambio que no pase el analisis de codigo y seguridad nunca llega a
producir una imagen publicable ni a tocar el cluster.

### Entrega continua

`deploy-eks.yml` se ejecuta al integrar en `main` y tiene un unico job,
`build-push-deploy`: valida que el secreto `DB_PASSWORD` no venga vacio,
configura las credenciales de AWS, hace login en Amazon ECR, construye y publica
la imagen con dos etiquetas (el SHA del commit y `latest`), conecta `kubectl` al
cluster EKS, aplica `k8s/postgres.yaml` (namespace y base de datos), sincroniza
el Secret `db-credentials`, aplica `k8s/venta.yaml`, fija en el Deployment la
imagen exacta de ese commit y espera el resultado del rolling update con
`kubectl rollout status`. Si el despliegue no converge en 600 segundos el job
falla, de modo que un rollout roto queda visible en el pipeline. Tanto ese
margen como la validacion del secreto responden a fallas concretas del
despliegue, descritas en
[Decisiones tecnicas del despliegue en EKS](#decisiones-tecnicas-del-despliegue-en-eks).

**Rol en el proceso CI/CD.** El workflow de CI es la barrera de calidad: se
ejecuta en un runner efimero de GitHub (entorno limpio en la nube), por lo que
detecta errores que en la maquina de un integrante pasarian inadvertidos —
dependencias faltantes, configuracion que solo existe en local o pruebas que
dependen de una base de datos real. Al estar asociado al Pull Request, el
resultado del pipeline es parte de la revision: si el check esta rojo, el
cambio no se integra. El workflow de CD toma el codigo ya revisado e integrado
en `main` y lo lleva al cluster, cerrando el ciclo desde el commit hasta el
ambiente desplegado sin intervencion manual.

> El job de despliegue esta condicionado a la variable de repositorio
> `DEPLOY_EKS` (*Settings → Secrets and variables → Actions → Variables*).
> Con `DEPLOY_EKS=true` y las credenciales del Learner Lab vigentes
> (`AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_SESSION_TOKEN`) el
> despliegue se ejecuta; en caso contrario se omite y el pipeline no falla.

---

## Trazabilidad y aseguramiento de la calidad

| Mecanismo | Como se aplica |
|-----------|----------------|
| Imagen etiquetada con el SHA del commit | El CD publica en ECR `venta:<github.sha>` y el `kubectl set image` fija esa etiqueta exacta en el Deployment. Para cualquier pod en ejecucion se puede recuperar el commit que lo origino, y volver atras es apuntar al SHA anterior |
| Rollout controlado | El Deployment usa `RollingUpdate` con `maxSurge: 0` y `maxUnavailable: 1`, y el pipeline espera el resultado con `kubectl rollout status --timeout=600s`. Si los pods nuevos no quedan listos, el job falla y el intento queda registrado |
| Reporte de pruebas publicado | `build-test` sube `target/surefire-reports/` con `actions/upload-artifact` y la condicion `if: always()`, por lo que el detalle de las pruebas queda descargable desde la ejecucion incluso cuando el job falla |
| Quality gate bloqueante | SonarCloud evalua cada ejecucion con `-Dsonar.qualitygate.wait=true`: el pipeline se detiene si el proyecto no cumple las condiciones del gate, y el historico de cada analisis queda en SonarCloud |
| Cobertura medida | JaCoCo genera el reporte en la fase `verify` y SonarCloud lo consume, por lo que la cobertura es una de las condiciones evaluadas y no un dato aparte |
| Revision por Pull Request | Ningun cambio entra a `develop` ni a `main` sin PR. `.github/CODEOWNERS` pide automaticamente la revision del otro integrante, el check del CI es parte del veredicto y los merge commit (`--no-ff`) dejan en el historial el punto exacto de integracion |
| Dependencias trazadas | Cada actualizacion llega como un PR de Dependabot, con su changelog y el resultado del pipeline, en lugar de un cambio de version suelto en el `pom.xml` |

---

## Observabilidad

El microservicio esta instrumentado con **Micrometer** sobre **Spring Boot
Actuator**: `spring-boot-starter-actuator` publica los endpoints de gestion y
`micrometer-registry-prometheus` expone el registro de metricas en el formato de
texto que Prometheus consume. La configuracion esta en
`src/main/resources/application.properties`:

| Propiedad | Efecto |
|-----------|--------|
| `management.endpoints.web.exposure.include=health,info,prometheus,metrics` | Expone solo esos cuatro endpoints bajo `/actuator`; el resto queda cerrado |
| `management.endpoint.health.probes.enabled=true` | Habilita los grupos `liveness` y `readiness`, que son las rutas que consultan las sondas del Deployment |
| `management.metrics.tags.application=${spring.application.name}` | Etiqueta cada metrica con `application="venta"`, que es la etiqueta por la que agrupa el tablero |
| `management.metrics.distribution.percentiles-histogram.http.server.requests=true` | Publica los buckets de `http_server_requests_seconds` que hacen falta para calcular percentiles de latencia |

Rutas resultantes: `GET /actuator/prometheus` para las metricas y
`GET /actuator/health`, `GET /actuator/health/readiness` y
`GET /actuator/health/liveness` para el estado.

### Stack local de monitoreo

El sistema y su monitoreo se levantan con un solo comando desde
`docker-compose.yml`:

```bash
cp .env.example .env      # incluye GRAFANA_USER y GRAFANA_PASSWORD
docker compose up -d --build
```

| Componente | Imagen | URL local | Rol |
|------------|--------|-----------|-----|
| venta | build del repositorio | <http://localhost:8080> | Microservicio instrumentado; expone `/actuator/prometheus` |
| despacho | build de `../msv-despacho` | <http://localhost:8081> | Microservicio hermano, instrumentado igual |
| Prometheus | `prom/prometheus:v3.1.0` | <http://localhost:9090> | Scrapea cada 15 s (`scrape_interval: 15s` en `observabilidad/prometheus.yml`) los jobs `venta`, `despacho`, `cadvisor` y a si mismo |
| Grafana | `grafana/grafana:11.4.0` | <http://localhost:3000> | Tableros; usuario y clave salen de `.env` |
| cAdvisor | `gcr.io/cadvisor/cadvisor:v0.49.1` | <http://localhost:8082> | Metricas de CPU y memoria por contenedor |
| PostgreSQL | `postgres:16` | — | Base de datos del stack |

Grafana no se configura a mano: `observabilidad/grafana/provisioning` se monta
como directorio de aprovisionamiento, asi que al arrancar ya trae el *datasource*
Prometheus (`datasources/prometheus.yml`, apuntando a `http://prometheus:9090`) y
el tablero **Microservicios Innovatech**
(`dashboards/microservicios.json`, UID `microservicios-innovatech`). El
aprovisionamiento declara `allowUiUpdates: false`, por lo que el tablero que se
ve es siempre el versionado en el repositorio.

**Los dos paneles de cAdvisor no muestran datos si el stack se levanta sobre
Docker Desktop en Windows.** El contenedor de cAdvisor arranca y expone unas
1.700 series, pero todas quedan identificadas solo por `id="/docker/<hash>"`,
sin la etiqueta `name`, que es la que usan las consultas de los paneles. La
causa esta en su propio log:

```
Failed to process watch event: failed to identify the read-write layer ID
for container "...": open /rootfs/var/lib/docker/image/overlayfs/layerdb/
mounts/<hash>/mount-id: no such file or directory
```

Docker Desktop usa el controlador de almacenamiento `overlayfs`, que no mantiene
el arbol `layerdb` del que cAdvisor lee los metadatos para resolver el nombre
del contenedor. Los montajes declarados en `docker-compose.yml` son los
estandar y correctos: sobre un host Linux con `overlay2`, que es lo que usan el
runner de GitHub Actions y los nodos del cluster, los dos paneles se llenan sin
cambios. No se adapto la consulta al `id` porque etiquetar los paneles con el
hash del contenedor en lugar de su nombre los vuelve ilegibles.

Las metricas de la JVM y de las peticiones HTTP no dependen de cAdvisor: salen
de Micrometer dentro de cada servicio, por lo que el resto del tablero funciona
igual en cualquier entorno.

### Metricas clave

Las metricas no se eligieron por estar disponibles, sino aplicando dos metodos
complementarios que cubren las dos caras del sistema:

- **RED**, para los servicios, mira el trabajo que atienden desde fuera: *Rate*
  (peticiones por segundo), *Errors* (errores 5xx por segundo) y *Duration*
  (latencia p95). Son las tres primeras filas de la tabla y responden a la
  pregunta de si el usuario esta siendo bien atendido.
- **USE**, para los recursos, mira el agotamiento desde dentro: *Utilization*
  (CPU por contenedor), *Saturation* (memoria del contenedor y heap de la JVM)
  y *Errors*. Responden a por que el servicio se degrada antes de caerse.

A eso se suma la disponibilidad (`up`), que es la senal de corte: si vale 0 las
demas metricas no significan nada porque no hay nadie respondiendo. Las cuatro
senales doradas quedan cubiertas por la combinacion de ambos metodos: latencia,
trafico, errores y saturacion.

**Objetivos de servicio.** Sobre esas metricas el equipo fija sus SLI y el SLO
asociado, que es el que decide si un despliegue se revierte:

| SLI | SLO propuesto | Consecuencia si se incumple |
|-----|---------------|------------------------------|
| Disponibilidad (`up`) | 99% mensual | Revisar sondas y recursos del Deployment |
| Proporcion de peticiones sin error 5xx | 99,5% semanal | Revertir el ultimo despliegue |
| Latencia p95 | Por debajo de 500 ms | Revisar consultas y tamano del pool de conexiones |

El MTTR, el tiempo medio que toma restablecer el servicio, es la metrica que
justifica el gasto en observabilidad: el tablero y los logs centralizados
existen para acortar la parte del incidente que se va en entender que pasa, que
suele ser la mas larga.

| Metrica | Origen | Para que sirve |
|---------|--------|----------------|
| Disponibilidad | `up{job=~"venta\|despacho"}` | Indica si Prometheus logro scrapear cada servicio. Es la primera senal de una caida: si vale 0 el servicio no responde, sin importar lo que digan las demas metricas |
| Peticiones por segundo | `sum by (application) (rate(http_server_requests_seconds_count[1m]))` | Carga real que recibe cada microservicio. Da la base para dimensionar replicas y para comparar el comportamiento antes y despues de un cambio |
| Errores 5xx por segundo | `sum by (application) (rate(http_server_requests_seconds_count{status=~"5.."}[1m]))` | Separa las fallas del servidor de los errores de cliente (4xx). Es la metrica que justifica un rollback |
| Latencia p95 | `histogram_quantile(0.95, sum by (le, application) (rate(http_server_requests_seconds_bucket[5m])))` | Tiempo de respuesta que experimenta el 95% de las peticiones. Expone la degradacion que el promedio esconde |
| CPU por contenedor | `sum by (name) (rate(container_cpu_usage_seconds_total{name=~"venta\|despacho\|postgres"}[1m]))` (cAdvisor) | Consumo de CPU medido afuera de la JVM. Permite contrastar el uso real con `requests` y `limits` del Deployment |
| Memoria por contenedor | `container_memory_usage_bytes{name=~"venta\|despacho\|postgres"}` (cAdvisor) | Memoria total del contenedor, incluida la que la JVM usa fuera del heap. Es la que se compara contra `limits.memory` para anticipar un OOMKilled |
| Memoria JVM usada | `sum by (application) (jvm_memory_used_bytes{area="heap"})` | Heap ocupado por la aplicacion. Junto con la metrica anterior distingue una fuga en el heap de un consumo que crece fuera de el |
| Tiempo de despliegue | Resumen del job `despliegue-simulado` (`$GITHUB_STEP_SUMMARY`) | Segundos entre `docker compose up -d --build` y el primer `curl` correcto a los dos endpoints. Si la marca de inicio no esta disponible, el paso lo informa en el resumen en lugar de publicar un valor |
| Cobertura de pruebas | JaCoCo en la fase `verify`, consumida por SonarCloud | Porcentaje de codigo ejercitado por las pruebas. Es una de las condiciones del quality gate, no un dato aparte |

### Logs

Las metricas dicen que algo va mal; los logs dicen por que. El servicio emite
sus registros en formato ECS usando el soporte de logging estructurado que trae
Spring Boot, sin dependencias adicionales:

```properties
logging.structured.format.console=ecs
logging.structured.format.file=ecs
logging.file.name=/var/log/app/venta.json
logging.structured.ecs.service.name=${spring.application.name}
logging.structured.ecs.service.environment=${ENTORNO:local}
```

Cada linea es un objeto JSON con marca de tiempo, nivel, nombre del servicio,
entorno, hilo y mensaje, en lugar de texto plano que habria que analizar con
expresiones regulares:

```json
{"@timestamp":"2026-11-29T21:39:54.403Z","log":{"level":"INFO",
 "logger":"com.citt.persistence.services.VentaServiceImpl"},
 "service":{"name":"venta","environment":"local"},
 "message":"Venta creada id=150 valor=2500"}
```

Las operaciones que cambian el estado se registran en `INFO` (alta,
actualizacion y baja, con el identificador afectado) y los intentos sobre
registros inexistentes en `WARN`. No se registran cuerpos de peticion completos
ni datos personales: solo el identificador y los campos necesarios para seguir
la operacion.

El Dockerfile crea `/var/log/app` y lo asigna al usuario `1001`. Sin eso el
contenedor, que no corre como root, falla al abrir el fichero:

```
ERROR in ch.qos.logback.core.rolling.RollingFileAppender[FILE]
  openFile(/var/log/app/venta.json,true) call failed.
  java.io.FileNotFoundException: /var/log/app/venta.json (Permission denied)
```

**Centralizacion.** Los dos microservicios escriben a un volumen compartido que
Promtail lee. Promtail interpreta el JSON, promueve `nivel` y `servicio` a
etiquetas y envia las lineas a Loki, que Grafana consulta como un origen de
datos mas. El resultado es que los logs se consultan junto a las metricas, en
el mismo tablero y sobre el mismo rango de tiempo, sin entrar a cada contenedor
con `docker compose logs`.

| Consulta | Para que sirve |
|----------|----------------|
| `{job="microservicios"}` | Flujo completo de ambos servicios |
| `{servicio="venta", nivel="WARN"}` | Solo las advertencias de un servicio |
| `sum by (servicio, nivel) (count_over_time({job="microservicios", nivel=~"WARN\|ERROR"}[1m]))` | Advertencias y errores por minuto, que es el panel del tablero |

La retencion es de 72 horas (`retention_period` en
`observabilidad/loki/loki.yml`): suficiente para investigar un incidente
reciente sin que el volumen crezca sin control en un entorno de desarrollo.

### Observabilidad en la nube

En AWS el monitoreo se apoya en CloudWatch sobre el cluster EKS
**`innovatech-eks`** (cuenta `159719490741`, region **us-east-1**, Kubernetes
1.37, tres nodos `t3.medium` del grupo `innovatech-nodes` repartidos en tres
zonas de disponibilidad):

- **Registros del plano de control en CloudWatch Logs.** Estan habilitados los
  cinco tipos que ofrece EKS — `api`, `audit`, `authenticator`,
  `controllerManager` y `scheduler` — de modo que las decisiones del plano de
  control (quien autentico, que programo el scheduler, que rechazo el API server)
  quedan registradas fuera del cluster. El grupo
  `/aws/eks/innovatech-eks/cluster` recibe esos registros con 12 flujos activos,
  entre ellos `kube-apiserver`, `kube-apiserver-audit`, `authenticator` y
  `cloud-controller-manager`. Los escribe EKS con el rol del plano de control
  (`LabEksClusterRole`) y no los agentes que corren en los nodos, y por eso si
  llegan.
- **Container Insights desplegado, sin escritura de metricas.** El complemento
  de observabilidad deja 12 pods en ejecucion en el namespace
  `amazon-cloudwatch`: el controlador de observabilidad, tres `cloudwatch-agent`
  (uno por nodo), el `cluster-scraper` y tres `fluent-bit`. Los agentes se
  ejecutan pero en este entorno no pueden publicar: no existen grupos de
  registro `/aws/containerinsights/` ni metricas de nodos, pods y contenedores
  en CloudWatch. La causa es la limitacion 3 de la seccion siguiente — el rol de
  los nodos no incluye `CloudWatchAgentServerPolicy` y el laboratorio no permite
  adjuntarla.
- **Que se usa mientras esa restriccion este vigente.** Las metricas de la
  aplicacion (peticiones, errores, latencia y memoria) se observan con el stack
  de Prometheus y Grafana descrito arriba, y del cluster se observa lo que
  entregan `kubectl` (eventos del planificador, estado de los pods y resultado
  del rollout) y los registros del plano de control. Las decisiones de la seccion
  [Decisiones tecnicas del despliegue en EKS](#decisiones-tecnicas-del-despliegue-en-eks)
  salieron de esas dos fuentes.

### Limitaciones del entorno AWS Academy Learner Lab

El cluster se creo y se desplego en una cuenta de **AWS Academy Learner Lab**,
cuyo rol de usuario (`voclabs`) no permite administrar IAM ni habilitar todos
los servicios de observabilidad. Las tres limitaciones siguientes aparecieron
durante el despliegue y condicionan lo que el cluster puede reportar.

**1. Network Flow Monitor no autorizado.** Al crear el cluster con la
supervision de red de contenedores activada:

```
User: arn:aws:sts::159719490741:assumed-role/voclabs/user4931015=max.hernandezg@duocuc.cl is not authorized
to perform: networkflowmonitor:ListMonitors on resource: arn:aws:networkflowmonitor:us-east-1:159719490741:monitor/*
because no identity-based policy allows the networkflowmonitor:ListMonitors action
```

No hay mapa de servicios ni tabla de flujo de red. El analisis de trafico entre
microservicios queda cubierto solo por las metricas de peticiones y latencia que
expone cada servicio.

**2. EKS Pod Identity rechazado.** Al asociar el rol `LabRole` a las cuentas de
servicio `ebs-csi-controller-sa` y `cloudwatch-agent`, la consola respondio:

```
Trust policy of the role provided is invalid.
```

Pod Identity exige que el rol confie en `pods.eks.amazonaws.com`, y el
laboratorio no permite editar politicas de confianza de IAM. Los complementos
quedan dependiendo del rol de instancia de los nodos.

**3. El rol de los nodos no puede ampliarse.** `LabEksNodeRole` tiene
exactamente tres politicas adjuntas — `AmazonEC2ContainerRegistryReadOnly`,
`AmazonEKS_CNI_Policy` y `AmazonEKSWorkerNodePolicy` — y no incluye
`CloudWatchAgentServerPolicy`. Al intentar adjuntarla:

```
User: ... is not authorized to perform: iam:AttachRolePolicy on resource: role ...LabEksNodeRole...
because no identity-based policy allows the iam:AttachRolePolicy action
```

Como Pod Identity tampoco esta disponible (limitacion 2), el agente de
CloudWatch y fluent-bit heredan el rol de instancia de los nodos y no tienen
permiso de escritura: se ejecutan pero no publican. De ahi que Container
Insights no reciba metricas y que no existan grupos de registro
`/aws/containerinsights/`. La misma limitacion deja sin permisos al controlador
EBS CSI, con la consecuencia descrita en la decision B.

### Decisiones tecnicas a partir de las metricas

Las metricas del tablero se usan para ajustar parametros concretos de este
sistema, no como informacion de contexto. `container_memory_usage_bytes` del
contenedor `venta` es lo que permite dimensionar el Deployment: `k8s/venta.yaml`
declara hoy `requests.memory: 512Mi` y `limits.memory: 1Gi`, y si la serie se
estabiliza muy por debajo del request el pod esta reservando memoria que nadie
usa y el valor baja, mientras que si se acerca al limite lo que corresponde es
subirlo antes de que kubelet mate el pod por OOM; la comparacion con
`jvm_memory_used_bytes{area="heap"}` dice si ese crecimiento viene del heap de la
aplicacion o del consumo fuera de el, que es lo que distingue una fuga de un
limite mal calculado. La **latencia p95** es el insumo de la decision sobre el
HPA: el autoscaler escala por CPU al 50% sobre un request de `250m` (es decir,
alrededor de `125m`), asi que si el p95 sube mientras la CPU se mantiene bajo ese
umbral el HPA no va a reaccionar y el ajuste que corresponde es bajar el
`averageUtilization` o subir `maxReplicas`, que hoy esta en 3; y si el p95 sube
junto con la CPU, el HPA ya esta escalando y lo que hace falta es ampliar el
techo de replicas. La **tasa de 5xx** es la que habilita un rollback inmediato:
como el CD publica cada imagen etiquetada con el SHA del commit, basta apuntar el
Deployment al SHA anterior con `kubectl set image` para volver a la version sana,
y la decision de hacerlo se toma sobre esa serie y no sobre reportes de usuarios.
La **disponibilidad** (`up`) junto con el resultado de la sonda de readiness
indica si el problema es del servicio o del margen de arranque: la sonda espera
`initialDelaySeconds: 40`, y si el arranque de la aplicacion se acerca a ese
margen hay que subirlo o el rolling update va a reiniciar pods sanos. Por ultimo,
el **tiempo de despliegue** que publica el resumen del job permite detectar que el
pipeline se esta degradando en el tiempo, y la **cobertura** de JaCoCo es la que
decide si un cambio puede integrarse, porque el quality gate la evalua como
condicion bloqueante.

### Decisiones tecnicas del despliegue en EKS

Cada ajuste de esta lista salio de un dato concreto del cluster — un evento del
planificador, el estado de un pod o el resultado del rollout — y no de una
suposicion previa. Se deja el sintoma, el mensaje que lo expuso y la decision
que se tomo.

**A. No hay StorageClass por defecto.** El pod de la base no se programaba y el
evento del planificador decia:

```
0/2 nodes are available: pod has unbound immediate PersistentVolumeClaims
```

EKS ya no crea una StorageClass por defecto, asi que el
`PersistentVolumeClaim` de PostgreSQL no tenia a quien pedir el volumen. Se
agrego a `k8s/postgres.yaml` una clase `gp3` con el provisionador
`ebs.csi.aws.com` y `volumeBindingMode: WaitForFirstConsumer`, de modo que el
volumen se cree en la misma zona de disponibilidad donde el planificador deja el
pod.

**B. El volumen nunca se aprovisiono.** Con la clase ya definida el evento
cambio a:

```
running PreBind plugin "VolumeBinding": binding volumes: context deadline exceeded
```

Es consecuencia de la limitacion 3: el controlador EBS CSI no tiene permisos
para crear el volumen. Se opto por almacenamiento efimero (`emptyDir`) para la
base, dejando constancia de que con esa configuracion los datos no sobreviven al
reinicio del pod. El `PersistentVolumeClaim` queda declarado en el manifiesto:
en un entorno sin esa restriccion corresponde volver a montarlo.

**C. Limite de pods por nodo.** La segunda replica de cada microservicio no se
programaba:

```
0/2 nodes are available: 1 Too many pods, 1 node(s) didn't match pod topology spread constraints
```

El limite no era CPU ni memoria: un `t3.medium` admite 17 pods con el CNI de
VPC, y los DaemonSets de observabilidad consumieron ese presupuesto. Se escalo
el grupo `innovatech-nodes` de 2 a 3 nodos en lugar de bajar las replicas, para
conservar el reparto entre zonas y la alta disponibilidad que declara
`topologySpreadConstraints` en `k8s/venta.yaml`.

**D. Tiempo de arranque de los pods.** El complemento de observabilidad inyecta
en cada pod cuatro contenedores init de instrumentacion de OpenTelemetry (java,
nodejs, python y dotnet). En un cluster frio el arranque supera los 180 segundos
que esperaba el pipeline, por lo que el tiempo de espera de
`kubectl rollout status` se subio a 600 segundos. El control sigue existiendo:
un rollout que no converge en ese margen falla el job.

**E. Secreto vacio.** El secreto `DB_PASSWORD` existia en el repositorio pero
con valor vacio, y la imagen de PostgreSQL se niega a inicializarse sin
contrasena de superusuario: los cinco pods del namespace terminaban en
`CrashLoopBackOff` sin una causa visible en el pipeline. Se agrego al job de
despliegue una validacion que lo detiene con un mensaje explicito antes de
aplicar los manifiestos:

```bash
if [ -z "$DB_PASSWORD" ]; then
  echo "El secreto DB_PASSWORD esta vacio: PostgreSQL no puede inicializarse" >&2
  exit 1
fi
```

**F. Propagacion del cambio de clave.** Actualizar el Secret no bastaba: las
variables tomadas de un Secret con `secretKeyRef` se resuelven al crear el pod y
no al reiniciar el contenedor, de modo que el pod de la base seguia usando el
valor anterior. El job agrega al Deployment de PostgreSQL una anotacion con el
hash de la contrasena, que provoca un rollout unicamente cuando la clave cambia
y no recrea la base en cada despliegue:

```bash
kubectl patch deployment postgres -n innovatech \
  -p "{\"spec\":{\"template\":{\"metadata\":{\"annotations\":{\"checksum/db-credentials\":\"$(printf %s "$DB_PASSWORD" | sha256sum | cut -d' ' -f1)\"}}}}}"
```

---

## Evidencia de ejecucion

Las capturas estan en `docs/evidencia/`. No ilustran una configuracion: son el
estado observado del sistema en ejecucion.

### Despliegue en el cluster

![Pods en ejecucion en EKS](docs/evidencia/01-pods-ejecutando-eks.jpg)

![Pods tras el despliegue automatizado](docs/evidencia/07-pods-tras-despliegue-automatizado.jpg)

El mismo namespace tras una ejecucion posterior del workflow. Las cuatro
replicas de venta y despacho aparecen creadas hace tres y cuatro minutos, y
`postgres` sigue con cinco horas de vida: el despliegue sustituyo solo las
aplicaciones y no toco la base de datos, que es el comportamiento buscado.

Los cinco pods del namespace `innovatech` en estado `Running`: las replicas de
venta y despacho y la base de datos. Es el resultado del workflow
`deploy-eks.yml`, no de un `kubectl apply` manual.

![Nodos y grupo de nodos](docs/evidencia/03-nodos-y-grupo-eks.jpg)

El grupo de nodos del cluster. Se amplio de dos nodos a tres cuando el
planificador dejo de poder ubicar pods: una instancia `t3.medium` admite 17
pods como maximo y los `topologySpreadConstraints` impedian amontonarlos en el
nodo restante.

![Registros del plano de control en CloudWatch](docs/evidencia/02-cloudwatch-logs-plano-control.jpg)

Los flujos de registro del plano de control llegando a CloudWatch Logs bajo
`/aws/eks/innovatech-eks/cluster`.

### Metricas y logs

![Tablero de Grafana](docs/evidencia/04-grafana-dashboard-microservicios.jpg)

El tablero con carga real sobre ambos servicios: disponibilidad, peticiones por
segundo, errores 5xx en cero, latencia p95 y el diente de sierra que deja el
recolector de basura en la memoria de la JVM.

![Logs en Grafana via Loki](docs/evidencia/06-grafana-logs-loki.jpg)

Los logs de la aplicacion consultados desde el mismo tablero, con `nivel` y
`servicio` como etiquetas. Se ven las trazas de negocio: altas en `INFO` e
intentos sobre identificadores inexistentes en `WARN`.

![Paneles de cAdvisor sin datos](docs/evidencia/05-grafana-paneles-cadvisor-sin-datos.jpg)

Se incluye tambien la limitacion: sobre Docker Desktop los dos paneles de
cAdvisor quedan vacios, por la razon que explica la seccion de observabilidad.
Sobre un host Linux se llenan sin cambios.

## Cumplimiento y calidad

El job `analisis-seguridad` ejecuta tres puertas en este orden. Los pasos de un
job de GitHub Actions corren en secuencia y el primero que devuelve un codigo
distinto de cero aborta el job, asi que cada puerta detiene el pipeline:

| Orden | Puerta | Que verifica | Si falla |
|-------|--------|--------------|----------|
| 1 | `bash scripts/auditoria.sh` | Auditoria propia del repositorio: que el `Dockerfile` declare un usuario no root, que no haya credenciales en claro en archivos versionados, que `ci.yml` conserve el quality gate bloqueante y el umbral de severidad de Snyk, que exista `.github/dependabot.yml` y que `pom.xml` declare JaCoCo | El script imprime cada verificacion como `OK` o `FALLA` con el detalle de las lineas detectadas, informa el total de verificaciones y fallas, y termina con codigo 1. Los pasos siguientes del job no se ejecutan |
| 2 | Snyk — `snyk test --severity-threshold=high` | Vulnerabilidades conocidas en las dependencias Maven del proyecto | El comando devuelve codigo distinto de cero ante la primera vulnerabilidad de severidad alta o critica y aborta el job. Las de severidad media y baja quedan reportadas sin cortar el pipeline |
| 3 | SonarCloud — `./mvnw -B verify sonar:sonar -Dsonar.qualitygate.wait=true` | Analisis estatico del codigo y las condiciones del quality gate (bugs, vulnerabilidades, code smells y cobertura, que llega desde el reporte de JaCoCo) | `-Dsonar.qualitygate.wait=true` deja el paso esperando el veredicto de SonarCloud y lo marca en rojo si el gate no se cumple |

El escaneo se ejecuta con el CLI de Snyk instalado en el runner
(`npm install -g snyk` y despues `snyk test`) y no con la accion
`snyk/actions/maven`. Esa accion corre dentro de su propio contenedor pero
recibe el `JAVA_HOME` del runner, una ruta que dentro del contenedor no existe,
asi que Maven aborta antes de resolver el arbol de dependencias. El CLI se
ejecuta en el mismo entorno donde `setup-java` dejo el JDK y no tiene ese
problema.

**Consecuencia sobre el despliegue.** `docker-build` declara
`needs: [build-test, analisis-seguridad]` y `despliegue-simulado` declara
`needs: docker-build`. Si cualquiera de las tres puertas falla, el job de
construccion de la imagen no arranca y el de despliegue tampoco: no se produce
imagen ni se despliega nada. Y como el CD (`deploy-eks.yml`) solo se dispara con
un push a `main`, al que unicamente se llega por Pull Request con el CI en verde,
un cambio que no pase estas puertas no alcanza ECR ni el cluster.

**Actualizacion de dependencias.** Dependabot revisa semanalmente las
dependencias Maven y las acciones de GitHub Actions, y abre un Pull Request por
cada actualizacion disponible, que pasa por el mismo pipeline antes de poder
integrarse. Las actualizaciones de version mayor estan excluidas (`ignore` con
`version-update:semver-major`) porque implican migraciones y se evaluan por
separado.

### Proteccion de la rama main

Las compuertas del pipeline solo sirven si no se pueden esquivar. Sin
proteccion de rama, un `git push` directo a `main` integra codigo sin que
ningun check se haya ejecutado, y el CI pasa a ser informativo.

La rama `main` de este repositorio esta protegida con:

| Regla | Valor |
|-------|-------|
| Pull request obligatorio antes de integrar | Si |
| Aprobaciones requeridas | 1 |
| Las aprobaciones se descartan al subir cambios nuevos | Si |
| Check obligatorio | `Compilar y ejecutar pruebas` |
| La rama debe estar al dia con `main` antes de integrar | Si |
| Conversaciones resueltas antes de integrar | Si |
| Force push sobre `main` | Bloqueado |
| Eliminacion de `main` | Bloqueado |

**Por que el check obligatorio es solo el de compilacion y pruebas.** El job
`analisis-seguridad` esta hoy en rojo por los 35 hallazgos de Snyk que no
tienen correccion dentro de la rama 3.5.x, segun se explica mas arriba.
Exigirlo como check bloqueante dejaria la rama congelada: ningun Pull Request
podria integrarse hasta migrar a Spring Boot 4, incluidos los que corrigen
documentacion. Se exige entonces el check que acredita que el codigo compila y
que las pruebas pasan, y la compuerta de seguridad sigue ejecutandose y
reportando en cada Pull Request sin bloquear el repositorio.

Es una decision consciente y reversible: cuando los hallazgos se corrijan, el
check de seguridad se agrega a la lista de obligatorios.

### Remediacion registrada

La puerta de Snyk no es decorativa: detuvo el pipeline de este repositorio y
obligo a cambiar dependencias antes de poder continuar.

El proyecto venia con Spring Boot 3.4.4. Con el umbral en `high`, Snyk reporto
86 vulnerabilidades abiertas en el arbol transitivo, 21 de ellas criticas:

```
Arbitrary Code Injection [CRITICAL] in org.springframework:spring-webmvc@6.2.5
  introduced by com.citt:Springboot-API-REST@0.0.1-SNAPSHOT
             > spring-boot-starter-web@3.4.4 > spring-webmvc@6.2.5

Total security issues: 86
Open: 86 [ 21 CRITICAL  65 HIGH  0 MEDIUM  0 LOW ]
```

El job quedo en rojo y, por el encadenamiento con `needs` descrito mas arriba,
`docker-build` y `despliegue-simulado` quedaron en `skipped`: no se construyo
imagen ni se desplego nada. Es exactamente el comportamiento buscado, con una
falla real y no con un caso de prueba.

La primera correccion fue subir el parent de Spring Boot a 3.5.16, que gestiona
Spring Framework 6.2.19 (catorce parches por delante de la 6.2.5 reportada),
Tomcat 10.1.55 y Jackson 2.21.4. Los hallazgos bajaron de 86 a 46 y la
inyeccion de codigo arbitrario desaparecio.

Se mantuvo deliberadamente la rama 3.x. Dependabot habia propuesto la 4.1.1,
pero Spring Boot 4 reubica anotaciones de prueba como `@WebMvcTest` y la
compilacion fallo con `symbol: class WebMvcTest`. Un salto de version mayor es
una migracion con cambios de codigo, no una actualizacion de seguridad, y por
eso `dependabot.yml` excluye `version-update:semver-major`. La 3.5.16 es el
ultimo parche de la rama vigente y no exigio ningun cambio de codigo:
`./mvnw verify` paso sin tocar las pruebas.

La segunda correccion salio de leer el informe de las 46 restantes, que dejo a
la vista un defecto que no era de seguridad sino de consistencia:
`spring-boot-starter-data-jpa` tenia `<version>3.4.3</version>` escrito a mano,
asi que el starter de JPA corria en una linea de Spring Boot distinta a la del
resto del proyecto y quedaba fuera de la gestion del parent. Se quito esa
version fija para que la herede. Junto con eso se subio `springdoc` de 2.7.0 a
2.8.17 y se sobrescribieron por propiedad dos versiones que el parent fija por
debajo de su ultimo parche publicado:

```xml
<postgresql.version>42.7.15</postgresql.version>
<micrometer.version>1.16.9</micrometer.version>
```

Las 24 pruebas del repositorio siguen pasando despues de los cuatro cambios.

**Estado final y por que el pipeline queda en rojo.** Las dos correcciones
bajaron los hallazgos de 86 a 35 (10 criticos y 25 altos). Para los 35
restantes Snyk no ofrece ninguna version corregida dentro de la rama 3.5.x: sus
propuestas apuntan todas a Spring Boot 4.0.x o superior.

```
Upgrade spring-boot-starter-web@3.5.16        to ...@4.0.0  to fix
Upgrade spring-boot-starter-actuator@3.5.16   to ...@4.0.10 to fix
Upgrade spring-boot-starter-test@3.5.16       to ...@4.0.10 to fix
```

La migracion se evaluo en serio, no se descarto por comodidad: se probo en la
rama `intento-sb4-msv_ventas`, publicada en este repositorio, y funciona: las
24 pruebas pasan y no se toca codigo de produccion. Pero arrastra dos riesgos que no conviene asumir sin mas tiempo de
verificacion:

1. Spring Boot 4 cambia a Jackson 3, que activa `FAIL_ON_NULL_FOR_PRIMITIVES`
   por defecto. En el microservicio despacho eso altera el contrato de la API:
   todo cuerpo JSON que omita un campo primitivo deja de deserializar y pasa a
   devolver 400 sin el envoltorio de error de la aplicacion.
2. Obliga a subir `springdoc` de 2.8.x a 3.x, un salto de version mayor de una
   libreria de terceros cuya interfaz no alcanzo a validarse.

Se decidio no silenciar los hallazgos. Se evaluo escribir un archivo `.snyk`
con exclusiones justificadas y fecha de expiracion, que es la practica habitual
cuando no existe parche, y se descarto: dejaria el pipeline en verde a costa de
ocultar 35 vulnerabilidades reales que el equipo no ha corregido.

El pipeline queda en rojo a proposito. Ese rojo es el comportamiento correcto
de la compuerta, no una falla del proyecto: ante vulnerabilidades criticas sin
corregir, la construccion se detiene. Los jobs `docker-build` y
`despliegue-simulado` quedan en `skipped` como consecuencia, y la evidencia que
aportaban esta cubierta igualmente por el workflow de despliegue a EKS, que es
independiente de esta compuerta, y por el tablero de Grafana.

La migracion a Spring Boot 4 queda planificada como trabajo propio, resolviendo
el cambio de contrato en el binding de la peticion en lugar de relajar la
deserializacion de toda la aplicacion.


En el mismo cambio se saco `target/` del indice de git. El `.gitignore` ya lo
excluia, pero seis artefactos de compilacion (`.class` y copias de
`application.properties`) habian quedado versionados antes de que ese archivo
existiera, y `.gitignore` no destrackea lo que ya esta comiteado.

---

## Declaracion de uso de Inteligencia Artificial

Conforme a las indicaciones de la evaluacion y a la politica institucional
(<https://bibliotecas.duoc.cl/ia>), se declara:

- **Herramienta utilizada:** Claude (Anthropic), asistente de codigo.
- **Uso dado:** apoyo en la redaccion y formato de la documentacion tecnica
  (este README y `CONTRIBUTING.md`, incluido el registro de las limitaciones del
  entorno y de las decisiones del despliegue), configuracion de los archivos
  YAML de GitHub Actions y de los manifiestos de Kubernetes (`StorageClass`,
  almacenamiento de la base y anotacion que propaga el cambio de clave),
  configuracion de la observabilidad en local (Prometheus, Grafana y cAdvisor) y
  en el cluster (CloudWatch), el script de auditoria `scripts/auditoria.sh` y
  revision de la estructura del repositorio.
- **Uso dado en esta etapa:** configuracion del logging estructurado y de su
  centralizacion en Loki, analisis del informe de vulnerabilidades de Snyk y de
  las actualizaciones de dependencias aplicadas, evaluacion de la migracion a
  Spring Boot 4 registrada en la rama `intento-sb4`, el umbral de cobertura de
  JaCoCo y las verificaciones agregadas al script de auditoria.
- **Validacion:** el equipo reviso, ejecuto y verifico todo el contenido
  generado: los workflows fueron ejecutados en GitHub Actions, las pruebas
  corridas localmente antes de integrarse y el estado del cluster comprobado con
  `kubectl` y en la consola de AWS, incluidos los mensajes de error que se citan
  en este documento.
- **Alcance del apoyo en la documentacion:** la primera redaccion de varias
  secciones de este README, incluidas las que explican decisiones tecnicas, se
  elaboro con apoyo de la herramienta a partir de los hechos observados en las
  ejecuciones. El equipo reviso cada una, verifico que correspondiera a lo que
  efectivamente hizo y la reescribio donde no reflejaba su propio razonamiento.
  Las decisiones en si fueron tomadas por el equipo: que dependencias
  actualizar, no integrar la migracion a Spring Boot 4, dejar la compuerta de
  seguridad en rojo en lugar de silenciar los hallazgos, y documentar las
  limitaciones del entorno en vez de simular un resultado.
- **Sin apoyo de IA:** las conclusiones y las reflexiones individuales de la
  seccion siguiente fueron redactadas integramente por cada integrante, sin
  intervencion de la herramienta en su contenido ni en su redaccion.

## Conclusiones y reflexiones individuales

<!-- Esta seccion debe ser redactada por cada integrante SIN apoyo de IA,
     segun lo exige la pauta de la evaluacion. Incluir aprendizaje y
     contribucion personal al proyecto. -->

**Maximiliano Hernandez Gallardo:**
Durante el desarrollo de esta evaluación pude comprender de manera práctica la
importancia de la observabilidad dentro de una arquitectura basada en
microservicios. La implementación de métricas, registros centralizados y
paneles de monitoreo permitió obtener información objetiva sobre el
comportamiento de las aplicaciones y tomar decisiones fundamentadas. Además,
la experiencia de trabajar con EKS, GitHub Actions y herramientas de seguridad
reforzó mi comprensión del enfoque DevOps, donde la automatización, la calidad
y la seguridad deben estar presentes durante todo el ciclo de vida del
software.

**Marcos del Canto Vargas:**
La experiencia permitió comprobar que un pipeline de integración y despliegue
continuo no solo sirve para automatizar tareas, sino también para proteger la
calidad del producto mediante compuertas de seguridad y validaciones
automáticas. Uno de los aprendizajes más relevantes fue observar cómo los
hallazgos detectados por Snyk influyeron directamente en las decisiones
técnicas tomadas por el equipo. Asimismo, comprender las limitaciones reales
de un entorno cloud administrado ayudó a distinguir entre problemas de
infraestructura y aspectos propios del desarrollo de software, fortaleciendo
la capacidad de análisis y resolución de problemas.

---

## API REST

Base: `/api/v1/ventas` — documentacion interactiva en `/swagger-ui.html`.

| Metodo | Ruta | Descripcion | Respuesta |
|--------|------|-------------|-----------|
| `POST` | `/api/v1/ventas` | Crear una venta | `201 Created` + encabezado `Location` |
| `GET` | `/api/v1/ventas` | Listar todas las ventas | `200 OK` |
| `GET` | `/api/v1/ventas/{idVenta}` | Obtener una venta por ID | `200 OK` / `404 Not Found` |
| `PUT` | `/api/v1/ventas/{idVenta}` | Actualizar una venta | `200 OK` / `404 Not Found` |
| `DELETE` | `/api/v1/ventas/{idVenta}` | Eliminar una venta | `204 No Content` / `404 Not Found` |

Entidad `Venta`: `idVenta`, `direccionCompra` (obligatoria), `valorCompra`,
`fechaCompra` (obligatoria, formato ISO) y `despachoGenerado`.

---

## Tecnologias

| Capa | Tecnologia |
|------|-----------|
| Lenguaje | Java 17 (Spring Boot 3.4.4) |
| Persistencia | Spring Data JPA — PostgreSQL 16 en produccion, H2 en pruebas |
| Documentacion de API | springdoc-openapi (Swagger UI) |
| Pruebas | JUnit 5 + Mockito, cobertura con JaCoCo |
| Instrumentacion | Spring Boot Actuator + Micrometer (registro Prometheus) |
| Monitoreo local | Prometheus, Grafana y cAdvisor (Docker Compose) |
| Monitoreo en la nube | CloudWatch Logs del plano de control; Container Insights desplegado pero sin permisos de escritura en el laboratorio |
| Analisis de codigo | SonarCloud (quality gate bloqueante) |
| Seguridad de dependencias | Snyk (umbral de severidad alta) y Dependabot |
| Contenedores | Docker (multi-stage, usuario no root) |
| Orquestacion local | Docker Compose |
| Orquestacion | Kubernetes — AWS EKS |
| Registro de imagenes | Amazon ECR |
| CI/CD | GitHub Actions |

---

## Estructura del repositorio

```
msv_ventas/
├── .github/
│   ├── workflows/
│   │   ├── ci.yml          # CI: pruebas + Sonar + imagen + stack simulado
│   │   └── deploy-eks.yml  # CD: build → push ECR → deploy EKS (push a main)
│   ├── ISSUE_TEMPLATE/     # Plantillas de issues
│   ├── PULL_REQUEST_TEMPLATE.md
│   ├── dependabot.yml      # Escaneo semanal de dependencias
│   └── CODEOWNERS          # Revisores automaticos de cada PR
├── docs/
│   └── bitacora-git.md     # Trazabilidad del flujo colaborativo
├── k8s/
│   ├── postgres.yaml       # Namespace + StorageClass + Deployment + Service de la base
│   └── venta.yaml          # Deployment + Service + HPA
├── observabilidad/
│   ├── prometheus.yml      # Scrape cada 15s de venta, despacho y cAdvisor
│   └── grafana/provisioning/
│       ├── datasources/    # Datasource Prometheus
│       └── dashboards/     # Tablero "Microservicios Innovatech"
├── scripts/
│   └── auditoria.sh        # Auditoria de cumplimiento ejecutada por el CI
├── src/
│   ├── main/java/com/citt/ # controller, persistence (entity, repository,
│   │                       # services), exceptions y config
│   ├── main/resources/     # application.properties (PostgreSQL + Actuator)
│   └── test/               # Pruebas automatizadas y configuracion H2
├── .dockerignore           # Lo que no entra al contexto de build de la imagen
├── .env.example            # Plantilla de variables de entorno (.env no se versiona)
├── .gitignore
├── CONTRIBUTING.md         # Guia de buenas practicas del repositorio
├── Dockerfile              # Imagen del microservicio (multi-stage, Maven + JRE)
├── docker-compose.yml      # Stack local: PostgreSQL + venta + despacho
├── mvnw / .mvn/            # Maven Wrapper (misma version de Maven para todos)
└── pom.xml                 # Dependencias Maven
```

---

## Ejecutar en local

### Stack completo con Docker Compose

`docker-compose.yml` levanta los tres contenedores del sistema — PostgreSQL 16,
el microservicio `venta` (8080) y el microservicio `despacho` (8081) — y los tres
del monitoreo: Prometheus (9090), Grafana (3000) y cAdvisor (8082), descritos en
[Observabilidad](#observabilidad). El
contexto de build de `despacho` es `../msv-despacho`, por lo que los dos
repositorios tienen que estar clonados como carpetas hermanas:

```bash
git clone https://github.com/maxhernandezg/msv_ventas.git
git clone https://github.com/maxhernandezg/msv-despacho.git

cd msv_ventas
cp .env.example .env
docker compose up --build
```

El archivo `.env` no se versiona (esta listado en `.gitignore`): el repositorio
publica solo `.env.example` como plantilla, y las credenciales reales quedan en
la maquina de cada integrante. De ahi salen `DB_NAME`, `DB_USERNAME` y
`DB_PASSWORD` con que se inicializa PostgreSQL, y `DB_ENDPOINT` y `DB_PORT` con
que los microservicios la encuentran por el DNS de la red `interna`. Los dos
servicios esperan el `healthcheck` (`pg_isready`) de la base antes de arrancar y
los datos persisten en el volumen nombrado `postgres_data`. `GRAFANA_USER` y
`GRAFANA_PASSWORD` fijan el usuario administrador de Grafana, cuyos datos
persisten en el volumen `grafana_data`.

```bash
docker compose ps             # estado de los seis servicios
docker compose logs -f venta
docker compose down           # agregar -v para borrar tambien el volumen de datos
```

Endpoints: `GET http://localhost:8080/api/v1/ventas` y
`GET http://localhost:8081/api/v1/despachos`. Prometheus queda en
<http://localhost:9090>, Grafana en <http://localhost:3000> con el tablero
**Microservicios Innovatech** ya aprovisionado y cAdvisor en
<http://localhost:8082>.

### Solo el microservicio venta

```bash
# Compilar y ejecutar las pruebas (usa H2 en memoria, no requiere PostgreSQL)
./mvnw verify

# Levantar el servicio (requiere una PostgreSQL accesible)
DB_ENDPOINT=localhost DB_PORT=5432 DB_NAME=innovatech \
DB_USERNAME=postgres DB_PASSWORD=<clave> ./mvnw spring-boot:run
```

Con Docker, sin Compose:

```bash
docker build -t venta:local .
docker run -p 8080:8080 \
  -e DB_ENDPOINT=<host-postgres> -e DB_PORT=5432 -e DB_NAME=innovatech \
  -e DB_USERNAME=postgres -e DB_PASSWORD=<clave> venta:local
```

La imagen final corre como usuario no root (UID 1001) y `.dockerignore` deja
fuera del contexto de build el historial de git, los manifiestos y los
artefactos de compilacion.

Endpoint principal: `GET http://localhost:8080/api/v1/ventas`

---

## Despliegue en el cluster EKS

El namespace, la base de datos y el microservicio se aplican desde los
manifiestos del repositorio. La unica pieza que no se versiona es el Secret con
la contrasena de la base, que en un despliegue manual se crea una sola vez y que
el pipeline de CD sincroniza desde el secreto `DB_PASSWORD` del repositorio:

```bash
aws eks update-kubeconfig --region us-east-1 --name innovatech-eks

# Namespace, StorageClass, Deployment y Service de PostgreSQL
kubectl apply -f k8s/postgres.yaml

# Secret con la clave de la base: no se versiona, se crea una sola vez
kubectl create secret generic db-credentials \
  --from-literal=password=<clave> -n innovatech

# Microservicio venta: Deployment + Service + HPA
kubectl apply -f k8s/venta.yaml
kubectl rollout status deployment/venta -n innovatech
```

`k8s/postgres.yaml` crea el namespace `innovatech`, la `StorageClass` `gp3`, un
`PersistentVolumeClaim` de 5Gi, el `Deployment` de `postgres:16` y un `Service`
de tipo ClusterIP llamado `postgres`. Ese nombre es el que resuelven los dos
microservicios: sus Deployment traen `DB_ENDPOINT: "postgres"`, asi que no hay
ninguna IP que configurar. El pod de la base queda en espera hasta que exista el
Secret `db-credentials`; una vez creado, kubelet lo toma y el pod arranca. Cada
Deployment lee la clave de ese mismo Secret con `secretKeyRef`, por lo que
ninguna credencial queda en el repositorio.

En este entorno el `PersistentVolumeClaim` no llega a aprovisionarse, porque el
controlador EBS CSI no tiene permisos para crear el volumen. El pod de la base
monta un `emptyDir`, de modo que los datos **no sobreviven** al reinicio del
pod; el PVC se mantiene declarado en el manifiesto para volver a montarlo en un
entorno que si lo permita. El detalle del diagnostico esta en las decisiones A y
B de [Decisiones tecnicas del despliegue en EKS](#decisiones-tecnicas-del-despliegue-en-eks).

El microservicio queda expuesto como `venta-service:8080` (ClusterIP) y es
consumido por el frontend a traves del DNS interno del cluster. El HPA lo escala
entre 2 y 3 replicas segun el uso de CPU.

Las sondas del Deployment consultan los grupos de salud de Actuator por HTTP:
`readinessProbe` en `/actuator/health/readiness` (el pod recibe trafico del
Service solo cuando la aplicacion responde) y `livenessProbe` en
`/actuator/health/liveness` (kubelet reinicia el contenedor si el contexto deja
de responder). Las dos rutas existen porque
`management.endpoint.health.probes.enabled=true` esta declarado en
`application.properties`.

### Estado verificado del despliegue

El despliegue se ejecuto sobre el cluster y quedo comprobado con estos datos:

| Comprobacion | Resultado |
|--------------|-----------|
| Pods del namespace `innovatech` | 5 en ejecucion: dos replicas de `venta`, dos de `despacho` y una de `postgres` |
| Resultado del rollout | `deployment "venta" successfully rolled out` y `deployment "despacho" successfully rolled out` |
| Nodos | 3 nodos `t3.medium` del grupo `innovatech-nodes`, repartidos en tres zonas de disponibilidad |
| Registros del plano de control | Grupo `/aws/eks/innovatech-eks/cluster` con 12 flujos activos |
| Agentes de observabilidad | 12 pods en ejecucion en el namespace `amazon-cloudwatch`, sin permiso para publicar metricas (ver [Limitaciones del entorno AWS Academy Learner Lab](#limitaciones-del-entorno-aws-academy-learner-lab)) |
| Persistencia de la base | `emptyDir`: los datos no sobreviven al reinicio del pod |

El pipeline hace el despliegue completo sin intervencion manual: build de la
imagen, push a ECR, namespace, base de datos, Secret, manifiestos y
verificacion del rollout con `kubectl rollout status`.

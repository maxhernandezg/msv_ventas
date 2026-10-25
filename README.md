# Microservicio Venta — Springboot API REST

Microservicio **venta** (Spring Boot 3 / Java 17) del sistema de gestion de
Innovatech. Expone una API REST para registrar y consultar las compras que
luego originan un despacho, y se despliega en un cluster **Kubernetes (AWS EKS)**
mediante un pipeline **CI/CD** en GitHub Actions.

---

## Equipo

| Integrante | Usuario de GitHub | Rol en el encargo |
|------------|-------------------|-------------------|
| Maximiliano Hernandez Gallardo | [@maxhernandezg](https://github.com/maxhernandezg) | Configuracion del repositorio, pipeline de CI/CD y revision de PRs |
| Marcos del Canto Vargas | [@MarcosdelCanto](https://github.com/MarcosdelCanto) | Documentacion de convenciones, pruebas y revision de PRs |

Ambos integrantes figuran como *code owners* del repositorio
(`.github/CODEOWNERS`), por lo que GitHub solicita automaticamente su
revision en cada Pull Request.

Asignatura **DOY0101 — Ingenieria DevOps** · Evaluacion Parcial N°2 ·
Repositorio: `maxhernandezg/msv_ventas`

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
| **CI - venta** | `.github/workflows/ci.yml` | push a `main` y a `develop`, pull request a `main` y a `develop` | Compila con JDK 17, ejecuta las pruebas, analiza el codigo en SonarCloud con quality gate bloqueante, construye la imagen Docker y levanta el stack completo en un entorno simulado | Integracion continua |
| **CD - venta** | `.github/workflows/deploy-eks.yml` | push a `main` (merge de un PR) | Construye la imagen, la publica en Amazon ECR etiquetada con el SHA del commit y actualiza el Deployment en el cluster EKS | Entrega continua |

### Etapas del pipeline de integracion continua

`ci.yml` esta dividido en cuatro jobs encadenados con `needs`, de manera que
cada etapa solo arranca si la anterior termino en verde:

| Job | Que ejecuta | Depende de |
|-----|-------------|------------|
| `build-test` | Compila con JDK 17 y corre las pruebas automatizadas (JUnit 5 + Mockito) con `./mvnw -B verify`. JaCoCo instrumenta la ejecucion y genera el reporte de cobertura, y el detalle de Surefire se publica como artefacto del workflow | — |
| `analisis-seguridad` | Analisis estatico de codigo y seguridad en SonarCloud (`sonar:sonar` con `-Dsonar.qualitygate.wait=true`). El job espera el veredicto del quality gate y falla el pipeline si no se cumple: bugs, vulnerabilidades, code smells o cobertura bajo el umbral | `build-test` |
| `docker-build` | Construye la imagen con el `Dockerfile` multi-stage y la etiqueta con el SHA del commit. Solo valida que la imagen se arme; la publicacion ocurre en el CD | `build-test`, `analisis-seguridad` |
| `despliegue-simulado` | Clona el repositorio hermano `msv-despacho`, levanta el stack completo con `docker compose up -d --build` (PostgreSQL + venta + despacho) y comprueba con `curl` que los dos endpoints respondan. Al terminar baja el stack con `docker compose down -v` | `docker-build` |

El escaneo de dependencias lo cubre Dependabot (`.github/dependabot.yml`), que
revisa semanalmente las dependencias Maven y las acciones de GitHub Actions y
abre un Pull Request por cada actualizacion disponible. Cada uno de esos PR pasa
por el mismo pipeline antes de poder integrarse. Las actualizaciones de version
mayor estan excluidas (`ignore` con `version-update:semver-major`) porque
implican migraciones que rompen la compilacion y se evaluan por separado.

**La cadena de dependencias es la barrera.** Como `docker-build` declara
`needs: [build-test, analisis-seguridad]`, si una prueba falla o si SonarCloud
no supera el quality gate, el job que construye la imagen no se ejecuta, y el de
despliegue simulado tampoco porque depende de el. Y como el CD solo se dispara
con un push a `main`, al que unicamente se llega por Pull Request con el CI en
verde, un cambio que no pase el analisis de codigo y seguridad nunca llega a
producir una imagen publicable ni a tocar el cluster.

### Entrega continua

`deploy-eks.yml` se ejecuta al integrar en `main` y tiene un unico job,
`build-push-deploy`: configura las credenciales de AWS, hace login en Amazon
ECR, construye y publica la imagen con dos etiquetas (el SHA del commit y
`latest`), conecta `kubectl` al cluster EKS, aplica `k8s/venta.yaml`, fija en el
Deployment la imagen exacta de ese commit y espera el resultado del rolling
update con `kubectl rollout status`. Si el despliegue no converge en 180
segundos el job falla, de modo que un rollout roto queda visible en el pipeline.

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
| Rollout controlado | El Deployment usa `RollingUpdate` con `maxSurge: 0` y `maxUnavailable: 1`, y el pipeline espera el resultado con `kubectl rollout status --timeout=180s`. Si los pods nuevos no quedan listos, el job falla y el intento queda registrado |
| Reporte de pruebas publicado | `build-test` sube `target/surefire-reports/` con `actions/upload-artifact` y la condicion `if: always()`, por lo que el detalle de las pruebas queda descargable desde la ejecucion incluso cuando el job falla |
| Quality gate bloqueante | SonarCloud evalua cada ejecucion con `-Dsonar.qualitygate.wait=true`: el pipeline se detiene si el proyecto no cumple las condiciones del gate, y el historico de cada analisis queda en SonarCloud |
| Cobertura medida | JaCoCo genera el reporte en la fase `verify` y SonarCloud lo consume, por lo que la cobertura es una de las condiciones evaluadas y no un dato aparte |
| Revision por Pull Request | Ningun cambio entra a `develop` ni a `main` sin PR. `.github/CODEOWNERS` pide automaticamente la revision del otro integrante, el check del CI es parte del veredicto y los merge commit (`--no-ff`) dejan en el historial el punto exacto de integracion |
| Dependencias trazadas | Cada actualizacion llega como un PR de Dependabot, con su changelog y el resultado del pipeline, en lugar de un cambio de version suelto en el `pom.xml` |

---

## Declaracion de uso de Inteligencia Artificial

Conforme a las indicaciones de la evaluacion y a la politica institucional
(<https://bibliotecas.duoc.cl/ia>), se declara:

- **Herramienta utilizada:** Claude (Anthropic), asistente de codigo.
- **Uso dado:** apoyo en la redaccion y formato de la documentacion tecnica
  (este README y `CONTRIBUTING.md`), configuracion de los archivos YAML de
  GitHub Actions y revision de la estructura del repositorio.
- **Validacion:** el equipo reviso, ejecuto y verifico todo el contenido
  generado: los workflows fueron ejecutados en GitHub Actions y las pruebas
  corridas localmente antes de integrarse.
- **Sin apoyo de IA:** la eleccion del modelo de ramificacion, las
  justificaciones tecnicas y las reflexiones individuales de la seccion
  siguiente son elaboracion propia del equipo.

## Conclusiones y reflexiones individuales

<!-- Esta seccion debe ser redactada por cada integrante SIN apoyo de IA,
     segun lo exige la pauta de la evaluacion. Incluir aprendizaje y
     contribucion personal al proyecto. -->

**Maximiliano Hernandez Gallardo:**
_(completar)_

**Marcos del Canto Vargas:**
_(completar)_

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
| Analisis de codigo | SonarCloud (quality gate bloqueante) |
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
│   ├── postgres.yaml       # Namespace + PVC + Deployment + Service de la base
│   └── venta.yaml          # Deployment + Service + HPA
├── src/
│   ├── main/java/com/citt/ # controller, persistence (entity, repository,
│   │                       # services), exceptions y config
│   ├── main/resources/     # application.properties (PostgreSQL)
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

`docker-compose.yml` levanta los tres contenedores del sistema: PostgreSQL 16,
el microservicio `venta` (8080) y el microservicio `despacho` (8081). El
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
los datos persisten en el volumen nombrado `postgres_data`.

```bash
docker compose ps             # estado de los tres servicios
docker compose logs -f venta
docker compose down           # agregar -v para borrar tambien el volumen de datos
```

Endpoints: `GET http://localhost:8080/api/v1/ventas` y
`GET http://localhost:8081/api/v1/despachos`.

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
la contrasena de la base, que se crea a mano una sola vez:

```bash
aws eks update-kubeconfig --region us-east-1 --name innovatech-eks

# Namespace, PVC, Deployment y Service de PostgreSQL
kubectl apply -f k8s/postgres.yaml

# Secret con la clave de la base: no se versiona, se crea una sola vez
kubectl create secret generic db-credentials \
  --from-literal=password=<clave> -n innovatech

# Microservicio venta: Deployment + Service + HPA
kubectl apply -f k8s/venta.yaml
kubectl rollout status deployment/venta -n innovatech
```

`k8s/postgres.yaml` crea el namespace `innovatech`, un `PersistentVolumeClaim`
de 5Gi para que los datos sobrevivan al reinicio del pod, el `Deployment` de
`postgres:16` y un `Service` de tipo ClusterIP llamado `postgres`. Ese nombre es
el que resuelven los dos microservicios: sus Deployment traen
`DB_ENDPOINT: "postgres"`, asi que no hay ninguna IP que configurar. El pod de
la base queda en espera hasta que exista el Secret `db-credentials`; una vez
creado, kubelet lo toma y el pod arranca. Cada Deployment lee la clave de
ese mismo Secret con `secretKeyRef`, por lo que ninguna credencial queda en el
repositorio.

El microservicio queda expuesto como `venta-service:8080` (ClusterIP) y es
consumido por el frontend a traves del DNS interno del cluster. El HPA lo escala
entre 2 y 3 replicas segun el uso de CPU.

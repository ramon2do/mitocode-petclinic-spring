# Spring Petclinic REST — Trabajo final DevSecOps

Este repositorio contiene el microservicio Spring Boot Petclinic REST y el
`Jenkinsfile` para la parte **microservicio** de la evaluación. Maven genera un
FAT JAR ejecutable y Jenkins construye y publica su imagen en Docker Hub.

## 1. Qué hace el pipeline

El pipeline de [`Jenkinsfile`](./Jenkinsfile) ejecuta, en este orden:

1. **Build:** compila el proyecto con Maven y Java 21.
2. **Testing:** ejecuta las pruebas JUnit y publica los resultados de Surefire
   en Jenkins.
3. **Coverage:** genera y archiva los reportes Jacoco.
4. **SonarQube:** analiza el código y envía la cobertura.
5. **Quality Gate:** detiene el pipeline si SonarQube rechaza la calidad.
6. **Package:** genera y archiva el FAT JAR ejecutable.
7. **DockerHub:** construye la imagen usando el `Dockerfile` y publica las
   etiquetas `<USUARIO_DOCKERHUB>/<artifactId del pom.xml>:<version del pom.xml>`
   y `:latest`.

## 2. Requisitos

- Un repositorio GitHub **público** para este proyecto.
- Jenkins con Docker instalado en el host y acceso del usuario Jenkins a
  `/var/run/docker.sock`.
- Los agentes Jenkins deben poder descargar
  `maven:3.9.16-eclipse-temurin-21` y `docker:29.8.0-cli`.
- Una cuenta Docker Hub y un token de acceso.
- SonarQube accesible desde Jenkins.
- Plugins Jenkins: Pipeline, Docker Pipeline, SonarQube Scanner, JUnit,
  Coverage, Credentials Binding y Workspace Cleanup.

La infraestructura para Jenkins, Docker y SonarQube se aprovisiona por separado
con el proyecto `terraform-aws-devops-tools` (carpeta hermana en el workspace
de trabajo). No copies ese proyecto dentro de este repositorio público.

### Instancia AWS y capacidad

El despliegue de Jenkins y los servicios DevSecOps para estas pruebas se
ejecutó en una EC2 Ubuntu 24.04 `m7i-flex.2xlarge`, con 8 vCPU, 32 GiB de RAM y
un volumen raíz EBS gp3 de 40 GiB. Se eligió por su capacidad generalista y el
equilibrio entre CPU, memoria y almacenamiento: los 8 vCPU permiten ejecutar
los agentes y stages de build y test, mientras que los 32 GiB ofrecen margen
para los procesos Java de Jenkins, SonarQube y Artifactory, además de Docker.

El log de Jenkins/Sonar de esta ejecución reporta 8 procesadores disponibles y
31 552 MB de memoria visible para el sistema, consistente con una instancia de
32 GiB. Es una comprobación de recursos detectados, no un benchmark de
rendimiento: no se midieron throughput, latencia ni carga máxima.

En Ubuntu, toma una referencia rápida antes y durante el pipeline:

```bash
nproc
free -h
df -h /
vmstat 1 5
docker stats --no-stream
sudo journalctl -k --since "1 hour ago" | grep -Ei 'oom|out of memory|killed process'
```

## 3. Configurar credenciales e integraciones en Jenkins

### 3.1 GitHub para el escaneo del repositorio

El repositorio es público y Jenkins puede clonarlo sin credenciales. Para que
el escaneo Multibranch no consuma la cuota anónima de GitHub, crea un
fine-grained token en **GitHub > Settings > Developer settings > Personal
access tokens**:

1. Limita **Repository access** a este repositorio (y al Petstore si vas a
   reutilizar el token para ambos).
2. En **Repository permissions**, pulsa **Add permissions**, busca **Contents**
   y selecciona **Read-only**. **Metadata: Read-only** es obligatorio y GitHub
   normalmente lo agrega automaticamente; si aparece, dejalo en solo lectura.
   Si Jenkins debe publicar el estado del build en GitHub, agrega tambien
   **Commit statuses: Read and write**. Sin ese permiso el pipeline puede
   ejecutarse, pero Jenkins registra un 403 al actualizar el estado del commit.
   No agregues otros permisos de escritura ni de Actions.
3. Genera el token y cópialo; GitHub no vuelve a mostrarlo.

En Jenkins abre **Manage Jenkins > Credentials > System > Global credentials
(unrestricted) > Add Credentials** y crea:

    Kind: Username with password
    Scope: Global
    Username: tu usuario de GitHub
    Password: fine-grained token
    ID: github-readonly

Al configurar el job, selecciona `github-readonly` en **Branch Sources >
GitHub > Credentials**. Para un repositorio público, el token no es obligatorio
para clonar, pero evita el límite anónimo de API.

### 3.2 SonarQube

1.  En SonarQube, abre el menú de usuario > **My Account > Security**, genera un
    token de usuario con permiso para analizar el proyecto y cópialo.
2.  En Jenkins, crea una credencial global **Secret text**:

    Secret: token de SonarQube
    ID: sonarqube-token

3.  Abre **Manage Jenkins > System > SonarQube installations** y crea/edita:

        Name: sonarqube
        Server URL: http://<IP_PUBLICA>:9000
        Server authentication token: selecciona sonarqube-token

    Guarda. El nombre `sonarqube` debe coincidir exactamente con el
    `withSonarQubeEnv('sonarqube')` del Jenkinsfile.

4.  En SonarQube, abre **Administration > Configuration > Webhooks** y crea:

        http://<IP_PUBLICA>:8080/sonarqube-webhook/

    Este webhook permite que el stage Quality Gate notifique el resultado a
    Jenkins. El proyecto utiliza la clave
    `org.springframework.samples:spring-petclinic-rest`; el token debe poder
    analizarlo o crearlo.

### 3.3 Docker Hub

1.  En Docker Hub abre **My Hub > Repositories > Create repository**. Crea un
    repositorio **Public** cuyo nombre coincida con el `artifactId` actual del
    POM: `spring-petclinic-rest`. Si cambias el `artifactId`, crea también el
    repositorio con el nuevo nombre antes de ejecutar el pipeline.
2.  Abre **Account Settings > Personal access tokens > Generate new token**.
    Pon un nombre, por ejemplo `jenkins-petclinic`, elige una expiración y el
    permiso mínimo **Read & Write**. Copia el token generado; no uses tu
    contraseña personal.
3.  En Jenkins crea una credencial global **Username with password**:

        Username: tu usuario Docker Hub
        Password: Personal access token de Docker Hub
        ID: dockerhub-credentials

    Pulsa **Create**. El Jenkinsfile espera exactamente el ID
    `dockerhub-credentials`. No pongas este token en el Dockerfile, Jenkinsfile
    ni repositorio.

El pipeline toma el nombre de usuario de esa credencial para etiquetar la
imagen. No pongas las credenciales en el `Jenkinsfile`, en el `Dockerfile` ni en
el repositorio.

## 4. Publicar el repositorio y crear el job

Crea un repositorio GitHub público vacío llamado
`mitocode-petclinic-spring`. Desde esta carpeta, ejecuta:

```bash
git init
git add .
git commit -m "Preparar pipeline DevSecOps de Spring Petclinic"
git branch -M main
git remote add origin https://github.com/<USUARIO>/mitocode-petclinic-spring.git
git push -u origin main
```

En Jenkins, crea un **New Item > Multibranch Pipeline**. En **Branch Sources >
Add source > GitHub**, configura el propietario y el repositorio, selecciona
`github-readonly` en **Credentials** y guarda. En **Build Configuration** usa
`by Jenkinsfile` y deja `Jenkinsfile` como **Script Path**. Ejecuta
**Scan Multibranch Pipeline Now** y luego el branch job `main`.

Verifica que los plugins Pipeline, GitHub Branch Source, SonarQube Scanner,
JUnit, Coverage, Credentials Binding, Docker Pipeline y Workspace Cleanup
estén instalados. El usuario del servicio Jenkins debe poder ejecutar Docker en
el host.

## 5. Ejecutar y comprobar

Ejecuta el job en Jenkins y verifica:

- JUnit publica los resultados de `target/surefire-reports/`.
- Jacoco genera `target/site/jacoco/jacoco.xml`.
- SonarQube recibe el análisis y el Quality Gate pasa.
- Se archiva el FAT JAR en `target/<artifactId>-<version>.jar`, obtenido del POM.
- Docker Hub contiene las etiquetas de versión y `latest`.

Para probar la compilación, pruebas y cobertura localmente:

```bash
./mvnw clean verify
```

Para construir y ejecutar la imagen localmente:

```bash
docker build -t spring-petclinic-rest:local .
docker run --rm -p 9966:9966 spring-petclinic-rest:local
```

Para probar la imagen publicada en Docker Hub (Docker la descarga
si aún no está local):

```bash
docker run --rm -p 9966:9966 ramon2do/spring-petclinic-rest:latest
```

Con el contenedor en ejecución, abre Swagger UI en
`http://localhost:9966/petclinic/swagger-ui/index.html`. Pulsa `Ctrl+C` para
detener y eliminar el contenedor.

La API estará disponible en `http://localhost:9966/petclinic/`; su estado se
puede consultar en
`http://localhost:9966/petclinic/actuator/health`.

### Resultados de las pruebas rápidas

El 19-12-2026, `mvn -B -ntp clean verify` pasó con la misma imagen Maven/Java 21
del pipeline: 237 pruebas, 0 fallos, y generó el FAT JAR. También se inició la
imagen Docker Hub `ramon2do/spring-petclinic-rest:4.0.2`; el endpoint
`/petclinic/actuator/health` respondió con estado `UP`. Son comprobaciones
funcionales y de disponibilidad, no una prueba de carga ni una medición de
rendimiento de la EC2.

## 6. Entrega de la evaluación

Envía la URL pública de este repositorio junto con la del Petstore monolítico a
`devops@mitocodenetwork.com` cuando ambos pipelines hayan terminado
correctamente.

## 7. Créditos

La aplicación base está basada en
[Spring Petclinic REST](https://github.com/spring-petclinic/spring-petclinic-rest).
Se conservan [`LICENSE.txt`](./LICENSE.txt) (Apache License 2.0) y
[`terms.txt`](./terms.txt), incluidos con el proyecto fuente.

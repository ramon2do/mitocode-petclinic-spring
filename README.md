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

## 3. Configurar credenciales e integraciones en Jenkins

### 3.1 SonarQube

1. En **Manage Jenkins > System**, registra el servidor SonarQube con el nombre
   exacto `sonarqube`.
2. Crea un token en SonarQube, guárdalo como **Secret text** y selecciónalo en
   la configuración del servidor de Jenkins.
3. Confirma que la dirección del servidor es accesible desde Jenkins (por
   ejemplo, `http://<IP_PUBLICA>:9000`).
4. Asegúrate de que el token tenga permiso para crear/analizar el proyecto
   `org.springframework.samples:spring-petclinic-rest`.

### 3.2 Docker Hub

1. Crea un token de acceso en Docker Hub.
2. En Jenkins, crea una credencial **Username with password** con el ID exacto
   `dockerhub-credentials`.
3. Usa tu nombre de usuario de Docker Hub como usuario y el token (no tu
   contraseña personal) como contraseña.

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

En Jenkins, crea un **Multibranch Pipeline** (recomendado) o un Pipeline que
apunte al repositorio. Jenkins debe leer el `Jenkinsfile` de la raíz. El usuario
del servicio Jenkins debe poder ejecutar Docker en el host.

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

La API estará disponible en `http://localhost:9966/petclinic/`; su estado se
puede consultar en
`http://localhost:9966/petclinic/actuator/health`.

## 6. Entrega de la evaluación

Envía la URL pública de este repositorio junto con la del Petstore monolítico a
`devops@mitocodenetwork.com` cuando ambos pipelines hayan terminado
correctamente.

## 7. Créditos

La aplicación base está basada en
[Spring Petclinic REST](https://github.com/spring-petclinic/spring-petclinic-rest).
Se conservan [`LICENSE.txt`](./LICENSE.txt) (Apache License 2.0) y
[`terms.txt`](./terms.txt), incluidos con el proyecto fuente.

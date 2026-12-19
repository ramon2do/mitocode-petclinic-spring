FROM eclipse-temurin:21-alpine
# FROM amazoncorretto:21-alpine
ARG APP_JAR=target/spring-petclinic-rest-*.jar
WORKDIR /workspace
COPY ${APP_JAR} app.jar
EXPOSE 9966
ENTRYPOINT [ "java", "-jar", "/workspace/app.jar" ]
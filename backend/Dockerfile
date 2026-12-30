# Le JAR est construit par Maven (stage Package) : on livre exactement
# l'artefact qui a passé les tests et le Quality Gate.
FROM eclipse-temurin:21-jre-alpine
WORKDIR /app
COPY target/backend-1.0.0.jar app.jar
EXPOSE 8080
ENTRYPOINT ["java", "-jar", "app.jar"]

# Le JAR est construit par Maven (stage Package) : on livre exactement
# l'artefact qui a passé les tests et le Quality Gate.

# Étape 1 : découper le JAR en couches (librairies / code)
FROM eclipse-temurin:21-jre-alpine AS extract
WORKDIR /build
COPY target/backend-1.0.0.jar app.jar
RUN java -Djarmode=tools -jar app.jar extract --layers --destination extracted

# Étape 2 : les librairies changent rarement, leur couche reste en cache
# et n'est pas renvoyée à Docker Hub à chaque build
FROM eclipse-temurin:21-jre-alpine
WORKDIR /app
COPY --from=extract /build/extracted/dependencies/ ./
COPY --from=extract /build/extracted/spring-boot-loader/ ./
COPY --from=extract /build/extracted/snapshot-dependencies/ ./
COPY --from=extract /build/extracted/application/ ./
EXPOSE 8080
ENTRYPOINT ["java", "-jar", "app.jar"]

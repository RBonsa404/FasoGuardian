# Image du serveur FasoGuardian : construction Maven puis exécution sur un JRE 21 sans privilèges.
FROM eclipse-temurin:21-jdk AS construction
WORKDIR /source
COPY .mvn .mvn
COPY mvnw pom.xml ./
RUN sed -i 's/\r$//' mvnw && chmod +x mvnw && ./mvnw -B -q dependency:go-offline
COPY src src
RUN ./mvnw -B -q package -DskipTests

FROM eclipse-temurin:21-jre-alpine
RUN addgroup -S fasoguardian && adduser -S fasoguardian -G fasoguardian
USER fasoguardian
WORKDIR /application
COPY --from=construction /source/target/fasoguardian-backend-*.jar serveur.jar
EXPOSE 8080
# Réglages par défaut pour un petit conteneur (Render gratuit : 512 Mo, 0,1 processeur) : ramasse-miettes série,
# piles réduites, compilation C1 seule (démarrage plus rapide), arrêt franc si la mémoire manque. JAVA_OPTS les
# remplace entièrement si besoin.
ENV JAVA_OPTS="-XX:MaxRAMPercentage=70 -XX:+UseSerialGC -Xss512k -XX:TieredStopAtLevel=1 -XX:+ExitOnOutOfMemoryError"
ENTRYPOINT ["sh", "-c", "exec java $JAVA_OPTS -jar serveur.jar"]

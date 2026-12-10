FROM maven:3.9-eclipse-temurin-21 AS build
WORKDIR /build
COPY pom.xml .
COPY src ./src
# Run the full suite separately (integration tests need Docker).
RUN mvn -B -DskipTests package && \
    find target -maxdepth 1 -type f -name '*.jar' ! -name '*-sources.jar' ! -name '*-javadoc.jar' | sort > /tmp/jars && \
    test "$(wc -l < /tmp/jars)" -eq 1 && cp "$(cat /tmp/jars)" /app.jar
FROM eclipse-temurin:21-jre
WORKDIR /app
COPY --from=build /app.jar /app/app.jar
USER 10001:10001
EXPOSE 8082
ENTRYPOINT ["java","-jar","/app/app.jar"]

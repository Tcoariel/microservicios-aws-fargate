FROM maven:3.9-eclipse-temurin-17 AS build
WORKDIR /app
COPY pom.xml .
RUN mvn dependency:go-offline -q
COPY src ./src
RUN mvn package -q -DskipTests

FROM eclipse-temurin:17-jre
WORKDIR /app
COPY --from=build /app/target/auth-api.jar .
RUN mkdir -p /data
EXPOSE 8001
CMD ["java", "-jar", "auth-api.jar"]

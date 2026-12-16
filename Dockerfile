FROM eclipse-temurin:18-jdk AS build
WORKDIR /app
COPY . /app
RUN ./gradlew --no-daemon clean bootJar


FROM eclipse-temurin:18-jre
WORKDIR /app
COPY --from=build /app/build/libs/*.jar app.jar
EXPOSE 8080
ENTRYPOINT ["java", "-jar", "app.jar"]

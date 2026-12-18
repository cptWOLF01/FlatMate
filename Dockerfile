FROM eclipse-temurin:21-jre
COPY server/target/roomsync-1.jar /app.jar
COPY mobile/build/web/ /web/
USER 10001
ENTRYPOINT ["java","-jar","/app.jar","--spring.web.resources.static-locations=file:/web/"]

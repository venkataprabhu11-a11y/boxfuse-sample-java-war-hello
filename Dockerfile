
FROM tomcat:9.0-jdk17-temurin

# Remove Tomcat's default application
RUN rm -rf /usr/local/tomcat/webapps/*

# Deploy your WAR as the root application
COPY target/hello-1.0.war /usr/local/tomcat/webapps/ROOT.war

EXPOSE 8080

CMD ["catalina.sh", "run"]

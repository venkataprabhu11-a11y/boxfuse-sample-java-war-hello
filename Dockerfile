cd /var/lib/jenkins/workspace/Sample

sudo tee Dockerfile > /dev/null <<'EOF'
FROM tomcat:9.0-jdk17-temurin

RUN rm -rf /usr/local/tomcat/webapps/*

COPY target/hello-1.0.war /usr/local/tomcat/webapps/ROOT.war

EXPOSE 8080

CMD ["catalina.sh", "run"]
EOF

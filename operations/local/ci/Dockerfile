FROM jenkins/jenkins:lts-jdk21 AS controller
FROM python:3.12-slim
RUN apt-get update && apt-get install -y --no-install-recommends git ca-certificates \
    && rm -rf /var/lib/apt/lists/*
COPY --from=controller /opt/java/openjdk /opt/java/openjdk
ENV PATH="/opt/java/openjdk/bin:$PATH" PYTHONDONTWRITEBYTECODE=1 HOME=/home/agent
COPY web/frontend/requirements.txt /deps/frontend.txt
COPY apis/backend-api/requirements.txt /deps/backend.txt
COPY services/payment-service/requirements.txt /deps/payment.txt
RUN pip install --no-cache-dir -r /deps/frontend.txt -r /deps/backend.txt -r /deps/payment.txt pytest==9.1.1 \
    && mkdir -p /home/agent && chown 1000:1000 /home/agent
WORKDIR /home/agent
USER 1000:1000
ENTRYPOINT ["sh","-ec","until [ -s agent.jar.ready ]; do sleep 1; done; exec java -Xmx192m -jar agent.jar -url http://jenkins:8080/ -name enterprise-lab -webSocket -secret @/home/agent/secret -workDir /home/agent"]

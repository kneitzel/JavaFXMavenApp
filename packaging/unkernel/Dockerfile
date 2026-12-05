FROM eclipse-temurin:25.0.5.1_2-jdk@sha256:5eefc99cae3973ab99cdce89269d1372963fb8a666091d55eac0acf29915edce AS jdk
FROM debian:13-slim@sha256:8aa5a7bf5a1955bddbe7d74fcdd0b91ab30e74362a8b73af672b0481b35b44a0

RUN apt-get update && apt-get install -y --no-install-recommends \
        binutils ca-certificates curl erofs-utils unzip && \
    rm -rf /var/lib/apt/lists/*

COPY --from=jdk /opt/java/openjdk /opt/java/openjdk
ENV JAVA_HOME=/opt/java/openjdk
ENV PATH="/opt/java/openjdk/bin:${PATH}"
WORKDIR /workspace

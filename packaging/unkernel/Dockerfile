FROM eclipse-temurin:25.0.5.1_2-jdk@sha256:5eefc99cae3973ab99cdce89269d1372963fb8a666091d55eac0acf29915edce AS jdk
FROM debian:13-slim@sha256:8aa5a7bf5a1955bddbe7d74fcdd0b91ab30e74362a8b73af672b0481b35b44a0 AS builder

RUN apt-get update && apt-get install -y --no-install-recommends \
        binutils ca-certificates curl erofs-utils unzip && \
    rm -rf /var/lib/apt/lists/*

COPY --from=jdk /opt/java/openjdk /opt/java/openjdk
ENV JAVA_HOME=/opt/java/openjdk
ENV PATH="/opt/java/openjdk/bin:${PATH}"
WORKDIR /workspace

FROM builder AS aot-builder
RUN apt-get update && apt-get install -y --no-install-recommends \
        fonts-dejavu-core libgtk-3-0t64 libxtst6 xdotool xvfb && \
    rm -rf /var/lib/apt/lists/*

FROM aot-builder AS native-builder
RUN apt-get update && apt-get install -y --no-install-recommends \
        build-essential libgl1-mesa-dev libgtk-3-dev libxtst-dev zlib1g-dev && \
    rm -rf /var/lib/apt/lists/*

ENV GRAALVM_HOME=/opt/graalvm
RUN curl --fail --location --silent --show-error --retry 3 -o /tmp/graalvm.tar.gz \
        https://github.com/graalvm/graalvm-ce-builds/releases/download/graal-25.6.5.1/graalvm-community-jdk-25i6-25.0.5.1_linux-aarch64_bin.tar.gz && \
    printf '%s  %s\n' d8e6edf0009bb5d70c6a670eb030d36aa804795427306434c0f7f63c01435307 /tmp/graalvm.tar.gz | sha256sum --check && \
    mkdir "$GRAALVM_HOME" && tar -xf /tmp/graalvm.tar.gz --strip-components=1 -C "$GRAALVM_HOME" && \
    rm /tmp/graalvm.tar.gz

FROM builder AS default-builder

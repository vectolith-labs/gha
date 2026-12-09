FROM ubuntu:26.04

ARG RUNNER_VERSION=2.338.2
ARG RUNNER_ARCH=x64

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y --no-install-recommends \
      ca-certificates curl git jq tar gzip unzip sudo \
      build-essential cmake ninja-build pkg-config \
      python3 python3-venv python3-pip \
      libssl-dev zlib1g-dev \
    && rm -rf /var/lib/apt/lists/*

RUN useradd -m -d /home/runner runner \
    && echo "runner ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/runner \
    && chmod 0440 /etc/sudoers.d/runner

WORKDIR /home/runner/actions-runner
RUN curl -fsSL -o runner.tar.gz \
      "https://github.com/actions/runner/releases/download/v${RUNNER_VERSION}/actions-runner-linux-${RUNNER_ARCH}-${RUNNER_VERSION}.tar.gz" \
    && tar -xzf runner.tar.gz \
    && rm runner.tar.gz \
    && ./bin/installdependencies.sh \
    && chown -R runner:runner /home/runner

COPY start.sh /usr/local/bin/start-runner
RUN chmod +x /usr/local/bin/start-runner

USER runner
ENTRYPOINT ["/usr/local/bin/start-runner"]

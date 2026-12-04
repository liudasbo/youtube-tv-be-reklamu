# Orchestration container for local builds on macOS (Docker Desktop, Apple Silicon).
#
# The upstream build scripts expect a Linux host: GNU sed/tar, a case-sensitive
# filesystem and host paths they can hand to `docker run -v`. This image is that
# host. It talks to the Docker daemon through the mounted socket and keeps all
# heavy build trees inside a Docker volume (see lt/build-engine.sh).
FROM --platform=linux/amd64 docker:29-cli AS dockercli

FROM --platform=linux/amd64 node:22-bookworm

RUN apt-get update -qq \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends \
      binutils ca-certificates cmake curl file findutils git gzip jq make \
      ninja-build patch perl python3 rsync sed xz-utils \
 && rm -rf /var/lib/apt/lists/*

# Static Docker CLI plus the compose and buildx plugins.
COPY --from=dockercli /usr/local/bin/docker /usr/local/bin/docker
COPY --from=dockercli /usr/local/libexec/docker/cli-plugins /usr/local/libexec/docker/cli-plugins

# Fail early if the emulated toolchain is unhealthy on this machine.
RUN docker --version && docker compose version && docker buildx version \
 && node -e "let s=0;for(let i=0;i<5e7;i++)s+=i%7;console.log(process.arch,process.version,s)"

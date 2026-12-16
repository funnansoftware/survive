ARG RUNTIME=linux
FROM public.ecr.aws/docker/library/debian:bookworm-slim AS linux-base
FROM registry.gitlab.steamos.cloud/steamrt/steamrt4/sdk:4.0.20260928.262390@sha256:0c056268506cc0152b6dad5756a52075ee1a3e86845d35d9c7acecb9971842e1 AS steam-base

FROM ${RUNTIME}-base AS devcontainer
ARG RUNTIME
USER root
RUN apt-get update && apt-get install -y --no-install-recommends \
        bash ca-certificates curl git libfontconfig1 libgl1 libstdc++6 \
        libx11-6 libxkbcommon0 openssh-client python3 tar unzip \
    && rm -rf /var/lib/apt/lists/* \
    && if ! id container >/dev/null 2>&1; then useradd --create-home --shell /bin/bash container; fi

# The shared Linux image also exports web. Steam packages all three desktop
# clients and uses the same Linux binary for the dedicated server.
COPY .github/actions/setup-godot/ /tmp/setup-godot/
RUN if [ "$RUNTIME" = linux ]; then set -- linux web; else set -- steam; fi \
    && python3 /tmp/setup-godot/install.py --target "$@" --bin-dir /usr/local/bin --template-dir /opt/godot/templates \
    && rm -rf /tmp/setup-godot \
    && mkdir -p /root/.local/share/godot \
    && ln -s /opt/godot/templates /root/.local/share/godot/export_templates \
    && godot --version

USER container
RUN mkdir -p ~/.local/share/godot \
    && ln -s /opt/godot/templates ~/.local/share/godot/export_templates

# CI runs as root on the runner's bind mount. VS Code uses the remoteUser below.
USER root

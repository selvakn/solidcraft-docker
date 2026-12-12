# SolidCraft desktop + CLI on a VNC desktop (TigerVNC + noVNC + openbox).
FROM debian:trixie-slim

ARG SOLIDCRAFT_VERSION=0.53.0
ARG UID=1000
ARG GID=1000
ARG TARGETARCH

ENV DEBIAN_FRONTEND=noninteractive \
    LANG=C.UTF-8 \
    DISPLAY=:1

RUN apt-get update && apt-get install -y --no-install-recommends \
        ca-certificates curl \
        tigervnc-standalone-server tigervnc-tools \
        openbox python3-xdg xterm dbus-x11 x11-xserver-utils x11-apps netpbm \
        novnc websockify \
        supervisor procps iproute2 \
        mesa-vulkan-drivers libgl1-mesa-dri libegl-mesa0 libvulkan1 vulkan-tools \
        fonts-dejavu-core fonts-noto-core \
    && rm -rf /var/lib/apt/lists/*

# Install SolidCraft from the GitHub release .deb (it includes solidcraft-cli),
# verified against the release SHA256SUMS.txt.
RUN set -eux; \
    case "${TARGETARCH:-amd64}" in \
        amd64) ARCH=x86_64 ;; \
        arm64) ARCH=aarch64 ;; \
        *) echo "unsupported arch: ${TARGETARCH}" >&2; exit 1 ;; \
    esac; \
    BASE="https://github.com/tangency-labs/solidcraft/releases/download/v${SOLIDCRAFT_VERSION}"; \
    DEB="solidcraft-${SOLIDCRAFT_VERSION}-linux-${ARCH}.deb"; \
    cd /tmp; \
    curl -fsSLO "${BASE}/SHA256SUMS.txt"; \
    curl -fsSLO "${BASE}/${DEB}"; \
    grep " ${DEB}\$" SHA256SUMS.txt | sha256sum -c -; \
    apt-get update; \
    apt-get install -y --no-install-recommends "./${DEB}"; \
    rm -rf /tmp/* /var/lib/apt/lists/*; \
    solidcraft-cli --version || true

# Non-root user matching the host UID/GID so files in ./data are owned by you.
RUN set -eux; \
    if getent group "${GID}" >/dev/null; then groupmod -n cad "$(getent group "${GID}" | cut -d: -f1)"; else groupadd -g "${GID}" cad; fi; \
    if getent passwd "${UID}" >/dev/null; then userdel -r "$(getent passwd "${UID}" | cut -d: -f1)" || true; fi; \
    useradd -m -u "${UID}" -g "${GID}" -s /bin/bash cad; \
    usermod -aG video cad; \
    mkdir -p /home/cad/designs /home/cad/.config/solidcraft /home/cad/.vnc; \
    chown -R cad:cad /home/cad

COPY docker/supervisord.conf /etc/supervisor/conf.d/solidcraft.conf
COPY docker/entrypoint.sh /usr/local/bin/entrypoint.sh
COPY docker/openbox-autostart /home/cad/.config/openbox/autostart
RUN chmod +x /usr/local/bin/entrypoint.sh && chown -R cad:cad /home/cad/.config/openbox \
    && ln -sf vnc.html /usr/share/novnc/index.html \
    && sed -i 's#</applications>#<application class="*" type="normal"><decor>no</decor><maximized>yes</maximized></application></applications>#' /etc/xdg/openbox/rc.xml

WORKDIR /home/cad/designs
EXPOSE 5900 6080
ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]

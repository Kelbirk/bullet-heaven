FROM ubuntu:24.04

# Stable:  GODOT_REPO=godot         GODOT_TAG=4.7.2-stable
# 4.8 RC:  GODOT_REPO=godot-builds  GODOT_TAG=4.8-rc1
ARG GODOT_REPO=godot
ARG GODOT_TAG=4.7.2-stable

RUN apt-get update && apt-get install -y --no-install-recommends \
    wget unzip ca-certificates git nodejs npm xvfb imagemagick \
    libgl1 libxcursor1 libxinerama1 libxi6 libxrandr2 libfontconfig1 libasound2t64 \
 && rm -rf /var/lib/apt/lists/*

RUN wget -q https://github.com/godotengine/${GODOT_REPO}/releases/download/${GODOT_TAG}/Godot_v${GODOT_TAG}_linux.x86_64.zip -O /tmp/godot.zip \
 && unzip /tmp/godot.zip -d /tmp/godot \
 && mv /tmp/godot/Godot_v*_linux.x86_64 /usr/local/bin/godot \
 && chmod +x /usr/local/bin/godot \
 && rm -rf /tmp/godot /tmp/godot.zip

RUN npm install -g @anthropic-ai/claude-code

RUN userdel -r ubuntu \
 && useradd -m -u 1000 -s /bin/bash dev \
 && mkdir -p /home/dev/.claude && chown -R dev:dev /home/dev
USER dev
WORKDIR /workspaces/bullet-heaven
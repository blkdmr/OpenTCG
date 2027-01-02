# Builds the match server from this project. Run it from the root of the repository:
#   docker build -f server/Dockerfile -t opentcg-server .
FROM docker.io/library/debian:bookworm-slim AS build
RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates python3 libfontconfig1 \
    && rm -rf /var/lib/apt/lists/*
WORKDIR /opentcg
# The engine is a separate layer, so a change to the game does not download it again.
COPY scripts/setup-godot.py scripts/setup-godot.py
RUN python3 scripts/setup-godot.py --version 4.7.2 --cache /godot && rm -f /godot/*.tpz /godot/*.zip
COPY . .
RUN godot=/godot/4.7.2/bin/godot \
    && mkdir -p build/server \
    && "$godot" --headless --path . --import \
    && "$godot" --headless --path . --export-release Server build/server/opentcg-server.x86_64 \
    && test -s build/server/opentcg-server.x86_64

FROM docker.io/library/debian:bookworm-slim
RUN useradd --create-home --uid 10001 opentcg
COPY --from=build /opentcg/build/server/opentcg-server.x86_64 /usr/local/bin/opentcg-server
USER opentcg
EXPOSE 7777
CMD ["opentcg-server", "--headless"]

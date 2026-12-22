# Multi-stage production Dockerfile for Mess-Meter Backend + Admin Dashboard
FROM dart:stable AS build

WORKDIR /app
COPY mess_meter_server/pubspec.* ./
RUN dart pub get

COPY mess_meter_server/ ./
COPY mess_meter_flutter/assets/icon/app_icon.png ./web/logo.png

RUN dart compile exe bin/server.dart -o bin/server

FROM debian:bookworm-slim
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates && rm -rf /var/lib/apt/lists/*

WORKDIR /app
COPY --from=build /app/bin/server /app/bin/server
COPY --from=build /app/web /app/web

ENV PORT=8080
ENV HOST=0.0.0.0
ENV DATA_FILE=/app/data/mess_meter_store.json
ENV DEMO_MODE=true

EXPOSE 8080
VOLUME ["/app/data"]
CMD ["/app/bin/server"]

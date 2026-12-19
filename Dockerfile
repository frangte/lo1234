FROM node:22-alpine AS web
WORKDIR /app
COPY shared/ shared/
COPY web/package*.json web/
RUN cd web && npm ci
COPY web/ web/
RUN cd web && npm run build

FROM golang:1.22-alpine AS api
WORKDIR /src
COPY backend/ .
RUN CGO_ENABLED=0 go build -o /alo1234 ./cmd/server

FROM alpine:3.20
COPY --from=api /alo1234 /alo1234
COPY --from=web /app/web/dist /web
ENV STATIC_DIR=/web DATA_DIR=/data ADDR=:8080
VOLUME /data
EXPOSE 8080
CMD ["/alo1234"]

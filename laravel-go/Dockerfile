# Stage 1: Build Frontend Assets (Vite / Inertia)
FROM node:22-alpine AS assets
WORKDIR /app
COPY package*.json ./
RUN npm ci
COPY . .
RUN npm run build

# Stage 2: Build the Go Binary
FROM golang:1.27-alpine AS builder
WORKDIR /app
COPY go.mod go.sum ./
RUN go mod download
COPY . .
# Copy compiled frontend assets from Stage 1
COPY --from=assets /app/public/build ./public/build

# Compile static binary (set CGO_ENABLED=1 if using SQLite/C dependencies)
RUN CGO_ENABLED=0 GOOS=linux go build -trimpath -ldflags="-s -w" -o app .

# Stage 3: Minimal Runtime Image
FROM alpine:3.21
WORKDIR /app

# Install ca-certificates for outbound HTTPS requests and tzdata for scheduling
RUN apk --no-cache add ca-certificates tzdata

# Copy binary and required runtime directories
COPY --from=builder /app/app .
COPY --from=builder /app/public ./public

# Laravel Go listens on PORT and exposes /up for health checks
ENV PORT=8080
ENV APP_ENV=production
ENV APP_DEBUG=false

EXPOSE 8080

HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD wget --no-verbose --tries=1 --spider http://localhost:8080/up || exit 1

CMD ["./app"]

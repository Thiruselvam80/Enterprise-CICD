# syntax=docker/dockerfile:1.7

# This stage builds Python dependency wheels once, improving layer caching and
# keeping build-time artifacts out of the final runtime image.
FROM python:3.12-alpine@sha256:3ed2b2d6f92e4b4fce1ae0ea0e6759f05799626387ec288962e947565ab7d3dc AS builder

# Cache downloads only in BuildKit, not in an image layer.
ENV PIP_DISABLE_PIP_VERSION_CHECK=1 PIP_TIMEOUT=90 PIP_RETRIES=6

# A dedicated build directory keeps dependency build context isolated from the
# final application runtime directory.
WORKDIR /build

# Copy requirements before application code so Docker can reuse the dependency
# layer when only source files change.
COPY requirements.txt .

# Build the pinned dependencies for an offline install in the final stage.
RUN --mount=type=cache,target=/root/.cache/pip python -m pip wheel --wheel-dir /wheels -r requirements.txt

# This is the minimal runtime stage that contains only Python, installed
# dependencies, the application code, and a non-root execution user.
FROM python:3.12-alpine@sha256:3ed2b2d6f92e4b4fce1ae0ea0e6759f05799626387ec288962e947565ab7d3dc AS runtime

# Pick up Alpine security fixes published after the pinned Python image.
RUN apk upgrade --no-cache busybox busybox-binsh ssl_client sqlite-libs

# OCI labels describe the image for registries such as Harbor and make ownership
# clearer during vulnerability reviews and artifact audits.
LABEL org.opencontainers.image.title="enterprise-frontend" \
      org.opencontainers.image.description="Flask frontend service for the enterprise DevOps platform" \
      org.opencontainers.image.vendor="Enterprise DevOps Platform"

# Python and pip runtime settings favor predictable container logs, smaller
# writable layers, and environment-driven runtime configuration.
ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1 \
    PIP_NO_CACHE_DIR=1 \
    PORT=5000 \
    WEB_CONCURRENCY=1 \
    WEB_THREADS=4 \
    GUNICORN_TIMEOUT=30

# /app is the only application working directory used by the runtime container.
WORKDIR /app

# Create a stable non-root user and group. Running as non-root reduces blast
# radius if the application process is compromised.
RUN addgroup -S -g 10001 appgroup \
    && adduser -S -D -H -u 10001 -G appgroup -h /app -s /sbin/nologin appuser

# Mount build output without storing the wheel archive in any runtime layer.
COPY requirements.txt .
RUN --mount=type=bind,from=builder,source=/wheels,target=/wheels python -m pip install --no-index --find-links=/wheels -r requirements.txt

# Copy only the application package and set ownership at copy time to avoid an
# extra chown layer.
COPY --chown=appuser:appgroup app ./app

# Switch permanently to the non-root user before exposing the service or
# starting the application.
USER appuser

# Document the default listening port. The actual port remains configurable
# through the PORT environment variable.
EXPOSE 5000

# Use Python's standard library for the health probe so the image does not need
# curl or wget. The probe respects the runtime PORT variable.
HEALTHCHECK --interval=30s --timeout=5s --start-period=20s --retries=3 \
  CMD python -c "import os,urllib.request; urllib.request.urlopen('http://127.0.0.1:%s/health' % os.getenv('PORT', '5000'), timeout=3).read()" || exit 1

# Start Flask behind Gunicorn. Shell form is used intentionally so runtime
# environment variables can tune port, workers, threads, and timeout.
CMD ["sh", "-c", "exec gunicorn --bind 0.0.0.0:${PORT} --workers ${WEB_CONCURRENCY} --threads ${WEB_THREADS} --timeout ${GUNICORN_TIMEOUT} 'app.main:create_app()'"]

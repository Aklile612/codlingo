# ── Stage 1: Builder ────────────────────────────────────────
FROM python:3.12-slim AS builder

WORKDIR /build

COPY requirements.txt .
RUN pip install --no-cache-dir --prefix=/install -r requirements.txt

# ── Stage 2: Runtime ────────────────────────────────────────
FROM python:3.12-slim AS runtime

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

WORKDIR /app

# Copy installed packages from builder
COPY --from=builder /install /usr/local

# Copy application code
COPY . .

EXPOSE 8000

# Health check, on whatever port the host gave us (PORT), 8000 by default
HEALTHCHECK --interval=30s --timeout=5s --retries=3 \
    CMD python -c "import os, httpx; httpx.get('http://localhost:%s/health' % os.environ.get('PORT', '8000')).raise_for_status()" || exit 1

# Apply migrations, then serve on PORT. Hosts such as EthioDeploy set PORT and
# have no separate migration step. docker-compose.yml runs its own command.
CMD ["sh", "-c", "alembic upgrade head && exec uvicorn app.main:app --host 0.0.0.0 --port ${PORT:-8000} --proxy-headers --forwarded-allow-ips '*'"]

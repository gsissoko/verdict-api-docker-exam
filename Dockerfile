FROM ghcr.io/astral-sh/uv:0.8.15 AS uv
FROM python:3.12-slim-trixie AS builder

COPY --from=uv /uv /uvx /bin/

ENV UV_COMPILE_BYTECODE=1 \
    UV_LINK_MODE=copy

WORKDIR /app

COPY pyproject.toml uv.lock ./
RUN uv sync --frozen --no-dev --no-install-project


FROM python:3.12-slim-trixie AS runtime

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PATH="/app/.venv/bin:$PATH" \
    HF_HOME="/home/verdict/.cache/huggingface"

RUN apt-get update \
    && apt-get upgrade -y --no-install-recommends \
    && apt-get install -y --no-install-recommends libgomp1 \
    && rm -rf /var/lib/apt/lists/* \
    && groupadd --system --gid 10001 verdict \
    && useradd --system --uid 10001 --gid verdict --create-home --home-dir /home/verdict verdict \
    && mkdir -p /app "$HF_HOME" \
    && chown -R verdict:verdict /app /home/verdict

WORKDIR /app

COPY --from=builder --chown=verdict:verdict /app/.venv /app/.venv
COPY --chown=verdict:verdict app/ ./app/
COPY --chown=verdict:verdict data/ ./data/

USER verdict

EXPOSE 8000

HEALTHCHECK --interval=30s --timeout=3s --start-period=10s --retries=3 \
    CMD ["python", "-c", "import urllib.request; urllib.request.urlopen('http://127.0.0.1:8000/health', timeout=2)"]

CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000"]

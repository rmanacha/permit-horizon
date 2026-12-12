# Housing Reform Estimator in a container: the website built with Node, served by Python on port 8080,
# with the Python engine installed too (so `docker compose run --rm app hre run --state ZZ
# --data-dir data/sample --out /tmp/ZZ.json` works). The results bundle is the committed
# web/public/results/ (decision 74); nothing here regenerates it.
#
#   docker compose up        # then open http://localhost:8080
#
# Verified in CI (.github/workflows/ci.yml, job "docker": build, start, smoke requests).
# Base images are pinned by digest; Dependabot (docker ecosystem) proposes updates.

# --- 1. Build the static site --------------------------------------------------------------
FROM node:24-slim@sha256:01d566e8d94d8c619591d78652babfccd3c6992a3dffa9ed5ab39e11cf6c70e9 AS web
WORKDIR /src/web
COPY web/package.json web/package-lock.json ./
RUN npm ci --no-audit --no-fund
COPY web/ ./
RUN npm run build

# --- 2. Python: the engine (hre) and the static file server --------------------------------
FROM python:3.13-slim@sha256:168d3a5d10f2152f8e8d77b6843ac82c22a846cfefeef7afdf9aa630404e82a7
ENV UV_PROJECT_ENVIRONMENT=/opt/venv \
    UV_PYTHON_DOWNLOADS=never \
    UV_LINK_MODE=copy \
    PATH=/opt/venv/bin:$PATH \
    PYTHONDONTWRITEBYTECODE=1
RUN pip install --no-cache-dir uv==0.11.29
WORKDIR /app
COPY pyproject.toml uv.lock .python-version README.md LICENSE NOTICE ./
COPY src/ src/
RUN uv sync --frozen --all-extras --no-dev
COPY data/sample/ data/sample/
COPY --from=web /src/web/dist/ web/dist/
RUN useradd --create-home --uid 10001 app && chown -R app /app
USER app
EXPOSE 8080
HEALTHCHECK --interval=10s --timeout=3s --start-period=5s --retries=5 \
  CMD python -c "import urllib.request; urllib.request.urlopen('http://127.0.0.1:8080/results/meta.json', timeout=2)"
CMD ["python", "-m", "http.server", "8080", "--bind", "0.0.0.0", "--directory", "/app/web/dist"]

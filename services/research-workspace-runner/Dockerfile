FROM python:3.15-slim@sha256:08a4c22c92b79ec821a7ad49768480039ee5b7accac3955228e75366e30abc8e

ARG GLASSLAB_GIT_SHA=unknown
ARG GLASSLAB_BUILD_SOURCE=unspecified

LABEL org.opencontainers.image.revision="${GLASSLAB_GIT_SHA}"
LABEL io.glasslab.build-source="${GLASSLAB_BUILD_SOURCE}"

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1

WORKDIR /app

COPY services/research-workspace-runner/requirements.txt /app/requirements.txt
RUN pip install --no-cache-dir -r /app/requirements.txt

COPY services/research-workspace-runner/runner.py /app/runner.py

ENTRYPOINT ["python3", "-m", "runner"]

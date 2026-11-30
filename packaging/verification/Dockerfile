# Copyright (c) 2026 Vineet Bhatt
FROM debian:bookworm-slim@sha256:e67eeead736ff7bbe258ef088bff683635c561b1fcfefad0806c1df4ab49ce0e AS core
RUN apt-get update && apt-get install -y --no-install-recommends python3 coreutils && rm -rf /var/lib/apt/lists/*
COPY runner.py /opt/nexus/runner.py
RUN chmod 0444 /opt/nexus/runner.py
ENV HOME=/work TMPDIR=/work PYTHONDONTWRITEBYTECODE=1 LANG=C.UTF-8
WORKDIR /work
USER 65534:65534
ENTRYPOINT ["/usr/bin/timeout","--signal=KILL","30","/usr/bin/python3","-I","/opt/nexus/runner.py"]

FROM core AS full
USER root
RUN apt-get update && apt-get install -y --no-install-recommends gcc g++ libc6-dev binutils openjdk-17-jdk-headless nodejs node-typescript rustc golang-go && rm -rf /var/lib/apt/lists/*
ENV GOMAXPROCS=2 CGO_ENABLED=0 GOPROXY=off GOTOOLCHAIN=local GOCACHE=/work/go-cache
USER 65534:65534

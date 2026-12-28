# Linux like the CI runner (ubuntu-latest) with the CI's Flutter, so goldens
# made here match .github/workflows/ci.yml (quality-release QR-10).
FROM ubuntu:24.04
RUN apt-get update \
 && apt-get install -y --no-install-recommends git curl unzip xz-utils ca-certificates \
 && rm -rf /var/lib/apt/lists/*
RUN git clone --depth 1 --branch 3.47.6 https://github.com/flutter/flutter.git /opt/flutter
ENV PATH="/opt/flutter/bin:${PATH}"
RUN flutter --disable-analytics && flutter precache --no-android --no-ios --no-web

ARG ARKIME_VERSION=6.9.3

# Build container
FROM node:22-trixie@sha256:d09116e794549cf944cff440eefab7edd3bc111ee53ecc9cca27dafdc22ad534 AS build-env
ARG ARKIME_VERSION
LABEL maintainer="Coding <code@ongoing.today>"

USER root
WORKDIR /

# hadolint ignore=DL3008,DL3018
RUN apt-get update && \
    apt-get install -y --no-install-recommends \
        automake \
        autoconf \
        g++ \
        git \
        make \
        python3-pip \
        python3 \
        re2c && \
    rm -rf /var/lib/apt/lists/* && \
    git clone -b "v${ARKIME_VERSION}" --single-branch https://github.com/arkime/arkime.git

WORKDIR /arkime/wiseService
RUN npm install
WORKDIR /arkime
RUN npm install && \
     npm run wise:bundle
USER appuser

# Container: slim runtime; the build tools above stay in the build stage
FROM node:22.24.0-trixie-slim@sha256:8aab0e10f343ab58893adc2250a47ec2bd1d3bf0d255e2d971a3045abbaea4e1
ARG ARKIME_VERSION
USER root
# hadolint ignore=DL3008,DL3018
RUN apt-get update && \
    apt-get upgrade -y && \
    apt-get install -y --no-install-recommends \
      ca-certificates && \
    rm -rf /var/lib/apt/lists/*

WORKDIR /opt/arkime/wiseService/
COPY --from=build-env /arkime/common/ /opt/arkime/common/
COPY --from=build-env /arkime/wiseService/ /opt/arkime/wiseService/
COPY --from=build-env /arkime/node_modules/ /opt/arkime/node_modules/
COPY --from=build-env /arkime/assets/Arkime_Icon* /opt/arkime/assets/
COPY version.js /opt/arkime/common/version
COPY files/ /opt/arkime/wiseService/
RUN sed -i -e "s/VERSION/${ARKIME_VERSION}/" /opt/arkime/common/version && \
    chmod 755 /opt/arkime/wiseService/start_script.sh

RUN addgroup --system appgroup && adduser --system appuser --ingroup appgroup
USER appuser

EXPOSE 8081

CMD ["/opt/arkime/wiseService/start_script.sh"]

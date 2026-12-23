# syntax=docker/dockerfile:1

ARG NODE_IMAGE=node:24.24.0-alpine@sha256:deb5d6677935319519001805859a80efb24b45a7e9e291f574809f3b938eba6f

FROM ${NODE_IMAGE} AS base
WORKDIR /opt

ENV NPM_CONFIG_AUDIT=false \
    NPM_CONFIG_FUND=false \
    NPM_CONFIG_UPDATE_NOTIFIER=false

COPY package.json package-lock.json ./

FROM base AS prod-deps
RUN --mount=type=cache,target=/root/.npm npm ci --omit=dev

FROM base AS build
RUN --mount=type=cache,target=/root/.npm npm ci
COPY src ./src
COPY tsconfig.json ./
RUN npm run build

FROM ${NODE_IMAGE} AS release
WORKDIR /opt

RUN apk add --no-cache su-exec \
    && apk --no-cache upgrade \
    && rm -rf /usr/local/lib/node_modules/npm /usr/local/bin/npm /usr/local/bin/npx

ENV NODE_ENV=production \
    DEBUG=app:*

COPY package.json ./
COPY --from=prod-deps /opt/node_modules ./node_modules
COPY --from=build /opt/dist ./dist

EXPOSE 80

CMD ["sh", "-c", "mkdir -p /opt/log && chown -R nobody:nogroup /opt/log && exec su-exec nobody:nogroup sh -c 'exec node ./dist/main.js >> /opt/log/stdout.log 2>> /opt/log/stderr.log'"]

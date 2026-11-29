# The UI as static files behind unprivileged nginx (factory ADR 0035): it runs as uid 101 and listens on 8080.
# Build dist/ first (`npm ci && npm run build`); the image holds no Node and no sources.
# The base is pinned to a digest (factory ADR 0009); the version is in the tag for people. It is the official
# nginx image, made unprivileged below: nginx-unprivileged lagged behind nginx's security releases (ADR 0035).
FROM nginx:1.30.8-alpine@sha256:8eb04fe3b385090e9aa02961f77398ad09b6bf33ab07f6669a5bb7acce22c0d3

# Alpine's security fixes land before upstream rebuilds the base, so take them at build time (ADR 0035). The image
# is scanned after every build; drop this once the pinned base is current again.
# Then let uid 101 (nginx) run the server: no `user` directive, the pid file in /tmp, the cache dirs its own.
RUN apk upgrade --no-cache \
 && sed -i '/^user /d; s|^pid .*|pid /tmp/nginx.pid;|' /etc/nginx/nginx.conf \
 && chown -R 101:0 /var/cache/nginx
USER 101

COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY dist/ /usr/share/nginx/html/

EXPOSE 8080

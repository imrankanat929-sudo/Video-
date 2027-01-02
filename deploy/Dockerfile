# Сервер входа. Запускается без прав администратора, код внутри доступен только для чтения.
FROM node:24-alpine AS api
WORKDIR /app
RUN echo '{"type":"module"}' > package.json && mkdir /data && chown node:node /data
COPY server/package.json server/package-lock.json server/
RUN cd server && npm ci --omit=dev --ignore-scripts && npm cache clean --force
COPY src/auth/contact.ts src/auth/password.ts src/auth/
COPY server/src server/src
COPY server/admin server/admin
USER node
ENV NODE_ENV=production
CMD ["node", "--disable-warning=ExperimentalWarning", "server/src/main.ts"]

FROM node:24-alpine AS web-build
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci
COPY app.json tsconfig.json ./
COPY assets assets
COPY src src
ARG SITE_DOMAIN
RUN EXPO_PUBLIC_API_URL="https://$SITE_DOMAIN" EXPO_NO_TELEMETRY=1 CI=1 npx expo export -p web --output-dir dist

# Caddy раздаёт сайт и сам получает и продлевает сертификат HTTPS.
FROM caddy:2-alpine AS web
COPY deploy/Caddyfile /etc/caddy/Caddyfile
COPY --from=web-build /app/dist /srv

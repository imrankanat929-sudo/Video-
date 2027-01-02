# Один контейнер: сервер входа, админка и сайт. HTTPS обеспечивает хостинг.
FROM node:24-alpine AS web
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci
COPY app.json tsconfig.json ./
COPY assets assets
COPY src src
# «/» значит, что сервер находится по тому же адресу, что и сайт.
RUN EXPO_PUBLIC_API_URL=/ EXPO_NO_TELEMETRY=1 CI=1 npx expo export -p web --output-dir dist

FROM node:24-alpine
WORKDIR /app
RUN echo '{"type":"module"}' > package.json && mkdir /data
COPY server/package.json server/package-lock.json server/
RUN cd server && npm ci --omit=dev --ignore-scripts && npm cache clean --force
COPY src/auth/contact.ts src/auth/password.ts src/auth/
COPY server/src server/src
COPY server/admin server/admin
COPY --from=web /app/dist web
ENV NODE_ENV=production WEB_ROOT=/app/web DATABASE_PATH=/data/esep.db
# Подключённый диск принадлежит root. Сервер забирает себе папку /data и сразу отказывается от прав root.
CMD ["node", "--disable-warning=ExperimentalWarning", "server/src/main.ts"]

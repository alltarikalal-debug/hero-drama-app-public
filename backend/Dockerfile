# Build context is the repo root, not backend/ (see render.yaml): the image
# serves the app's posters, so short-drama-mobile/assets/posters has to be in
# the context. Everything else the API does not need is excluded by
# .dockerignore at the repo root.
FROM node:24-slim
WORKDIR /app

# D-A9: the deploy artifact must never boot with dev auth or dev secrets; the
# startup guard only fires when NODE_ENV is production (render.yaml sets it too).
ENV NODE_ENV=production \
    PORT=10000 \
    NPM_CONFIG_UPDATE_NOTIFIER=false \
    NPM_CONFIG_FUND=false

# Dependencies first, from the lock, so the layer caches and an install that
# drifts from the lock fails here instead of on his server. This image used to
# copy the source and run nothing, so it had no mysql2, no sharp and no way to
# reach a database at all.
COPY backend/package.json backend/package-lock.json ./
RUN npm ci --omit=dev && npm cache clean --force

# Source after the install, directory by directory: `COPY backend/ ./` would drop a
# host node_modules over the one npm ci just built, and the only way to stop that
# with a whole-directory copy is a .dockerignore exclusion that then contradicts
# the copy (the structure check flags exactly that). Copying what the server needs
# keeps the two honest and keeps the image free of whatever else is in backend/.
COPY backend/src ./src
COPY backend/public ./public
COPY backend/scripts ./scripts
COPY backend/test ./test
COPY backend/migrations ./migrations
COPY backend/data ./data

# The posters are copied to /app/posters, not /app/public/posters, so the app
# has to be told where they are. Both lines are load-bearing and neither
# replaces the other.
COPY short-drama-mobile/assets/posters/ ./posters/
ENV POSTER_DIR=/app/posters

# Not root: the server only needs to read its source and write its own data
# directory (thumbnails, uploads, sqlite-free scratch).
RUN groupadd --gid 10001 app \
 && useradd --uid 10001 --gid app --no-create-home --shell /usr/sbin/nologin app \
 && mkdir -p /app/data && chown -R app:app /app
USER app

EXPOSE 10000

# The health route is the one the platform's own check uses; a container that
# is up but cannot reach MySQL fails here rather than at the first user request.
HEALTHCHECK --interval=30s --timeout=5s --start-period=20s --retries=3 \
  CMD node -e "fetch('http://127.0.0.1:'+(process.env.PORT||10000)+'/health').then(r=>process.exit(r.ok?0:1)).catch(()=>process.exit(1))"

CMD ["node", "src/server.js"]

# Build context is the repo root, not backend/ (see render.yaml): the image
# serves the app's posters, so short-drama-mobile/assets/posters has to be in
# the context. Everything else the API does not need is excluded by
# .dockerignore at the repo root.
FROM node:24-slim
WORKDIR /app
COPY backend/ ./
COPY short-drama-mobile/assets/posters/ ./posters/
ENV PORT=10000
# D-A9: the deploy artifact must never boot with dev auth or dev secrets; the
# startup guard only fires when NODE_ENV is production (render.yaml sets it too).
ENV NODE_ENV=production
# The posters are copied to /app/posters, not /app/public/posters, so the app
# has to be told where they are. Both lines are load-bearing and neither
# replaces the other.
ENV POSTER_DIR=/app/posters
EXPOSE 10000
CMD ["node", "src/server.js"]

FROM node:24-bookworm-slim
WORKDIR /srv
COPY package.json package-lock.json ./
RUN npm ci --omit=dev --ignore-scripts
COPY src ./src
COPY migrations ./migrations
USER node
ENV NODE_ENV=production BIND_HOST=0.0.0.0
EXPOSE 8080
HEALTHCHECK --interval=30s --timeout=6s CMD node -e "fetch('http://127.0.0.1:'+ (process.env.PORT || 8080) + '/health').then(r=>process.exit(r.ok?0:1))"
CMD ["node","src/server.mjs"]

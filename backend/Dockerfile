FROM node:20-alpine AS deps
WORKDIR /app
COPY package*.json ./
RUN npm ci --omit=dev

FROM node:20-alpine
ENV NODE_ENV=production
WORKDIR /app
COPY --from=deps /app/node_modules ./node_modules
COPY package*.json ./
COPY src ./src
# Drop root privileges (the node image ships a non-root "node" user)
USER node
EXPOSE 3000
CMD ["node", "src/server.js"]

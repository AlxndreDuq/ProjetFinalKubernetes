FROM node:20-alpine
WORKDIR /app
COPY package.json ./
RUN apk upgrade --no-cache && npm install --omit=dev && rm -rf /usr/local/lib/node_modules/npm /usr/local/bin/npm /usr/local/bin/npx
COPY server.js ./
USER node
EXPOSE 3001
CMD ["node", "server.js"]

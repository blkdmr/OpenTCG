FROM node:20-alpine AS build
WORKDIR /server
COPY package.json tsconfig.json ./
COPY src ./src
RUN npm install --no-audit --no-fund && npm run build

FROM registry.heroiclabs.com/heroiclabs/nakama:3.43.1
COPY --from=build /server/build/index.js /nakama/data/modules/index.js

FROM node:14

WORKDIR /usr/src/app

# Dependencies first: this layer is cached while package*.json does not change
COPY package*.json ./
RUN npm install

# Code and .env
COPY . .

EXPOSE 5000

CMD ["node", "app.js"]
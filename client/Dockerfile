FROM node:14

WORKDIR /app

# The project uses yarn (yarn.lock): the same package versions on every build
COPY package.json yarn.lock ./
RUN yarn install

# Code and .env
COPY . .

EXPOSE 3000

CMD ["yarn", "start"]
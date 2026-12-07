#!/bin/bash
docker rm -f react-todo
docker rmi -f todo
docker build -t todo .
docker run -d --net todo-bridge -p 80:3000 --name react-todo todo
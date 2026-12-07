FROM postgres:17

# Scripts in this folder run once, when the data folder is empty (first start)
COPY ./init.sql /docker-entrypoint-initdb.d/

EXPOSE 5432
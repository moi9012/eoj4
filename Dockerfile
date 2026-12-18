FROM node:8 as yarn

RUN mkdir /static
WORKDIR /static
COPY ./static/.bowerrc ./static/bower.json ./static/package.json ./static/yarn.lock ./
RUN yarn install --production=true --frozen-lockfile

FROM yarn as gulp

RUN yarn install --frozen-lockfile
COPY ./static/ ./
RUN yarn build

FROM python:3.7.17-bullseye as base

# Debian 11 reached end of LTS in August 2026. Use the Debian archive
# for its frozen package repositories instead of the retired live mirrors.
RUN sed -i \
    -e 's|deb.debian.org/debian-security|archive.debian.org/debian-security|g' \
    -e 's|deb.debian.org/debian|archive.debian.org/debian|g' \
    /etc/apt/sources.list \
    && apt-get -o Acquire::Check-Valid-Until=false update \
    && apt-get install -y --no-install-recommends openjdk-11-jre-headless \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /eoj3
COPY ./requirements.txt  ./
RUN pip3 install --no-cache-dir -r requirements.txt
COPY --from=yarn /static/ ./static
COPY --from=gulp /static/css/ ./static/css
COPY .  ./

EXPOSE 80
EXPOSE 3031

WORKDIR /eoj3

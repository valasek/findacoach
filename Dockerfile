# syntax=docker/dockerfile:1
# check=error=true

# This Dockerfile is designed for production, not development. Use with Kamal or build'n'run by hand:
# docker build -t findacoach .
# docker run -d -p 80:80 -e RAILS_MASTER_KEY=<value from config/master.key> --name findacoach findacoach

# For a containerized dev environment, see Dev Containers: https://guides.rubyonrails.org/getting_started_with_devcontainer.html

# Ruby version is injected at build time from .ruby-version.
# Keep a default so BuildKit lint can always resolve the FROM image.
ARG RUBY_VERSION=4.1.0

# Match Kicoma's Debian release for emulated AMD64 builds on ARM64 hosts.
FROM docker.io/library/ruby:$RUBY_VERSION-slim-bookworm AS base

# Rails app lives here
WORKDIR /rails

ENV DEBIAN_FRONTEND=noninteractive

# Install base packages
RUN apt-get update -qq && \
    apt-get install --no-install-recommends -y curl libjemalloc2 libvips sqlite3 && \
    rm -rf /var/lib/apt/lists/* /var/cache/apt/archives/*

# Set production environment
ENV RAILS_ENV="production" \
    BUNDLE_DEPLOYMENT="1" \
    BUNDLE_PATH="/usr/local/bundle" \
    BUNDLE_WITHOUT="development" 

# Throw-away build stage to reduce size of final image
FROM base AS build

ENV DEBIAN_FRONTEND=noninteractive

# Install packages needed to build gems
RUN apt-get update -qq && \
    apt-get install --no-install-recommends -y build-essential git libssl-dev libyaml-dev pkg-config && \
    rm -rf /var/lib/apt/lists/* /var/cache/apt/archives/*

# Install application gems
COPY Gemfile Gemfile.lock ./

RUN --mount=type=bind,source=bin/docker-bundle-install,target=/tmp/docker-bundle-install \
    sh /tmp/docker-bundle-install && \
    bundle exec bootsnap precompile --gemfile

# Copy application code
COPY . .

# Precompile bootsnap code for faster boot times
RUN bundle exec bootsnap precompile app/ lib/
# Temporarily make app precompile non-blocking
# RUN bundle exec bootsnap precompile app/ lib/ || echo "Skipping app bootsnap precompile"

# Precompile all Rails assets natively to avoid Ruby and Bun crashes under QEMU.
FROM --platform=$BUILDPLATFORM docker.io/library/ruby:$RUBY_VERSION-slim-bookworm AS assets
WORKDIR /rails
ENV RAILS_ENV="production" \
    BUNDLE_DEPLOYMENT="1" \
    BUNDLE_PATH="/usr/local/bundle" \
    BUNDLE_WITHOUT="development"

RUN apt-get update -qq && \
    apt-get install --no-install-recommends -y build-essential git libssl-dev libyaml-dev pkg-config && \
    rm -rf /var/lib/apt/lists/* /var/cache/apt/archives/*

COPY Gemfile Gemfile.lock ./
RUN --mount=type=bind,source=bin/docker-bundle-install,target=/tmp/docker-bundle-install \
    sh /tmp/docker-bundle-install

COPY . .
RUN SECRET_KEY_BASE_DUMMY=1 ./bin/rails assets:precompile

# Final stage for app image
FROM base

# Copy built artifacts: gems, application
COPY --from=build "${BUNDLE_PATH}" "${BUNDLE_PATH}"
COPY --from=build /rails /rails
COPY --from=assets /rails/public/assets /rails/public/assets

# Run and own only the runtime files as a non-root user for security
# Declare the locked container account without running groupadd under QEMU.
RUN printf '%s\n' 'rails:!:1000:' >> /etc/group && \
    printf '%s\n' 'rails:!:1000:1000::/home/rails:/bin/bash' >> /etc/passwd && \
    cp -R /etc/skel /home/rails && \
    chown -R 1000:1000 /home/rails db log storage tmp
USER 1000:1000

# Entrypoint prepares the database.
ENTRYPOINT ["/rails/bin/docker-entrypoint"]

# Start server via Thruster by default, this can be overwritten at runtime
EXPOSE 80
CMD ["./bin/thrust", "./bin/rails", "server"]

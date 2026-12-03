# Stage 1: Build Stage
FROM node:22-alpine AS builder

WORKDIR /app

# Update OS packages and install build dependencies
RUN apk upgrade --no-cache && \
    apk add --no-cache python3 make g++

# Disable Next.js telemetry
ENV NEXT_TELEMETRY_DISABLED=1

# Copy package files
COPY package*.json ./

# Install dependencies and clean npm cache
RUN npm ci && npm cache clean --force

# Copy project files
COPY . .

# Build the Next.js application
RUN npm run build

# Stage 2: Production Stage
FROM node:22-alpine AS runner

WORKDIR /app

# Update OS packages and remove unnecessary npm tooling
RUN apk upgrade --no-cache && \
    rm -rf /usr/local/lib/node_modules/npm && \
    rm -f /usr/local/bin/npm /usr/local/bin/npx

# Set environment variables
ENV NODE_ENV=production
ENV NEXT_TELEMETRY_DISABLED=1
ENV PORT=3000
ENV HOSTNAME=0.0.0.0

# Copy build artifacts
COPY --from=builder --chown=node:node /app/.next/standalone ./
COPY --from=builder --chown=node:node /app/.next/static ./.next/static
COPY --from=builder --chown=node:node /app/public ./public

# Run as non-root user
USER node

# Expose application port
EXPOSE 3000

# Start the application
CMD ["node", "server.js"]
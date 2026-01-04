FROM node:20-slim

ARG N8N_MODE=main

# Install system dependencies
RUN apt-get update && apt-get install -y --no-install-recommends \
    # Chromium/Puppeteer dependencies
    libatk1.0-0 \
    libatk-bridge2.0-0 \
    libcups2 \
    libdrm2 \
    libxkbcommon0 \
    libxcomposite1 \
    libxdamage1 \
    libxrandr2 \
    libasound2 \
    libpangocairo-1.0-0 \
    libpango-1.0-0 \
    libgbm1 \
    libnss3 \
    libxshmfence1 \
    libgtk-3-0 \
    # Fonts
    ca-certificates \
    fonts-liberation \
    fonts-noto-color-emoji \
    # Tools
    wget \
    curl \
    unzip \
    ffmpeg \
    git \
    openssh-client \
    tzdata \
    chromium \
    python3 \
    && rm -rf /var/lib/apt/lists/*

# Install yt-dlp (standalone binary, no pip needed)
RUN curl -L https://github.com/yt-dlp/yt-dlp/releases/latest/download/yt-dlp -o /usr/local/bin/yt-dlp \
    && chmod a+rx /usr/local/bin/yt-dlp

# Install Deno (to /usr/local for all users)
ENV DENO_INSTALL="/usr/local"
RUN curl -fsSL https://deno.land/install.sh | sh

# Install n8n and Puppeteer
RUN npm install -g n8n puppeteer

# Environment variables
ENV N8N_LOG_LEVEL=info
ENV NODE_FUNCTION_ALLOW_EXTERNAL=ajv,ajv-formats,puppeteer
ENV PUPPETEER_EXECUTABLE_PATH=/usr/bin/chromium
ENV PATH="/usr/local/lib/node_modules/n8n/bin:${PATH}"
ENV NODES_EXCLUDE="[]"

# Create mode-specific entrypoint scripts
RUN printf '#!/bin/sh\nexec n8n worker\n' > /worker && \
    printf '#!/bin/sh\nexec n8n webhook\n' > /webhook && \
    chmod +x /worker /webhook

EXPOSE 5678

# Default command based on build arg
ENV N8N_MODE=${N8N_MODE}
CMD if [ "$N8N_MODE" = "worker" ]; then exec n8n worker; elif [ "$N8N_MODE" = "webhook" ]; then exec n8n webhook; else exec n8n start; fi

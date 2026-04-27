# Multi-stage build for production-ready Bot Panel
FROM node:18-alpine AS frontend-builder

# Set working directory
WORKDIR /app/frontend

# Copy package files
COPY app/package*.json ./

# Install dependencies
RUN npm ci --only=production && npm cache clean --force

# Copy frontend assets
COPY app/static/ ./static/
COPY app/templates/ ./templates/

# Build and optimize assets
RUN npm run build || echo "No build script - copying assets as-is"

# Python stage
FROM python:3.11-slim AS backend

# Install system dependencies
RUN apt-get update && apt-get install -y \
    gcc \
    g++ \
    libpq-dev \
    curl \
    pm2 \
    && rm -rf /var/lib/apt/lists/*

# Create app user
RUN useradd -m -u 1000 botpanel && \
    mkdir -p /app/data /app/logs /app/uploads && \
    chown -R botpanel:botpanel /app

# Set working directory
WORKDIR /app

# Copy Python requirements
COPY app/requirements.txt .

# Install Python dependencies
RUN pip install --no-cache-dir --upgrade pip && \
    pip install --no-cache-dir -r requirements.txt

# Copy application code
COPY app/ .

# Copy built frontend assets
COPY --from=frontend-builder /app/frontend/static ./static/
COPY --from=frontend-builder /app/frontend/templates ./templates/

# Set permissions
RUN chown -R botpanel:botpanel /app

# Switch to non-root user
USER botpanel

# Health check
HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
    CMD curl -f http://localhost:5000/login || exit 1

# Expose port
EXPOSE 5000

# Environment variables
ENV PYTHONPATH=/app
ENV PYTHONUNBUFFERED=1
ENV FLASK_ENV=production
ENV BOT_PANEL_HOME=/app

# Start command
CMD ["python", "-m", "gunicorn", "--bind", "0.0.0.0:5000", "--workers", "4", "--timeout", "120", "--keepalive", "5", "--max-requests", "1000", "--max-requests-jitter", "50", "bot_panel.app:create_app()"]

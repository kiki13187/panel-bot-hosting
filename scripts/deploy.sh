#!/bin/bash

# Bot Panel Deployment Script
# Production deployment with Docker Compose

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
PROJECT_NAME="botpanel"
DOMAIN="${DOMAIN:-botpanel.yourdomain.com}"
EMAIL="${EMAIL:-admin@yourdomain.com}"
BACKUP_DIR="/opt/backups/botpanel"
LOG_FILE="/var/log/botpanel-deploy.log"

# Logging function
log() {
    echo -e "${GREEN}[$(date +'%Y-%m-%d %H:%M:%S')]${NC} $1" | tee -a "$LOG_FILE"
}

error() {
    echo -e "${RED}[$(date +'%Y-%m-%d %H:%M:%S')] ERROR:${NC} $1" | tee -a "$LOG_FILE"
    exit 1
}

warning() {
    echo -e "${YELLOW}[$(date +'%Y-%m-%d %H:%M:%S')] WARNING:${NC} $1" | tee -a "$LOG_FILE"
}

info() {
    echo -e "${BLUE}[$(date +'%Y-%m-%d %H:%M:%S')] INFO:${NC} $1" | tee -a "$LOG_FILE"
}

# Check if running as root
check_root() {
    if [[ $EUID -ne 0 ]]; then
        error "This script must be run as root"
    fi
}

# Check dependencies
check_dependencies() {
    info "Checking dependencies..."
    
    # Check Docker
    if ! command -v docker &> /dev/null; then
        error "Docker is not installed"
    fi
    
    # Check Docker Compose
    if ! command -v docker-compose &> /dev/null; then
        error "Docker Compose is not installed"
    fi
    
    # Check OpenSSL for SSL certificates
    if ! command -v openssl &> /dev/null; then
        error "OpenSSL is not installed"
    fi
    
    log "Dependencies check passed"
}

# Create backup
create_backup() {
    info "Creating backup..."
    
    BACKUP_FILE="$BACKUP_DIR/backup-$(date +%Y%m%d-%H%M%S).tar.gz"
    
    mkdir -p "$BACKUP_DIR"
    
    # Backup Docker volumes
    docker run --rm \
        -v botpanel_postgres_data:/data \
        -v botpanel_redis_data:/data \
        -v "$BACKUP_DIR":/backup \
        alpine tar czf /backup/postgres-redis.tar.gz -C /data .
    
    # Backup application files
    tar czf "$BACKUP_FILE" \
        docker-compose.yml \
        docker-compose.prod.yml \
        .env \
        Dockerfile \
        app/ \
        docker/ \
        --exclude=node_modules \
        --exclude=.git \
        --exclude=*.log
    
    log "Backup created: $BACKUP_FILE"
    
    # Keep only last 7 backups
    find "$BACKUP_DIR" -name "backup-*.tar.gz" -type f -mtime +7 -delete
}

# Generate SSL certificates
generate_ssl() {
    info "Generating SSL certificates..."
    
    SSL_DIR="./docker/ssl"
    mkdir -p "$SSL_DIR"
    
    if [[ ! -f "$SSL_DIR/cert.pem" ]]; then
        # Generate self-signed certificate
        openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
            -keyout "$SSL_DIR/key.pem" \
            -out "$SSL_DIR/cert.pem" \
            -subj "/C=US/ST=State/L=City/O=Organization/CN=$DOMAIN"
        
        log "Self-signed SSL certificate generated"
        warning "For production, use Let's Encrypt or a proper CA certificate"
    else
        log "SSL certificate already exists"
    fi
}

# Setup environment
setup_environment() {
    info "Setting up environment..."
    
    # Copy .env.example to .env if it doesn't exist
    if [[ ! -f .env ]]; then
        cp .env.example .env
        warning "Please edit .env file with your configuration"
        read -p "Press Enter to continue after editing .env file..."
    fi
    
    # Generate random secrets if not set
    if ! grep -q "SECRET_KEY=super_secret_key" .env; then
        log "Secrets already configured"
    else
        info "Generating random secrets..."
        
        # Generate random passwords
        DB_PASSWORD=$(openssl rand -base64 32 | tr -d "=+/" | cut -c1-25)
        REDIS_PASSWORD=$(openssl rand -base64 32 | tr -d "=+/" | cut -c1-25)
        SECRET_KEY=$(openssl rand -base64 64 | tr -d "=+/" | cut -c1-50)
        GRAFANA_PASSWORD=$(openssl rand -base64 16 | tr -d "=+/" | cut -c1-12)
        
        # Update .env file
        sed -i "s/DB_PASSWORD=secure_password_123/DB_PASSWORD=$DB_PASSWORD/" .env
        sed -i "s/REDIS_PASSWORD=redis_password_123/REDIS_PASSWORD=$REDIS_PASSWORD/" .env
        sed -i "s/SECRET_KEY=super_secret_key_change_in_production/SECRET_KEY=$SECRET_KEY/" .env
        sed -i "s/GRAFANA_PASSWORD=admin123/GRAFANA_PASSWORD=$GRAFANA_PASSWORD/" .env
        
        log "Random secrets generated and saved to .env"
    fi
}

# Build and deploy
deploy() {
    info "Starting deployment..."
    
    # Stop existing services
    info "Stopping existing services..."
    docker-compose -f docker-compose.prod.yml down || true
    
    # Pull latest images
    info "Pulling latest images..."
    docker-compose -f docker-compose.prod.yml pull
    
    # Build application
    info "Building application..."
    docker-compose -f docker-compose.prod.yml build --no-cache
    
    # Start services
    info "Starting services..."
    docker-compose -f docker-compose.prod.yml up -d
    
    # Wait for services to be healthy
    info "Waiting for services to be healthy..."
    sleep 30
    
    # Check service health
    check_health
    
    log "Deployment completed successfully"
}

# Health check
check_health() {
    info "Checking service health..."
    
    # Check main application
    if curl -f http://localhost/login > /dev/null 2>&1; then
        log "✅ Bot Panel is healthy"
    else
        error "❌ Bot Panel is not responding"
    fi
    
    # Check database
    if docker-compose -f docker-compose.prod.yml exec -T postgres pg_isready -U botpanel > /dev/null 2>&1; then
        log "✅ PostgreSQL is healthy"
    else
        error "❌ PostgreSQL is not ready"
    fi
    
    # Check Redis
    if docker-compose -f docker-compose.prod.yml exec -T redis redis-cli ping > /dev/null 2>&1; then
        log "✅ Redis is healthy"
    else
        error "❌ Redis is not responding"
    fi
}

# Show status
show_status() {
    info "Service status:"
    docker-compose -f docker-compose.prod.yml ps
    
    echo ""
    info "Resource usage:"
    docker stats --no-stream --format "table {{.Container}}\t{{.CPUPerc}}\t{{.MemUsage}}\t{{.NetIO}}"
}

# Cleanup
cleanup() {
    info "Cleaning up..."
    
    # Remove unused images
    docker image prune -f
    
    # Remove unused volumes
    docker volume prune -f
    
    # Remove unused networks
    docker network prune -f
    
    log "Cleanup completed"
}

# Update function
update() {
    info "Updating Bot Panel..."
    
    create_backup
    deploy
    cleanup
    
    log "Update completed"
}

# Rollback function
rollback() {
    info "Rolling back to previous version..."
    
    if [[ -z "$1" ]]; then
        error "Please specify backup file to rollback to"
    fi
    
    BACKUP_FILE="$1"
    
    if [[ ! -f "$BACKUP_FILE" ]]; then
        error "Backup file not found: $BACKUP_FILE"
    fi
    
    # Stop services
    docker-compose -f docker-compose.prod.yml down
    
    # Restore backup
    tar xzf "$BACKUP_FILE" -C /
    
    # Start services
    docker-compose -f docker-compose.prod.yml up -d
    
    log "Rollback completed"
}

# Main function
main() {
    case "${1:-deploy}" in
        "deploy")
            check_root
            check_dependencies
            setup_environment
            generate_ssl
            deploy
            show_status
            ;;
        "update")
            check_root
            update
            show_status
            ;;
        "rollback")
            check_root
            rollback "$2"
            show_status
            ;;
        "backup")
            create_backup
            ;;
        "status")
            show_status
            ;;
        "cleanup")
            check_root
            cleanup
            ;;
        "health")
            check_health
            ;;
        *)
            echo "Usage: $0 {deploy|update|rollback|backup|status|cleanup|health}"
            echo ""
            echo "Commands:"
            echo "  deploy    - Deploy the application (default)"
            echo "  update    - Update the application with backup"
            echo "  rollback  - Rollback to a backup file"
            echo "  backup    - Create a backup"
            echo "  status    - Show service status"
            echo "  cleanup   - Clean up unused Docker resources"
            echo "  health    - Check service health"
            exit 1
            ;;
    esac
}

# Run main function
main "$@"

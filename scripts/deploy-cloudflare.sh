#!/bin/bash

# Bot Panel Deployment Script with Cloudflare Tunnel
# Déploiement sécurisé via Cloudflare Tunnel pour localhost:8080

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
LOCAL_PORT="8080"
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
    
    # Check cloudflared
    if ! command -v cloudflared &> /dev/null; then
        error "cloudflared is not installed. Run ./scripts/cloudflare-setup.sh setup first"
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
        -v pterodactylV6_postgres_data:/data \
        -v pterodactylV6_redis_data:/data \
        -v pterodactylV6_bot_redis_data:/data \
        -v "$BACKUP_DIR":/backup \
        alpine tar czf /backup/postgres-redis.tar.gz -C /data .
    
    # Backup application files
    tar czf "$BACKUP_FILE" \
        docker-compose.cloudflare.yml \
        .env.cloudflare \
        Dockerfile \
        Dockerfile.bot-deployer \
        app/ \
        bot_deployer/ \
        bot_templates/ \
        docker/ \
        scripts/ \
        --exclude=node_modules \
        --exclude=.git \
        --exclude=*.log
    
    log "Backup created: $BACKUP_FILE"
    
    # Keep only last 7 backups
    find "$BACKUP_DIR" -name "backup-*.tar.gz" -type f -mtime +7 -delete
}

# Setup environment
setup_environment() {
    info "Setting up environment..."
    
    # Copy .env.cloudflare to .env if it doesn't exist
    if [[ ! -f .env ]]; then
        cp .env.cloudflare .env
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
        BOT_REDIS_PASSWORD=$(openssl rand -base64 32 | tr -d "=+/" | cut -c1-25)
        
        # Update .env file
        sed -i "s/DB_PASSWORD=secure_password_123/DB_PASSWORD=$DB_PASSWORD/" .env
        sed -i "s/REDIS_PASSWORD=redis_password_123/REDIS_PASSWORD=$REDIS_PASSWORD/" .env
        sed -i "s/SECRET_KEY=super_secret_key_change_in_production/SECRET_KEY=$SECRET_KEY/" .env
        sed -i "s/GRAFANA_PASSWORD=admin123/GRAFANA_PASSWORD=$GRAFANA_PASSWORD/" .env
        sed -i "s/BOT_REDIS_PASSWORD=bot_redis_password_123/BOT_REDIS_PASSWORD=$BOT_REDIS_PASSWORD/" .env
        
        log "Random secrets generated and saved to .env"
    fi
}

# Build and deploy
deploy() {
    info "Starting deployment with Cloudflare Tunnel..."
    
    # Stop existing services
    info "Stopping existing services..."
    docker-compose -f docker-compose.cloudflare.yml down || true
    
    # Stop cloudflared
    if systemctl is-active --quiet "cloudflared-botpanel-tunnel.service"; then
        sudo systemctl stop "cloudflared-botpanel-tunnel.service"
    fi
    
    # Pull latest images
    info "Pulling latest images..."
    docker-compose -f docker-compose.cloudflare.yml pull
    
    # Build application
    info "Building application..."
    docker-compose -f docker-compose.cloudflare.yml build --no-cache
    
    # Start services
    info "Starting services..."
    docker-compose -f docker-compose.cloudflare.yml up -d
    
    # Wait for services to be healthy
    info "Waiting for services to be healthy..."
    sleep 30
    
    # Start Cloudflare Tunnel
    if systemctl list-unit-files | grep -q "cloudflared-botpanel-tunnel.service"; then
        sudo systemctl start "cloudflared-botpanel-tunnel.service"
        log "Cloudflare Tunnel started"
    else
        warning "Cloudflare Tunnel service not found. Please run ./scripts/cloudflare-setup.sh setup"
    fi
    
    # Wait for tunnel to be ready
    sleep 10
    
    # Check service health
    check_health
    
    log "Deployment completed successfully"
}

# Health check
check_health() {
    info "Checking service health..."
    
    # Check main application (local)
    if curl -f http://localhost:$LOCAL_PORT/login > /dev/null 2>&1; then
        log "✅ Bot Panel is healthy (local: http://localhost:$LOCAL_PORT)"
    else
        error "❌ Bot Panel is not responding (local)"
    fi
    
    # Check Cloudflare Tunnel
    if [[ -n "$DOMAIN" ]] && [[ "$DOMAIN" != "botpanel.yourdomain.com" ]]; then
        if curl -f "https://$DOMAIN/login" > /dev/null 2>&1; then
            log "✅ Cloudflare Tunnel is healthy (https://$DOMAIN)"
        else
            warning "⚠️ Cloudflare Tunnel not responding (https://$DOMAIN)"
        fi
    fi
    
    # Check database
    if docker-compose -f docker-compose.cloudflare.yml exec -T postgres pg_isready -U botpanel > /dev/null 2>&1; then
        log "✅ PostgreSQL is healthy"
    else
        error "❌ PostgreSQL is not ready"
    fi
    
    # Check Redis
    if docker-compose -f docker-compose.cloudflare.yml exec -T redis redis-cli ping > /dev/null 2>&1; then
        log "✅ Redis is healthy"
    else
        error "❌ Redis is not responding"
    fi
    
    # Check Bot Redis
    if docker-compose -f docker-compose.cloudflare.yml exec -T bot-redis redis-cli ping > /dev/null 2>&1; then
        log "✅ Bot Redis is healthy"
    else
        warning "⚠️ Bot Redis is not responding"
    fi
}

# Show status
show_status() {
    info "Service status:"
    docker-compose -f docker-compose.cloudflare.yml ps
    
    echo ""
    info "Cloudflare Tunnel status:"
    sudo systemctl status "cloudflared-botpanel-tunnel.service" --no-pager -l
    
    echo ""
    info "Resource usage:"
    docker stats --no-stream --format "table {{.Container}}\t{{.CPUPerc}}\t{{.MemUsage}}\t{{.NetIO}}"
    
    echo ""
    info "Access URLs:"
    echo "Local: http://localhost:$LOCAL_PORT"
    if [[ -n "$DOMAIN" ]] && [[ "$DOMAIN" != "botpanel.yourdomain.com" ]]; then
        echo "Cloudflare: https://$DOMAIN"
    fi
    echo "Grafana: http://localhost:9090"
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
    info "Updating Bot Panel with Cloudflare Tunnel..."
    
    create_backup
    deploy
    cleanup
    
    log "Update completed"
}

# Test deployment
test_deployment() {
    info "Testing deployment..."
    
    # Test local access
    if curl -f http://localhost:$LOCAL_PORT/login > /dev/null 2>&1; then
        log "✅ Local access working"
    else
        error "❌ Local access failed"
    fi
    
    # Test Cloudflare Tunnel
    if [[ -n "$DOMAIN" ]] && [[ "$DOMAIN" != "botpanel.yourdomain.com" ]]; then
        if curl -f "https://$DOMAIN/login" > /dev/null 2>&1; then
            log "✅ Cloudflare Tunnel working"
        else
            warning "⚠️ Cloudflare Tunnel not accessible"
        fi
    fi
    
    # Test API endpoints
    if curl -f http://localhost:$LOCAL_PORT/api/stats > /dev/null 2>&1; then
        log "✅ API endpoints working"
    else
        warning "⚠️ API endpoints not responding"
    fi
    
    # Test bot deployment system
    if docker-compose -f docker-compose.cloudflare.yml exec bot-deployer python -c "import docker; docker.from_env().ping()" > /dev/null 2>&1; then
        log "✅ Bot deployment system working"
    else
        warning "⚠️ Bot deployment system not responding"
    fi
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
    docker-compose -f docker-compose.cloudflare.yml down
    sudo systemctl stop "cloudflared-botpanel-tunnel.service" || true
    
    # Restore backup
    tar xzf "$BACKUP_FILE" -C /
    
    # Start services
    docker-compose -f docker-compose.cloudflare.yml up -d
    sudo systemctl start "cloudflared-botpanel-tunnel.service" || true
    
    log "Rollback completed"
}

# Monitor function
monitor() {
    info "Starting monitoring mode..."
    
    while true; do
        clear
        echo "=== Bot Panel Monitoring ==="
        echo "Time: $(date)"
        echo ""
        
        # Service status
        echo "=== Services ==="
        docker-compose -f docker-compose.cloudflare.yml ps --format "table {{.Name}}\t{{.Status}}\t{{.Ports}}"
        
        echo ""
        echo "=== Cloudflare Tunnel ==="
        if systemctl is-active --quiet "cloudflared-botpanel-tunnel.service"; then
            echo "✅ Cloudflare Tunnel: Active"
        else
            echo "❌ Cloudflare Tunnel: Inactive"
        fi
        
        echo ""
        echo "=== Resource Usage ==="
        docker stats --no-stream --format "table {{.Container}}\t{{.CPUPerc}}\t{{.MemUsage}}"
        
        echo ""
        echo "=== URLs ==="
        echo "Local: http://localhost:$LOCAL_PORT"
        if [[ -n "$DOMAIN" ]] && [[ "$DOMAIN" != "botpanel.yourdomain.com" ]]; then
            echo "Cloudflare: https://$DOMAIN"
        fi
        
        sleep 10
    done
}

# Main function
main() {
    case "${1:-deploy}" in
        "deploy")
            check_root
            check_dependencies
            setup_environment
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
        "test")
            test_deployment
            ;;
        "monitor")
            monitor
            ;;
        *)
            echo "Usage: $0 {deploy|update|rollback|backup|status|cleanup|health|test|monitor}"
            echo ""
            echo "Commands:"
            echo "  deploy   - Deploy the application with Cloudflare Tunnel"
            echo "  update   - Update the application with backup"
            echo "  rollback - Rollback to a backup file"
            echo "  backup   - Create a backup"
            echo "  status   - Show service status"
            echo "  cleanup  - Clean up unused Docker resources"
            echo "  health   - Check service health"
            echo "  test     - Test deployment functionality"
            echo "  monitor  - Real-time monitoring mode"
            echo ""
            echo "Environment variables:"
            echo "  DOMAIN  - Your domain (ex: botpanel.yourdomain.com)"
            echo "  LOCAL_PORT - Local port (default: 8080)"
            exit 1
            ;;
    esac
}

# Run main function
main "$@"

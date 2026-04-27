#!/bin/bash

# Cloudflare Tunnel Setup Script for Bot Panel
# Configuration sécurisée avec tunnel pour localhost:8080

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
TUNNEL_NAME="botpanel-tunnel"
DOMAIN="${DOMAIN:-botpanel.yourdomain.com}"
LOCAL_PORT="8080"

# Logging function
log() {
    echo -e "${GREEN}[$(date +'%Y-%m-%d %H:%M:%S')]${NC} $1"
}

error() {
    echo -e "${RED}[$(date +'%Y-%m-%d %H:%M:%S')] ERROR:${NC} $1"
    exit 1
}

warning() {
    echo -e "${YELLOW}[$(date +'%Y-%m-%d %H:%M:%S')] WARNING:${NC} $1"
}

info() {
    echo -e "${BLUE}[$(date +'%Y-%m-%d %H:%M:%S')] INFO:${NC} $1"
}

# Check if cloudflared is installed
check_cloudflared() {
    if ! command -v cloudflared &> /dev/null; then
        info "Installation de cloudflared..."
        
        # Detect OS and architecture
        OS=$(uname -s | tr '[:upper:]' '[:lower:]')
        ARCH=$(uname -m)
        
        case $ARCH in
            x86_64) ARCH="amd64" ;;
            aarch64|arm64) ARCH="arm64" ;;
            armv7l) ARCH="arm" ;;
            *) error "Architecture non supportée: $ARCH" ;;
        esac
        
        # Download cloudflared
        DOWNLOAD_URL="https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-${OS}-${ARCH}"
        
        if [[ "$OS" == "linux" ]]; then
            sudo wget -O /usr/local/bin/cloudflared "$DOWNLOAD_URL"
            sudo chmod +x /usr/local/bin/cloudflared
        else
            wget -O cloudflared "$DOWNLOAD_URL"
            chmod +x cloudflared
            sudo mv cloudflared /usr/local/bin/
        fi
        
        log "cloudflared installé"
    else
        log "cloudflared déjà installé"
    fi
}

# Login to Cloudflare
cloudflare_login() {
    info "Connexion à Cloudflare..."
    
    # Check if already logged in
    if cloudflared tunnel list >/dev/null 2>&1; then
        log "Déjà connecté à Cloudflare"
        return
    fi
    
    # Login
    cloudflared tunnel login
    
    log "Connexion à Cloudflare réussie"
}

# Create tunnel
create_tunnel() {
    info "Création du tunnel: $TUNNEL_NAME"
    
    # Check if tunnel already exists
    if cloudflared tunnel list | grep -q "$TUNNEL_NAME"; then
        warning "Le tunnel $TUNNEL_NAME existe déjà"
        return
    fi
    
    # Create tunnel
    cloudflared tunnel create "$TUNNEL_NAME"
    
    # Get tunnel UUID
    TUNNEL_UUID=$(cloudflared tunnel info "$TUNNEL_NAME" | grep "uuid" | awk '{print $2}')
    
    log "Tunnel créé avec UUID: $TUNNEL_UUID"
}

# Create DNS record
create_dns_record() {
    info "Création de l'enregistrement DNS: $DOMAIN"
    
    # Get tunnel UUID
    TUNNEL_UUID=$(cloudflared tunnel info "$TUNNEL_NAME" | grep "uuid" | awk '{print $2}')
    
    # Create DNS record
    cloudflared tunnel route dns "$TUNNEL_UUID" "$DOMAIN"
    
    log "Enregistrement DNS créé: $DOMAIN -> $TUNNEL_UUID"
}

# Create tunnel configuration
create_tunnel_config() {
    info "Création de la configuration du tunnel..."
    
    # Create config directory
    mkdir -p ~/.cloudflared
    mkdir -p ./cloudflare
    
    # Generate config file
    cat > ~/.cloudflared/config.yml << EOF
tunnel: $TUNNEL_NAME
credentials-file: ~/.cloudflared/$TUNNEL_UUID.json

ingress:
  - hostname: $DOMAIN
    service: http://localhost:$LOCAL_PORT
  - service: http_status:404
EOF
    
    # Copy to project directory
    cp ~/.cloudflared/config.yml ./cloudflare/config.yml
    
    log "Configuration du tunnel créée"
}

# Generate tunnel token
generate_tunnel_token() {
    info "Génération du tunnel token..."
    
    # Generate token
    TOKEN=$(cloudflared tunnel token "$TUNNEL_NAME")
    
    # Save to .env file
    if [[ -f .env ]]; then
        # Update existing .env
        if grep -q "CLOUDFLARE_TUNNEL_TOKEN=" .env; then
            sed -i "s/CLOUDFLARE_TUNNEL_TOKEN=.*/CLOUDFLARE_TUNNEL_TOKEN=$TOKEN/" .env
        else
            echo "CLOUDFLARE_TUNNEL_TOKEN=$TOKEN" >> .env
        fi
    else
        # Create new .env
        cat > .env << EOF
CLOUDFLARE_TUNNEL_TOKEN=$TOKEN
CLOUDFLARE_DOMAIN=https://$DOMAIN
EOF
    fi
    
    log "Tunnel token généré et sauvegardé dans .env"
    
    # Display token for manual use
    echo ""
    info "Tunnel Token (copiez-le pour utilisation manuelle):"
    echo "$TOKEN"
    echo ""
}

# Update docker-compose file
update_docker_compose() {
    info "Mise à jour de docker-compose.cloudflare.yml..."
    
    # Update environment variables
    sed -i "s/CLOUDFLARE_TUNNEL_TOKEN=.*/CLOUDFLARE_TUNNEL_TOKEN=$(grep CLOUDFLARE_TUNNEL_TOKEN .env | cut -d'=' -f2)/" docker-compose.cloudflare.yml
    sed -i "s/CLOUDFLARE_DOMAIN=.*/CLOUDFLARE_DOMAIN=$(grep CLOUDFLARE_DOMAIN .env | cut -d'=' -f2)/" docker-compose.cloudflare.yml
    
    log "Docker Compose mis à jour"
}

# Test tunnel
test_tunnel() {
    info "Test du tunnel..."
    
    # Start cloudflared in background for testing
    cloudflared tunnel run --token "$(grep CLOUDFLARE_TUNNEL_TOKEN .env | cut -d'=' -f2)" &
    CLOUDFLARED_PID=$!
    
    # Wait for tunnel to start
    sleep 10
    
    # Test connection
    if curl -f "https://$DOMAIN/login" >/dev/null 2>&1; then
        log "✅ Tunnel fonctionnel: https://$DOMAIN"
    else
        error "❌ Tunnel non fonctionnel"
    fi
    
    # Stop cloudflared
    kill $CLOUDFLARED_PID 2>/dev/null || true
}

# Create systemd service
create_systemd_service() {
    info "Création du service systemd pour Cloudflare Tunnel..."
    
    SERVICE_FILE="/etc/systemd/system/cloudflared-$TUNNEL_NAME.service"
    
    sudo tee "$SERVICE_FILE" > /dev/null << EOF
[Unit]
Description=Cloudflare Tunnel for $TUNNEL_NAME
After=network.target

[Service]
Type=simple
User=$USER
ExecStart=$(which cloudflared) tunnel run --token $(grep CLOUDFLARE_TUNNEL_TOKEN .env | cut -d'=' -f2)
Restart=always
RestartSec=10

[Install]
WantedBy=multi-user.target
EOF
    
    # Reload systemd and enable service
    sudo systemctl daemon-reload
    sudo systemctl enable "cloudflared-$TUNNEL_NAME.service"
    
    log "Service systemd créé et activé"
}

# Start services
start_services() {
    info "Démarrage des services..."
    
    # Start Bot Panel
    if [[ -f docker-compose.cloudflare.yml ]]; then
        docker-compose -f docker-compose.cloudflare.yml up -d
        log "Bot Panel démarré"
    else
        error "docker-compose.cloudflare.yml non trouvé"
    fi
    
    # Start Cloudflare Tunnel
    sudo systemctl start "cloudflared-$TUNNEL_NAME.service"
    log "Cloudflare Tunnel démarré"
    
    # Wait for services to be ready
    sleep 30
    
    # Test connection
    if curl -f "https://$DOMAIN/login" >/dev/null 2>&1; then
        log "✅ Services démarrés et accessibles: https://$DOMAIN"
    else
        warning "Services démarrés mais connexion non vérifiée"
    fi
}

# Show status
show_status() {
    info "Statut des services:"
    
    echo ""
    echo "=== Cloudflare Tunnel ==="
    sudo systemctl status "cloudflared-$TUNNEL_NAME.service" --no-pager -l
    
    echo ""
    echo "=== Docker Containers ==="
    docker-compose -f docker-compose.cloudflare.yml ps
    
    echo ""
    echo "=== Accès Web ==="
    echo "Bot Panel: https://$DOMAIN"
    echo "Local: http://localhost:$LOCAL_PORT"
}

# Stop services
stop_services() {
    info "Arrêt des services..."
    
    # Stop Cloudflare Tunnel
    sudo systemctl stop "cloudflared-$TUNNEL_NAME.service"
    
    # Stop Bot Panel
    docker-compose -f docker-compose.cloudflare.yml down
    
    log "Services arrêtés"
}

# Cleanup
cleanup() {
    info "Nettoyage..."
    
    # Stop and disable service
    sudo systemctl stop "cloudflared-$TUNNEL_NAME.service" 2>/dev/null || true
    sudo systemctl disable "cloudflared-$TUNNEL_NAME.service" 2>/dev/null || true
    
    # Remove service file
    sudo rm -f "/etc/systemd/system/cloudflared-$TUNNEL_NAME.service"
    sudo systemctl daemon-reload
    
    # Delete tunnel
    if cloudflared tunnel list | grep -q "$TUNNEL_NAME"; then
        cloudflared tunnel delete "$TUNNEL_NAME" -f
    fi
    
    # Remove config files
    rm -rf ~/.cloudflared
    rm -rf ./cloudflare
    
    log "Nettoyage complété"
}

# Main function
main() {
    case "${1:-setup}" in
        "setup")
            check_cloudflared
            cloudflare_login
            create_tunnel
            create_dns_record
            create_tunnel_config
            generate_tunnel_token
            update_docker_compose
            create_systemd_service
            start_services
            show_status
            ;;
        "start")
            start_services
            show_status
            ;;
        "stop")
            stop_services
            ;;
        "restart")
            stop_services
            sleep 5
            start_services
            show_status
            ;;
        "status")
            show_status
            ;;
        "test")
            test_tunnel
            ;;
        "cleanup")
            cleanup
            ;;
        "token")
            generate_tunnel_token
            ;;
        *)
            echo "Usage: $0 {setup|start|stop|restart|status|test|cleanup|token}"
            echo ""
            echo "Commands:"
            echo "  setup    - Configuration complète du tunnel"
            echo "  start    - Démarrer les services"
            echo "  stop     - Arrêter les services"
            echo "  restart  - Redémarrer les services"
            echo "  status   - Afficher le statut"
            echo "  test     - Tester la connexion"
            echo "  cleanup  - Nettoyer la configuration"
            echo "  token    - Générer un nouveau token"
            echo ""
            echo "Environment variables:"
            echo "  DOMAIN   - Votre domaine (ex: botpanel.yourdomain.com)"
            echo "  LOCAL_PORT - Port local (défaut: 8080)"
            exit 1
            ;;
    esac
}

# Run main function
main "$@"

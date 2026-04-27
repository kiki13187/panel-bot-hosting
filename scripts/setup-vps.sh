#!/bin/bash

# VPS Setup Script for Bot Panel
# Installs Docker, Nginx, SSL, and other dependencies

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
USER="botpanel"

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

# Check if running as root
check_root() {
    if [[ $EUID -ne 0 ]]; then
        error "This script must be run as root"
    fi
}

# Update system
update_system() {
    info "Updating system packages..."
    
    # Detect OS
    if [[ -f /etc/debian_version ]]; then
        # Debian/Ubuntu
        apt update && apt upgrade -y
        apt install -y curl wget git unzip htop vim nano ufw
    elif [[ -f /etc/redhat-release ]]; then
        # CentOS/RHEL
        yum update -y
        yum install -y curl wget git unzip htop vim nano firewalld
    else
        error "Unsupported operating system"
    fi
    
    log "System updated"
}

# Install Docker
install_docker() {
    info "Installing Docker..."
    
    if command -v docker &> /dev/null; then
        log "Docker already installed"
        return
    fi
    
    # Install Docker based on OS
    if [[ -f /etc/debian_version ]]; then
        # Debian/Ubuntu
        apt install -y apt-transport-https ca-certificates gnupg lsb-release
        
        # Add Docker's official GPG key
        curl -fsSL https://download.docker.com/linux/ubuntu/gpg | gpg --dearmor -o /usr/share/keyrings/docker-archive-keyring.gpg
        
        # Add Docker repository
        echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/docker-archive-keyring.gpg] https://download.docker.com/linux/ubuntu $(lsb_release -cs) stable" | tee /etc/apt/sources.list.d/docker.list > /dev/null
        
        # Install Docker
        apt update
        apt install -y docker-ce docker-ce-cli containerd.io docker-compose-plugin
    elif [[ -f /etc/redhat-release ]]; then
        # CentOS/RHEL
        yum install -y yum-utils
        yum-config-manager --add-repo https://download.docker.com/linux/centos/docker-ce.repo
        yum install -y docker-ce docker-ce-cli containerd.io docker-compose-plugin
    fi
    
    # Start and enable Docker
    systemctl start docker
    systemctl enable docker
    
    # Add user to docker group
    usermod -aG docker $USER
    
    log "Docker installed and started"
}

# Install Docker Compose
install_docker_compose() {
    info "Installing Docker Compose..."
    
    if command -v docker-compose &> /dev/null; then
        log "Docker Compose already installed"
        return
    fi
    
    # Install Docker Compose
    curl -L "https://github.com/docker/compose/releases/latest/download/docker-compose-$(uname -s)-$(uname -m)" -o /usr/local/bin/docker-compose
    chmod +x /usr/local/bin/docker-compose
    
    log "Docker Compose installed"
}

# Install Nginx
install_nginx() {
    info "Installing Nginx..."
    
    if command -v nginx &> /dev/null; then
        log "Nginx already installed"
        return
    fi
    
    if [[ -f /etc/debian_version ]]; then
        apt install -y nginx
    elif [[ -f /etc/redhat-release ]]; then
        yum install -y nginx
    fi
    
    # Start and enable Nginx
    systemctl start nginx
    systemctl enable nginx
    
    log "Nginx installed and started"
}

# Install Certbot for SSL
install_certbot() {
    info "Installing Certbot for SSL certificates..."
    
    if command -v certbot &> /dev/null; then
        log "Certbot already installed"
        return
    fi
    
    if [[ -f /etc/debian_version ]]; then
        apt install -y certbot python3-certbot-nginx
    elif [[ -f /etc/redhat-release ]]; then
        yum install -y certbot python3-certbot-nginx
    fi
    
    log "Certbot installed"
}

# Create user
create_user() {
    info "Creating botpanel user..."
    
    if id "$USER" &>/dev/null; then
        log "User $USER already exists"
        return
    fi
    
    useradd -m -s /bin/bash "$USER"
    usermod -aG sudo "$USER"
    usermod -aG docker "$USER"
    
    # Create directories
    mkdir -p "/opt/$PROJECT_NAME"
    mkdir -p "/opt/backups/$PROJECT_NAME"
    chown -R "$USER:$USER" "/opt/$PROJECT_NAME"
    chown -R "$USER:$USER" "/opt/backups/$PROJECT_NAME"
    
    log "User $USER created"
}

# Setup firewall
setup_firewall() {
    info "Setting up firewall..."
    
    if [[ -f /etc/debian_version ]]; then
        # UFW for Ubuntu/Debian
        ufw --force reset
        ufw default deny incoming
        ufw default allow outgoing
        ufw allow ssh
        ufw allow 80/tcp
        ufw allow 443/tcp
        ufw --force enable
    elif [[ -f /etc/redhat-release ]]; then
        # Firewalld for CentOS/RHEL
        systemctl start firewalld
        systemctl enable firewalld
        firewall-cmd --permanent --add-service=ssh
        firewall-cmd --permanent --add-service=http
        firewall-cmd --permanent --add-service=https
        firewall-cmd --reload
    fi
    
    log "Firewall configured"
}

# Setup SSL certificates
setup_ssl() {
    info "Setting up SSL certificates..."
    
    # Create SSL directory
    mkdir -p "./docker/ssl"
    
    # Check if domain is set
    if [[ "$DOMAIN" == "botpanel.yourdomain.com" ]]; then
        warning "Using self-signed certificate. Please set DOMAIN environment variable for production."
        
        # Generate self-signed certificate
        openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
            -keyout "./docker/ssl/key.pem" \
            -out "./docker/ssl/cert.pem" \
            -subj "/C=US/ST=State/L=City/O=Organization/CN=$DOMAIN"
    else
        # Request Let's Encrypt certificate
        if certbot --nginx --non-interactive --agree-tos --email "$EMAIL" -d "$DOMAIN"; then
            log "Let's Encrypt certificate obtained"
            
            # Copy certificates to Docker SSL directory
            cp "/etc/letsencrypt/live/$DOMAIN/fullchain.pem" "./docker/ssl/cert.pem"
            cp "/etc/letsencrypt/live/$DOMAIN/privkey.pem" "./docker/ssl/key.pem"
            
            # Setup auto-renewal
            echo "0 12 * * * /usr/bin/certbot renew --quiet" | crontab -
        else
            warning "Failed to obtain Let's Encrypt certificate, using self-signed"
            
            # Generate self-signed certificate as fallback
            openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
                -keyout "./docker/ssl/key.pem" \
                -out "./docker/ssl/cert.pem" \
                -subj "/C=US/ST=State/L=City/O=Organization/CN=$DOMAIN"
        fi
    fi
    
    log "SSL certificates setup completed"
}

# Setup monitoring
setup_monitoring() {
    info "Setting up monitoring..."
    
    # Create monitoring directories
    mkdir -p "./docker/grafana/provisioning/datasources"
    mkdir -p "./docker/grafana/provisioning/dashboards"
    
    # Create Grafana datasource configuration
    cat > "./docker/grafana/provisioning/datasources/prometheus.yml" << EOF
apiVersion: 1

datasources:
  - name: Prometheus
    type: prometheus
    access: proxy
    url: http://prometheus:9090
    isDefault: true
    editable: true
EOF
    
    log "Monitoring setup completed"
}

# Setup log rotation
setup_logrotate() {
    info "Setting up log rotation..."
    
    cat > "/etc/logrotate.d/$PROJECT_NAME" << EOF
/var/log/$PROJECT_NAME/*.log {
    daily
    missingok
    rotate 52
    compress
    delaycompress
    notifempty
    create 644 root root
    postrotate
        docker-compose -f /opt/$PROJECT_NAME/docker-compose.prod.yml restart nginx
    endscript
}
EOF
    
    log "Log rotation setup completed"
}

# Setup cron jobs
setup_cron() {
    info "Setting up cron jobs..."
    
    # Create backup cron job
    (crontab -l 2>/dev/null; echo "0 2 * * * /opt/$PROJECT_NAME/scripts/deploy.sh backup") | crontab -
    
    # Create health check cron job
    (crontab -l 2>/dev/null; echo "*/5 * * * * /opt/$PROJECT_NAME/scripts/deploy.sh health") | crontab -
    
    # Create cleanup cron job
    (crontab -l 2>/dev/null; echo "0 3 * * 0 /opt/$PROJECT_NAME/scripts/deploy.sh cleanup") | crontab -
    
    log "Cron jobs setup completed"
}

# Optimize system
optimize_system() {
    info "Optimizing system..."
    
    # Increase file limits
    echo "* soft nofile 65536" >> /etc/security/limits.conf
    echo "* hard nofile 65536" >> /etc/security/limits.conf
    
    # Optimize network settings
    cat >> /etc/sysctl.conf << EOF
# Network optimization for Docker
net.core.rmem_max = 16777216
net.core.wmem_max = 16777216
net.ipv4.tcp_rmem = 4096 87380 16777216
net.ipv4.tcp_wmem = 4096 65536 16777216
net.ipv4.tcp_congestion_control = bbr
EOF
    
    sysctl -p
    
    # Optimize Docker daemon
    mkdir -p /etc/docker
    cat > /etc/docker/daemon.json << EOF
{
  "log-driver": "json-file",
  "log-opts": {
    "max-size": "10m",
    "max-file": "3"
  },
  "storage-driver": "overlay2",
  "storage-opts": [
    "overlay2.override_kernel_check=true"
  ],
  "default-ulimits": {
    "nofile": {
      "Name": "nofile",
      "Hard": 65536,
      "Soft": 65536
    }
  }
}
EOF
    
    systemctl restart docker
    
    log "System optimization completed"
}

# Main function
main() {
    info "Starting VPS setup for Bot Panel..."
    
    check_root
    update_system
    install_docker
    install_docker_compose
    install_nginx
    install_certbot
    create_user
    setup_firewall
    setup_ssl
    setup_monitoring
    setup_logrotate
    setup_cron
    optimize_system
    
    log "VPS setup completed successfully!"
    echo ""
    log "Next steps:"
    echo "1. Copy the Bot Panel files to /opt/$PROJECT_NAME"
    echo "2. Edit the .env file with your configuration"
    echo "3. Run: cd /opt/$PROJECT_NAME && ./scripts/deploy.sh"
    echo ""
    log "Your Bot Panel will be available at: https://$DOMAIN"
    log "Grafana dashboard: https://$DOMAIN/grafana (admin: admin123)"
}

# Run main function
main "$@"

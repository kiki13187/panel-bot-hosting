# 🤖 Bot Panel - Interface Pterodactyl avec Docker & NPM

Panel web moderne pour gérer des bots Discord **Python** avec une interface inspirée de Pterodactyl. Setup Docker complet avec Nginx, SSL, monitoring et déploiement automatisé.

## ✨ Fonctionnalités

- 🎨 **Interface moderne** inspirée de Pterodactyl avec glassmorphism et animations fluides
- 🚀 **Console live** (PM2 ou Docker logs) avec WebSocket temps réel
- 📁 **Gestionnaire de fichiers** avancé (éditeur, upload/download, navigation)
- 👥 **Multi-clients** avec rôles `admin` / `user` et quotas configurables
- 🏢 **Branding personnalisé** (logo, nom, tagline organisation)
- ⚙️ **Limites ressources** (RAM/CPU/Disque) par bot avec monitoring
- 🤖 **Templates bots** (discord.py: basic, slash, modération, économie)
- 🧠 **AI intégré** (Mistral) pour génération automatique de fichiers
- 📊 **Monitoring avancé** (Prometheus + Grafana)
- 🔒 **Sécurité renforcée** (SSL, reverse proxy, rate limiting)

## 🐳 Architecture Docker

### Services inclus:
- **PostgreSQL 15** - Base de données principale
- **Redis 7** - Cache et sessions
- **Nginx** - Reverse proxy avec SSL/TLS
- **Bot Panel** - Application Flask/Python
- **Prometheus** - Métriques et monitoring
- **Grafana** - Tableaux de bord
- **Watchtower** - Mises à jour automatiques

## 🚀 Installation Rapide (VPS)

### 1. Prérequis
- Debian 12 / Ubuntu 22.04+ (accès root/sudo)
- Domaine configuré (optionnel mais recommandé)
- Docker & Docker Compose

### 2. Setup Automatisé
```bash
# Cloner le projet
git clone <repository-url> pterodactylV6
cd pterodactylV6

# Configurer le domaine (optionnel)
export DOMAIN=botpanel.yourdomain.com
export EMAIL=admin@yourdomain.com

# Setup VPS complet
chmod +x scripts/setup-vps.sh
sudo ./scripts/setup-vps.sh
```

### 3. Déploiement
```bash
# Copier les fichiers sur le VPS
scp -r . user@your-vps:/opt/botpanel/

# Se connecter et déployer
ssh user@your-vps
cd /opt/botpanel
chmod +x scripts/deploy.sh
./scripts/deploy.sh
```

## 📋 Configuration

### Variables d'environnement (`.env`)
```bash
# Base de données
DB_PASSWORD=votre_mot_de_passe_secure
DATABASE_URL=postgresql://botpanel:votre_mot_de_passe@postgres:5432/botpanel

# Redis
REDIS_PASSWORD=votre_redis_password
REDIS_URL=redis://:votre_redis_password@redis:6379/0

# Application
SECRET_KEY=votre_secret_key_tres_long
FORCE_HTTPS=true
DOMAIN=botpanel.yourdomain.com
CLIENT_BOT_QUOTA=5

# Monitoring
GRAFANA_PASSWORD=votre_password_grafana
```

### NPM & Frontend
```bash
# Installation dépendances
cd app
npm install

# Développement
npm run dev

# Build production
npm run build

# Optimisation
npm run minify
npm run optimize-css
```

## 🌐 Accès Web

- **Panel principal**: `https://botpanel.yourdomain.com`
- **Grafana**: `https://botpanel.yourdomain.com/grafana`
- **Prometheus**: `http://your-vps:9090`

### Identifiants par défaut:
- **Admin**: `admin` / `admin123` (changer après premier login)
- **Grafana**: `admin` / (défini dans `.env`)

## 🛠️ Commandes Utiles

### Docker Compose
```bash
# Démarrer tous les services
docker-compose -f docker-compose.prod.yml up -d

# Voir les logs
docker-compose -f docker-compose.prod.yml logs -f botpanel

# Arrêter les services
docker-compose -f docker-compose.prod.yml down

# Mettre à jour
docker-compose -f docker-compose.prod.yml pull && docker-compose -f docker-compose.prod.yml up -d
```

### Scripts de déploiement
```bash
# Déploiement complet
./scripts/deploy.sh deploy

# Mise à jour avec backup
./scripts/deploy.sh update

# Créer backup
./scripts/deploy.sh backup

# Vérifier santé
./scripts/deploy.sh health

# Nettoyer ressources
./scripts/deploy.sh cleanup

# Rollback
./scripts/deploy.sh rollback backup-20231201-120000.tar.gz
```

## 📊 Monitoring & Alertes

### Grafana Dashboards
- **System Overview** - CPU, RAM, disque, réseau
- **Application Metrics** - Requêtes, erreurs, performance
- **Bot Statistics** - Nombre de bots, status, ressources
- **Database Performance** - PostgreSQL queries et connexions

### Alertes Prometheus
- Services down
- Haute utilisation CPU/RAM
- Erreurs applicatives
- Espace disque faible

## 🔒 Sécurité

### Configuration SSL
```bash
# Certificat Let's Encrypt automatique
DOMAIN=botpanel.yourdomain.com ./scripts/setup-vps.sh

# Ou certificat auto-signé pour développement
openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
  -keyout docker/ssl/key.pem \
  -out docker/ssl/cert.pem
```

### Firewall
```bash
# Ports ouverts automatiquement
- 80/tcp (HTTP → HTTPS redirect)
- 443/tcp (HTTPS)
- 22/tcp (SSH)

# Rate limiting Nginx
- API: 10 req/s
- Login: 5 req/min
```

## 🤖 Gestion des Bots

### Templates disponibles
- `discord-py-basic` - Bot simple avec commandes préfixes
- `discord-py-slash` - Bot avec commandes slash
- `discord-py-moderation` - Bot de modération
- `discord-py-economy` - Bot avec système économique

### Création de bot
1. **Interface web**: Panel → "Créer un bot"
2. **API**: `POST /api/bots`
3. **Configuration**: Token, type, port, ressources

### Limites par défaut
- **RAM**: 256MB (configurable 64MB-16GB)
- **CPU**: 50% (configurable 5%-400%)
- **Disque**: 1GB (configurable 128MB+)
- **Bots par utilisateur**: 3 (configurable)

## 📁 Structure des Fichiers

```
pterodactylV6/
├── app/                    # Application Flask
│   ├── bot_panel/         # Code principal
│   ├── static/            # Assets frontend
│   ├── templates/         # Templates Jinja2
│   └── package.json       # Configuration NPM
├── docker/                 # Configuration Docker
│   ├── nginx/            # Nginx reverse proxy
│   ├── postgres/         # Init database
│   └── ssl/              # Certificats SSL
├── scripts/               # Scripts de déploiement
│   ├── deploy.sh         # Déploiement automatisé
│   └── setup-vps.sh      # Setup VPS complet
├── docker-compose.yml     # Services développement
├── docker-compose.prod.yml # Services production
├── Dockerfile             # Build application
└── .env.example          # Variables d'environnement
```

## 🔄 CI/CD

### GitHub Actions (exemple)
```yaml
name: Deploy Bot Panel
on:
  push:
    branches: [main]
jobs:
  deploy:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v3
      - name: Deploy to VPS
        run: |
          scp -r . user@vps:/opt/botpanel/
          ssh user@vps "cd /opt/botpanel && ./scripts/deploy.sh update"
```

## 🐛 Dépannage

### Problèmes communs
```bash
# Vérifier les logs
docker-compose -f docker-compose.prod.yml logs botpanel

# Redémarrer un service
docker-compose -f docker-compose.prod.yml restart botpanel

# Vérifier l'espace disque
df -h

# Vérifier l'utilisation mémoire
docker stats

# Nettoyer Docker
docker system prune -a
```

### Ports et services
- **Bot Panel**: 5000 (interne)
- **Nginx**: 80, 443 (externe)
- **PostgreSQL**: 5432 (interne)
- **Redis**: 6379 (interne)
- **Prometheus**: 9090 (interne)
- **Grafana**: 3000 (interne)

## 📈 Performance

### Optimisations
- **Gunicorn** avec 4 workers
- **Nginx** gzip et cache
- **Redis** pour les sessions
- **PostgreSQL** avec indexes optimisés
- **Docker** multi-stage build

### Monitoring
- **Uptime** automatique
- **Alertes** email/Slack
- **Backups** quotidiens
- **Updates** automatiques (Watchtower)

## 🤝 Support

### Documentation complète
- [Guide d'installation](docs/installation.md)
- [Guide utilisateur](docs/user-guide.md)
- [API Reference](docs/api.md)
- [Dépannage](docs/troubleshooting.md)

### Communauté
- Issues GitHub pour rapports de bugs
- Discord pour support communautaire
- Wiki pour documentation avancée

---

**🚀 Bot Panel est maintenant production-ready avec monitoring, sécurité et déploiement automatisé !**

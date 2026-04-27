#!/usr/bin/env python3
"""
Bot Deployment Service
Gère le déploiement et le monitoring des bots Discord hébergés
"""

import os
import sys
import json
import time
import logging
import threading
import subprocess
import docker
from pathlib import Path
from typing import Dict, List, Optional, Any
import redis
import sqlite3
from datetime import datetime, timezone

# Configuration
logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s - %(name)s - %(levelname)s - %(message)s'
)
logger = logging.getLogger(__name__)

class BotDeployer:
    """Service de déploiement et gestion des bots Discord"""
    
    def __init__(self):
        self.docker_client = docker.from_env()
        self.redis_client = redis.Redis(
            host='bot-redis',
            port=6379,
            password=os.getenv('BOT_REDIS_PASSWORD', 'bot_redis_password_123'),
            decode_responses=True
        )
        self.deployment_path = Path(os.getenv('DEPLOYMENT_PATH', '/app/bot_deployments'))
        self.template_path = Path(os.getenv('TEMPLATE_PATH', '/app/bot_templates'))
        self.db_path = Path('/app/data/panel.db')
        
        # Créer les répertoires nécessaires
        self.deployment_path.mkdir(parents=True, exist_ok=True)
        self.template_path.mkdir(parents=True, exist_ok=True)
        
        # Démarrer les services
        self.start_services()
    
    def start_services(self):
        """Démarrer les services de monitoring et de gestion"""
        logger.info("Démarrage du service de déploiement de bots...")
        
        # Thread de monitoring
        monitor_thread = threading.Thread(target=self.monitoring_loop, daemon=True)
        monitor_thread.start()
        
        # Thread de nettoyage
        cleanup_thread = threading.Thread(target=self.cleanup_loop, daemon=True)
        cleanup_thread.start()
        
        # Thread de synchronisation Redis
        redis_thread = threading.Thread(target=self.redis_sync_loop, daemon=True)
        redis_thread.start()
        
        logger.info("Service de déploiement démarré")
    
    def create_bot_deployment(self, bot_id: int, bot_config: Dict[str, Any]) -> bool:
        """Créer un nouveau déploiement de bot"""
        try:
            deployment_dir = self.deployment_path / f"bot_{bot_id}"
            deployment_dir.mkdir(exist_ok=True)
            
            # Générer le Dockerfile pour le bot
            dockerfile_content = self.generate_dockerfile(bot_config)
            (deployment_dir / "Dockerfile").write_text(dockerfile_content)
            
            # Générer les fichiers du bot
            self.generate_bot_files(deployment_dir, bot_config)
            
            # Construire l'image Docker
            image_tag = f"botpanel/bot_{bot_id}:latest"
            self.build_docker_image(deployment_dir, image_tag)
            
            # Démarrer le conteneur
            container_name = f"bot_{bot_id}"
            self.start_bot_container(container_name, image_tag, bot_config)
            
            logger.info(f"Bot {bot_id} déployé avec succès")
            return True
            
        except Exception as e:
            logger.error(f"Erreur lors du déploiement du bot {bot_id}: {e}")
            return False
    
    def generate_dockerfile(self, bot_config: Dict[str, Any]) -> str:
        """Générer un Dockerfile pour le bot"""
        bot_type = bot_config.get('bot_type', 'discord-py-basic')
        
        dockerfile = f"""FROM python:3.11-slim

# Install system dependencies
RUN apt-get update && apt-get install -y \\
    git \\
    curl \\
    && rm -rf /var/lib/apt/lists/*

# Create app user
RUN useradd -m -u 1000 botuser

# Set working directory
WORKDIR /app

# Copy requirements
COPY requirements.txt .

# Install Python dependencies
RUN pip install --no-cache-dir -r requirements.txt

# Copy bot files
COPY . .

# Set permissions
RUN chown -R botuser:botuser /app

# Switch to non-root user
USER botuser

# Environment variables
ENV PYTHONPATH=/app
ENV PYTHONUNBUFFERED=1
ENV BOT_TOKEN={bot_config.get('token', '')}

# Health check
HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \\
    CMD python -c "import discord; print('Bot healthy')" || exit 1

# Start command
CMD ["python", "main.py"]
"""
        return dockerfile
    
    def generate_bot_files(self, deployment_dir: Path, bot_config: Dict[str, Any]):
        """Générer les fichiers du bot selon le template"""
        bot_type = bot_config.get('bot_type', 'discord-py-basic')
        bot_name = bot_config.get('name', f'bot_{bot_config.get("id", "unknown")}')
        token = bot_config.get('token', '')
        
        # Sélectionner le template
        template_file = self.template_path / f"{bot_type}.py"
        if not template_file.exists():
            template_file = self.template_path / "discord-py-basic.py"
        
        # Lire et personnaliser le template
        template_content = template_file.read_text()
        bot_content = template_content.replace(
            "{{BOT_NAME}}", bot_name
        ).replace(
            "{{BOT_TOKEN}}", token
        )
        
        # Écrire les fichiers du bot
        (deployment_dir / "main.py").write_text(bot_content)
        
        # Requirements.txt
        requirements = self.generate_requirements(bot_type)
        (deployment_dir / "requirements.txt").write_text(requirements)
        
        # .env file
        env_content = f"""DISCORD_TOKEN={token}
BOT_NAME={bot_name}
BOT_TYPE={bot_type}
"""
        (deployment_dir / ".env").write_text(env_content)
        
        logger.info(f"Fichiers du bot générés dans {deployment_dir}")
    
    def generate_requirements(self, bot_type: str) -> str:
        """Générer le requirements.txt selon le type de bot"""
        base_requirements = """discord.py>=2.3.0
python-dotenv>=1.0.0
flask>=2.3.0
requests>=2.31.0
"""
        
        type_requirements = {
            'discord-py-basic': base_requirements,
            'discord-py-slash': base_requirements + "discord-py>=2.3.0\n",
            'discord-py-moderation': base_requirements + "discord-py>=2.3.0\naiohttp>=3.8.0\n",
            'discord-py-economy': base_requirements + "discord-py>=2.3.0\nasyncpg>=0.28.0\n",
            'discord-py-music': base_requirements + "discord.py>=2.3.0\nPyNaCl>=1.5.0\nyoutube-dl>=2021.12.17\n"
        }
        
        return type_requirements.get(bot_type, base_requirements)
    
    def build_docker_image(self, build_context: Path, image_tag: str):
        """Construire l'image Docker du bot"""
        try:
            logger.info(f"Construction de l'image {image_tag}...")
            
            result, logs = self.docker_client.images.build(
                path=str(build_context),
                tag=image_tag,
                rm=True,
                forcerm=True
            )
            
            logger.info(f"Image {image_tag} construite avec succès")
            return True
            
        except Exception as e:
            logger.error(f"Erreur lors de la construction de l'image: {e}")
            raise
    
    def start_bot_container(self, container_name: str, image_tag: str, bot_config: Dict[str, Any]):
        """Démarrer le conteneur du bot"""
        try:
            # Arrêter le conteneur existant s'il y en a un
            self.stop_bot_container(container_name)
            
            # Configuration du conteneur
            container_config = {
                'image': image_tag,
                'name': container_name,
                'detach': True,
                'restart_policy': {"Name": "unless-stopped"},
                'environment': {
                    'BOT_TOKEN': bot_config.get('token', ''),
                    'BOT_NAME': bot_config.get('name', ''),
                    'BOT_TYPE': bot_config.get('bot_type', ''),
                    'REDIS_URL': f"redis://:{os.getenv('BOT_REDIS_PASSWORD', 'bot_redis_password_123')}@bot-redis:6379/0"
                },
                'volumes': [
                    f"{self.deployment_path / container_name}:/app/logs"
                ],
                'network': 'pterodactylV6_botpanel_network',
                'healthcheck': {
                    'test': ['CMD', 'python', '-c', 'import discord; print("Bot healthy")'],
                    'interval': 30000000000,  # 30 secondes en nanosecondes
                    'timeout': 10000000000,   # 10 secondes en nanosecondes
                    'retries': 3
                }
            }
            
            # Limiter les ressources si spécifié
            if bot_config.get('memory_limit_mb'):
                container_config['mem_limit'] = f"{bot_config['memory_limit_mb']}m"
            
            if bot_config.get('cpu_limit_percent'):
                # Convertir le pourcentage CPU en nano-cpus
                cpu_quota = int(bot_config['cpu_limit_percent'] * 10000)
                container_config['nano_cpus'] = cpu_quota
            
            # Démarrer le conteneur
            container = self.docker_client.containers.run(**container_config)
            
            logger.info(f"Conteneur {container_name} démarré (ID: {container.id[:12]})")
            return container
            
        except Exception as e:
            logger.error(f"Erreur lors du démarrage du conteneur {container_name}: {e}")
            raise
    
    def stop_bot_container(self, container_name: str):
        """Arrêter le conteneur du bot"""
        try:
            container = self.docker_client.containers.get(container_name)
            container.stop()
            container.remove()
            logger.info(f"Conteneur {container_name} arrêté et supprimé")
        except docker.errors.NotFound:
            pass  # Le conteneur n'existe pas
        except Exception as e:
            logger.error(f"Erreur lors de l'arrêt du conteneur {container_name}: {e}")
    
    def get_bot_status(self, bot_id: int) -> Dict[str, Any]:
        """Obtenir le statut d'un bot"""
        try:
            container_name = f"bot_{bot_id}"
            container = self.docker_client.containers.get(container_name)
            
            status = container.status.lower()
            health = container.attrs.get('State', {}).get('Health', {}).get('Status', 'unknown')
            
            # Obtenir les logs récents
            logs = container.logs(tail=50, timestamps=True).decode('utf-8')
            
            # Obtenir les statistiques
            stats = container.stats(stream=False)
            
            return {
                'status': status,
                'health': health,
                'uptime': container.attrs.get('State', {}).get('StartedAt'),
                'logs': logs,
                'stats': stats,
                'container_id': container.id[:12]
            }
            
        except docker.errors.NotFound:
            return {'status': 'not_found', 'health': 'unknown'}
        except Exception as e:
            logger.error(f"Erreur lors de l'obtention du statut du bot {bot_id}: {e}")
            return {'status': 'error', 'error': str(e)}
    
    def restart_bot(self, bot_id: int) -> bool:
        """Redémarrer un bot"""
        try:
            container_name = f"bot_{bot_id}"
            container = self.docker_client.containers.get(container_name)
            container.restart()
            
            logger.info(f"Bot {bot_id} redémarré")
            return True
            
        except Exception as e:
            logger.error(f"Erreur lors du redémarrage du bot {bot_id}: {e}")
            return False
    
    def monitoring_loop(self):
        """Boucle de monitoring des bots"""
        while True:
            try:
                # Obtenir la liste des bots depuis la base de données
                bots = self.get_bots_from_db()
                
                for bot in bots:
                    bot_id = bot['id']
                    status = self.get_bot_status(bot_id)
                    
                    # Mettre à jour le statut dans Redis
                    self.redis_client.set(f"bot:{bot_id}:status", json.dumps(status))
                    
                    # Vérifier si le bot est en erreur
                    if status.get('health') == 'unhealthy':
                        logger.warning(f"Bot {bot_id} est unhealthy, tentative de redémarrage...")
                        self.restart_bot(bot_id)
                
                time.sleep(30)  # Vérifier toutes les 30 secondes
                
            except Exception as e:
                logger.error(f"Erreur dans la boucle de monitoring: {e}")
                time.sleep(60)
    
    def cleanup_loop(self):
        """Boucle de nettoyage des ressources"""
        while True:
            try:
                # Nettoyer les images Docker non utilisées
                self.docker_client.images.prune()
                
                # Nettoyer les conteneurs arrêtés
                self.docker_client.containers.prune()
                
                logger.info("Nettoyage Docker effectué")
                time.sleep(3600)  # Nettoyer toutes les heures
                
            except Exception as e:
                logger.error(f"Erreur dans la boucle de nettoyage: {e}")
                time.sleep(3600)
    
    def redis_sync_loop(self):
        """Boucle de synchronisation avec Redis"""
        while True:
            try:
                # Écouter les commandes de déploiement
                pubsub = self.redis_client.pubsub()
                pubsub.subscribe('bot_deployments')
                
                for message in pubsub.listen():
                    if message['type'] == 'message':
                        try:
                            command = json.loads(message['data'])
                            self.handle_deployment_command(command)
                        except Exception as e:
                            logger.error(f"Erreur lors du traitement de la commande: {e}")
                
            except Exception as e:
                logger.error(f"Erreur dans la boucle Redis: {e}")
                time.sleep(10)
    
    def handle_deployment_command(self, command: Dict[str, Any]):
        """Gérer les commandes de déploiement"""
        action = command.get('action')
        bot_id = command.get('bot_id')
        
        if action == 'deploy':
            bot_config = command.get('config', {})
            self.create_bot_deployment(bot_id, bot_config)
        elif action == 'stop':
            self.stop_bot_container(f"bot_{bot_id}")
        elif action == 'restart':
            self.restart_bot(bot_id)
        elif action == 'status':
            status = self.get_bot_status(bot_id)
            self.redis_client.set(f"bot:{bot_id}:status", json.dumps(status))
    
    def get_bots_from_db(self) -> List[Dict[str, Any]]:
        """Obtenir la liste des bots depuis la base de données"""
        try:
            if not self.db_path.exists():
                return []
            
            with sqlite3.connect(self.db_path) as conn:
                conn.row_factory = sqlite3.Row
                cursor = conn.execute("SELECT * FROM bots")
                return [dict(row) for row in cursor.fetchall()]
                
        except Exception as e:
            logger.error(f"Erreur lors de la lecture de la base de données: {e}")
            return []

def main():
    """Point d'entrée principal"""
    try:
        deployer = BotDeployer()
        logger.info("Service de déploiement de bots démarré avec succès")
        
        # Garder le service en vie
        while True:
            time.sleep(60)
            
    except KeyboardInterrupt:
        logger.info("Arrêt du service de déploiement")
    except Exception as e:
        logger.error(f"Erreur fatale: {e}")
        sys.exit(1)

if __name__ == "__main__":
    main()

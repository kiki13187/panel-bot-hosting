#!/usr/bin/env python3
"""
Template pour un bot Discord avec commandes slash
Bot moderne utilisant uniquement les commandes slash (pas de préfixes)
"""

import discord
import os
import asyncio
import logging
from discord import app_commands
from discord.ext import commands
from dotenv import load_dotenv

# Configuration
load_dotenv()

# Logging
logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)

# Configuration du bot
intents = discord.Intents.default()
intents.guilds = True
intents.members = True

bot = commands.Bot(
    command_prefix='!',  # Non utilisé mais requis
    intents=intents,
    help_command=None,
    activity=discord.Activity(type=discord.ActivityType.listening, name="/help")
)

# Variables globales
BOT_NAME = "{{BOT_NAME}}"
BOT_TOKEN = "{{BOT_TOKEN}}"

@bot.event
async def on_ready():
    """Événement lorsque le bot est prêt"""
    logger.info(f'{bot.user.name} est connecté!')
    logger.info(f'Bot ID: {bot.user.id}')
    logger.info(f'Serveurs: {len(bot.guilds)}')
    
    # Synchroniser les commandes slash
    try:
        synced = await bot.tree.sync()
        logger.info(f'Synchronisé {len(synced)} commandes slash')
    except Exception as e:
        logger.error(f'Erreur synchronisation commandes slash: {e}')

@bot.event
async def on_guild_join(guild):
    """Événement lorsque le bot rejoint un serveur"""
    logger.info(f'Bot rejoint le serveur: {guild.name} (ID: {guild.id})')
    
    # Message de bienvenue
    if guild.system_channel:
        embed = discord.Embed(
            title="🤖 {{BOT_NAME}} est arrivé !",
            description=f"Merci d'avoir ajouté **{BOT_NAME}** à votre serveur !\n\n"
                       "Utilise `/help` pour voir toutes les commandes disponibles.",
            color=discord.Color.blue()
        )
        embed.add_field(name="🚀 Commandes principales", value="/help - Aide\n/ping - Test de connexion\n/info - Informations du bot")
        embed.set_footer(text="{{BOT_NAME}} - Bot Discord")
        await guild.system_channel.send(embed=embed)

# Commandes slash principales
@bot.tree.command(name="help", description="Afficher l'aide du bot")
@app_commands.cooldown(1, 5, key=lambda i: (i.user.id))
async def help_slash(interaction: discord.Interaction, command_name: str = None):
    """Afficher l'aide du bot"""
    if command_name:
        # Aide pour une commande spécifique
        cmd = bot.tree.get_command(command_name)
        if cmd:
            embed = discord.Embed(
                title=f"❓ Aide - {cmd.name}",
                description=cmd.description or "Pas de description disponible",
                color=discord.Color.blue()
            )
            embed.add_field(name="Usage", value=f"`/{cmd.name}`")
            await interaction.response.send_message(embed=embed, ephemeral=True)
        else:
            await interaction.response.send_message(f"❌ Commande `{command_name}` introuvable", ephemeral=True)
        return
    
    # Aide générale
    embed = discord.Embed(
        title=f"📚 Aide - {BOT_NAME}",
        description="Voici toutes les commandes slash disponibles:",
        color=discord.Color.blue()
    )
    
    # Commandes par catégorie
    commands_info = [
        ("🔧 Utilitaires", ["ping", "info", "help", "server"]),
        ("👥 Modération", ["kick", "ban", "mute", "clear"]),
        ("🎵 Divertissement", ["8ball", "meme", "quote"]),
        ("⚙️ Administration", ["setup", "config", "stats"])
    ]
    
    for category, cmds in commands_info:
        available_cmds = [f"`/{cmd}`" for cmd in cmds if bot.tree.get_command(cmd)]
        if available_cmds:
            embed.add_field(name=category, value=" | ".join(available_cmds))
    
    embed.add_field(name="💡 Astuce", value="Utilise `/help <commande>` pour plus d'informations sur une commande spécifique")
    embed.set_footer(text=f"Demandé par {interaction.user.name}")
    await interaction.response.send_message(embed=embed, ephemeral=True)

@bot.tree.command(name="ping", description="Test de connexion du bot")
@app_commands.cooldown(1, 5, key=lambda i: (i.user.id))
async def ping_slash(interaction: discord.Interaction):
    """Test de connexion du bot"""
    latency = round(bot.latency * 1000)
    
    embed = discord.Embed(
        title="🏓 Pong !",
        description=f"Latence: **{latency}ms**",
        color=discord.Color.green() if latency < 100 else discord.Color.orange() if latency < 200 else discord.Color.red()
    )
    embed.set_footer(text=f"Demandé par {interaction.user.name}")
    await interaction.response.send_message(embed=embed)

@bot.tree.command(name="info", description="Informations détaillées sur le bot")
@app_commands.cooldown(1, 10, key=lambda i: (i.user.id))
async def info_slash(interaction: discord.Interaction):
    """Informations détaillées sur le bot"""
    embed = discord.Embed(
        title=f"🤖 Informations - {BOT_NAME}",
        description="Bot Discord moderne avec commandes slash et interface de gestion",
        color=discord.Color.blue()
    )
    
    # Statistiques
    total_guilds = len(bot.guilds)
    total_members = sum(guild.member_count for guild in bot.guilds)
    
    embed.add_field(name="📊 Statistiques", 
                   value=f"Serveurs: **{total_guilds}**\n"
                         f"Membres totaux: **{total_members:,}**\n"
                         f"Latence: **{round(bot.latency * 1000)}ms**")
    
    embed.add_field(name="⚙️ Configuration", 
                   value=f"Version: **1.0.0**\n"
                         f"Python: **3.11**\n"
                         f"discord.py: **2.3.0**")
    
    embed.add_field(name="🔧 Fonctionnalités", 
                   value="• Commandes slash uniquement\n"
                         "• Gestion via interface web\n"
                         "• Monitoring en temps réel\n"
                         "• Système de permissions")
    
    embed.set_thumbnail(url=bot.user.display_avatar.url if bot.user.display_avatar else bot.user.default_avatar.url)
    embed.set_footer(text=f"Demandé par {interaction.user.name}")
    await interaction.response.send_message(embed=embed)

@bot.tree.command(name="server", description="Informations sur le serveur")
@app_commands.cooldown(1, 10, key=lambda i: (i.user.id))
async def server_slash(interaction: discord.Interaction):
    """Informations sur le serveur"""
    guild = interaction.guild
    
    embed = discord.Embed(
        title=f"🏢 {guild.name}",
        description=f"Informations détaillées sur le serveur",
        color=discord.Color.gold()
    )
    
    # Informations générales
    embed.add_field(name="📊 Statistiques", 
                   value=f"Membres: **{guild.member_count:,}**\n"
                         f"Salons: **{len(guild.channels)}**\n"
                         f"Rôles: **{len(guild.roles)}**\n"
                         f"Emojis: **{len(guild.emojis)}**")
    
    # Informations temporelles
    embed.add_field(name="📅 Dates", 
                   value=f"Créé: **{guild.created_at.strftime('%d/%m/%Y')}**\n"
                         f"Rejoint: **{interaction.me.joined_at.strftime('%d/%m/%Y')}**")
    
    # Owner
    embed.add_field(name="👑 Propriétaire", 
                   value=f"{guild.owner.mention} ({guild.owner.name})")
    
    # Icon et banner
    if guild.icon:
        embed.set_thumbnail(url=guild.icon.url)
    if guild.banner:
        embed.set_image(url=guild.banner.url)
    
    embed.set_footer(text=f"ID: {guild.id}")
    await interaction.response.send_message(embed=embed)

@bot.tree.command(name="8ball", description="Jeu du 8 ball magique")
@app_commands.describe(question="Votre question pour le 8 ball")
@app_commands.cooldown(1, 3, key=lambda i: (i.user.id))
async def eight_ball_slash(interaction: discord.Interaction, question: str):
    """Jeu du 8 ball magique"""
    responses = [
        "C'est certain.", "Sans aucun doute.", "Oui, définitivement.",
        "Vous pouvez compter dessus.", "Oui.", "Les signes pointent vers oui.",
        "Demandez à nouveau plus tard.", "Ne comptez pas là-dessus.",
        "Ma réponse est non.", "Mes sources disent non.", "Très douteux.", "Perspective pas bonne."
    ]
    
    import random
    response = random.choice(responses)
    
    embed = discord.Embed(
        title="🎱 8 Ball Magique",
        description=f"**Question:** {question}\n\n**Réponse:** {response}",
        color=discord.Color.purple()
    )
    embed.set_footer(text=f"Demandé par {interaction.user.name}")
    await interaction.response.send_message(embed=embed)

@bot.tree.command(name="quote", description="Citation inspirante aléatoire")
@app_commands.cooldown(1, 5, key=lambda i: (i.user.id))
async def quote_slash(interaction: discord.Interaction):
    """Citation inspirante aléatoire"""
    quotes = [
        "Le succès est la somme de petits efforts répétés jour après jour. - Robert Collier",
        "La seule façon de faire du grand travail est d'aimer ce que vous faites. - Steve Jobs",
        "L'innovation distingue un leader d'un suiveur. - Steve Jobs",
        "Votre temps est limité, ne le perdez pas à vivre la vie de quelqu'un d'autre. - Steve Jobs",
        "Le seul impossible est celui que l'on ne tente pas. - Jacques Brel",
        "La vie est 10% ce qui vous arrive et 90% comment vous y répondez. - Charles Swindoll",
        "Le meilleur moment pour planter un arbre était il y a 20 ans. Le deuxième meilleur moment est maintenant. - Proverbe chinois",
        "Ne comptez pas les jours, faites en sorte que les jours comptent. - Muhammad Ali"
    ]
    
    import random
    quote = random.choice(quotes)
    
    embed = discord.Embed(
        title="💭 Citation du jour",
        description=f"*{quote}*",
        color=discord.Color.blue()
    )
    embed.set_footer(text=f"Partagé par {interaction.user.name}")
    await interaction.response.send_message(embed=embed)

# Commandes de modération
@bot.tree.command(name="clear", description="Supprimer des messages")
@app_commands.describe(amount="Nombre de messages à supprimer (1-100)")
@app_commands.cooldown(1, 5, key=lambda i: (i.user.id))
async def clear_slash(interaction: discord.Interaction, amount: int = 10):
    """Supprimer des messages (admin uniquement)"""
    if not interaction.user.guild_permissions.manage_messages:
        await interaction.response.send_message("❌ Vous n'avez pas la permission de supprimer des messages", ephemeral=True)
        return
    
    if amount < 1 or amount > 100:
        await interaction.response.send_message("❌ Le nombre doit être entre 1 et 100", ephemeral=True)
        return
    
    try:
        deleted = await interaction.channel.purge(limit=amount)
        await interaction.response.send_message(f"✅ **{len(deleted)}** messages supprimés", delete_after=5)
    except discord.Forbidden:
        await interaction.response.send_message("❌ Je n'ai pas la permission de supprimer des messages", ephemeral=True)
    except Exception as e:
        await interaction.response.send_message(f"❌ Erreur: {e}", ephemeral=True)

@bot.tree.command(name="kick", description="Expulser un membre")
@app_commands.describe(member="Membre à expulser", reason="Raison de l'expulsion")
@app_commands.cooldown(1, 5, key=lambda i: (i.user.id))
async def kick_slash(interaction: discord.Interaction, member: discord.Member, reason: str = "Aucune raison"):
    """Expulser un membre (admin uniquement)"""
    if not interaction.user.guild_permissions.kick_members:
        await interaction.response.send_message("❌ Vous n'avez pas la permission d'expulser des membres", ephemeral=True)
        return
    
    if member.top_role >= interaction.user.top_role:
        await interaction.response.send_message("❌ Vous ne pouvez pas expulser quelqu'un avec un rôle égal ou supérieur", ephemeral=True)
        return
    
    try:
        await member.kick(reason=reason)
        embed = discord.Embed(
            title="👢 Membre expulsé",
            description=f"**{member.name}** a été expulsé",
            color=discord.Color.orange()
        )
        embed.add_field(name="Raison", value=reason)
        embed.set_footer(text=f"Expulsé par {interaction.user.name}")
        await interaction.response.send_message(embed=embed)
    except discord.Forbidden:
        await interaction.response.send_message("❌ Je ne peux pas expulser ce membre", ephemeral=True)
    except Exception as e:
        await interaction.response.send_message(f"❌ Erreur: {e}", ephemeral=True)

@bot.tree.command(name="ban", description="Bannir un membre")
@app_commands.describe(member="Membre à bannir", reason="Raison du bannissement")
@app_commands.cooldown(1, 5, key=lambda i: (i.user.id))
async def ban_slash(interaction: discord.Interaction, member: discord.Member, reason: str = "Aucune raison"):
    """Bannir un membre (admin uniquement)"""
    if not interaction.user.guild_permissions.ban_members:
        await interaction.response.send_message("❌ Vous n'avez pas la permission de bannir des membres", ephemeral=True)
        return
    
    if member.top_role >= interaction.user.top_role:
        await interaction.response.send_message("❌ Vous ne pouvez pas bannir quelqu'un avec un rôle égal ou supérieur", ephemeral=True)
        return
    
    try:
        await member.ban(reason=reason)
        embed = discord.Embed(
            title="🔨 Membre banni",
            description=f"**{member.name}** a été banni",
            color=discord.Color.red()
        )
        embed.add_field(name="Raison", value=reason)
        embed.set_footer(text=f"Banni par {interaction.user.name}")
        await interaction.response.send_message(embed=embed)
    except discord.Forbidden:
        await interaction.response.send_message("❌ Je ne peux pas bannir ce membre", ephemeral=True)
    except Exception as e:
        await interaction.response.send_message(f"❌ Erreur: {e}", ephemeral=True)

# Commandes contextuelles
@bot.tree.context_menu(name="Informations utilisateur")
async def user_info(interaction: discord.Interaction, member: discord.Member):
    """Afficher les informations d'un utilisateur"""
    embed = discord.Embed(
        title=f"👤 {member.name}",
        description=f"Informations sur {member.mention}",
        color=discord.Color.blue()
    )
    
    embed.add_field(name="📊 Informations", 
                   value=f"ID: **{member.id}**\n"
                         f"Rejoint: **{member.joined_at.strftime('%d/%m/%Y')}**\n"
                         f"Rôle principal: **{member.top_role.name}**")
    
    embed.set_thumbnail(url=member.display_avatar.url if member.display_avatar else member.default_avatar.url)
    embed.set_footer(text=f"Demandé par {interaction.user.name}")
    await interaction.response.send_message(embed=embed, ephemeral=True)

@bot.tree.context_menu(name="Signaler un message")
async def report_message(interaction: discord.Interaction, message: discord.Message):
    """Signaler un message aux modérateurs"""
    embed = discord.Embed(
        title="🚨 Message signalé",
        description=f"Message de {message.author.mention} signalé par {interaction.user.mention}",
        color=discord.Color.orange()
    )
    
    embed.add_field(name="Contenu du message", value=message.content[:500] + "..." if len(message.content) > 500 else message.content, inline=False)
    embed.add_field(name="Salon", value=message.channel.mention)
    embed.add_field(name="Date", value=message.created_at.strftime('%d/%m/%Y %H:%M'))
    
    # Envoyer au canal de logs si configuré
    log_channel = discord.utils.get(interaction.guild.text_channels, name="mod-logs")
    if log_channel:
        await log_channel.send(embed=embed)
        await interaction.response.send_message("✅ Message signalé aux modérateurs", ephemeral=True)
    else:
        await interaction.response.send_message("❌ Aucun canal de logs configuré", ephemeral=True)

# Gestion des erreurs
@bot.event
async def on_tree_error(interaction: discord.Interaction, error):
    """Gestion des erreurs de commandes slash"""
    if isinstance(error, discord.app_commands.CommandOnCooldown):
        await interaction.response.send_message(f"❌ Cooldown: `{error.retry_after:.1f}s`", ephemeral=True)
    elif isinstance(error, discord.app_commands.MissingPermissions):
        await interaction.response.send_message("❌ Vous n'avez pas la permission d'utiliser cette commande", ephemeral=True)
    elif isinstance(error, discord.app_commands.MissingRole):
        await interaction.response.send_message("❌ Il vous manque un rôle pour utiliser cette commande", ephemeral=True)
    else:
        logger.error(f"Erreur commande slash {interaction.command}: {error}")
        if not interaction.response.is_done():
            await interaction.response.send_message("❌ Une erreur s'est produite", ephemeral=True)

@bot.event
async def on_command_error(ctx, error):
    """Gestion des erreurs de commandes préfixes (si utilisées)"""
    if isinstance(error, commands.CommandNotFound):
        return
    elif isinstance(error, commands.MissingPermissions):
        await ctx.send("❌ Vous n'avez pas la permission d'utiliser cette commande")
    else:
        logger.error(f"Erreur commande {ctx.command}: {error}")

# Démarrage du bot
if __name__ == "__main__":
    try:
        bot.run(BOT_TOKEN)
    except discord.LoginFailure:
        logger.error("Token Discord invalide")
    except Exception as e:
        logger.error(f"Erreur lors du démarrage: {e}")

#!/usr/bin/env python3
"""
Template de base pour un bot Discord
Bot simple avec commandes préfixes et fonctionnalités essentielles
"""

import discord
import os
import asyncio
import logging
from discord.ext import commands
from dotenv import load_dotenv

# Configuration
load_dotenv()

# Logging
logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)

# Configuration du bot
intents = discord.Intents.default()
intents.message_content = True
intents.guilds = True
intents.members = True

bot = commands.Bot(
    command_prefix='!',
    intents=intents,
    help_command=None,
    activity=discord.Game(type=discord.ActivityType.listening, name="!help")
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
                       "Utilise `!help` pour voir toutes les commandes disponibles.",
            color=discord.Color.blue()
        )
        embed.add_field(name="🚀 Commandes principales", value="`!help` - Aide\n`!ping` - Test de connexion\n`!info` - Informations du bot")
        embed.set_footer(text="{{BOT_NAME}} - Bot Discord")
        await guild.system_channel.send(embed=embed)

@bot.event
async def on_member_join(member):
    """Événement lorsqu'un membre rejoint le serveur"""
    logger.info(f'Nouveau membre: {member.name} dans {member.guild.name}')
    
    # Message de bienvenue personnalisé
    welcome_channel = member.guild.system_channel
    if welcome_channel:
        embed = discord.Embed(
            title=f"👋 Bienvenue {member.name} !",
            description=f"Bienvenue sur **{member.guild.name}** !\n\n"
                       "N'hésite pas à consulter les règles et à profiter du serveur !",
            color=discord.Color.green()
        )
        embed.set_thumbnail(url=member.display_avatar.url if member.display_avatar else member.default_avatar.url)
        embed.add_field(name="📋 Utile", value="`!help` - Voir les commandes\n`!rules` - Règles du serveur")
        await welcome_channel.send(embed=embed)

@bot.command(name='ping')
@commands.cooldown(1, 5, commands.BucketType.user)
async def ping(ctx):
    """Test de connexion du bot"""
    latency = round(bot.latency * 1000)
    
    embed = discord.Embed(
        title="🏓 Pong !",
        description=f"Latence: **{latency}ms**",
        color=discord.Color.green() if latency < 100 else discord.Color.orange() if latency < 200 else discord.Color.red()
    )
    embed.set_footer(text=f"Demandé par {ctx.author.name}")
    await ctx.send(embed=embed)

@bot.command(name='info')
@commands.cooldown(1, 10, commands.BucketType.user)
async def info(ctx):
    """Informations détaillées sur le bot"""
    embed = discord.Embed(
        title=f"🤖 Informations - {BOT_NAME}",
        description="Bot Discord multifonctions avec interface de gestion moderne",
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
                   value="• Gestion via interface web\n"
                         "• Monitoring en temps réel\n"
                         "• Système de permissions\n"
                         "• Logs et statistiques")
    
    embed.set_thumbnail(url=bot.user.display_avatar.url if bot.user.display_avatar else bot.user.default_avatar.url)
    embed.set_footer(text=f"Demandé par {ctx.author.name}")
    await ctx.send(embed=embed)

@bot.command(name='help')
@commands.cooldown(1, 5, commands.BucketType.user)
async def help(ctx, command_name: str = None):
    """Afficher l'aide du bot"""
    if command_name:
        # Aide pour une commande spécifique
        cmd = bot.get_command(command_name)
        if cmd:
            embed = discord.Embed(
                title=f"❓ Aide - {cmd.name}",
                description=cmd.help or "Pas de description disponible",
                color=discord.Color.blue()
            )
            embed.add_field(name="Usage", value=f"`{cmd.name} {cmd.signature}`")
            embed.add_field(name="Aliases", value=", ".join(cmd.aliases) if cmd.aliases else "Aucun")
            embed.set_footer(text=f"Demandé par {ctx.author.name}")
            await ctx.send(embed=embed)
        else:
            await ctx.send(f"❌ Commande `{command_name}` introuvable")
        return
    
    # Aide générale
    embed = discord.Embed(
        title=f"📚 Aide - {BOT_NAME}",
        description="Voici toutes les commandes disponibles:",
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
        available_cmds = [f"`{cmd}`" for cmd in cmds if bot.get_command(cmd)]
        if available_cmds:
            embed.add_field(name=category, value=" | ".join(available_cmds))
    
    embed.add_field(name="💡 Astuce", value="Utilise `!help <commande>` pour plus d'informations sur une commande spécifique")
    embed.set_footer(text=f"Demandé par {ctx.author.name}")
    await ctx.send(embed=embed)

@bot.command(name='server')
@commands.cooldown(1, 10, commands.BucketType.user)
async def server(ctx):
    """Informations sur le serveur"""
    guild = ctx.guild
    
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
                         f"Rejoint: **{ctx.me.joined_at.strftime('%d/%m/%Y')}**")
    
    # Owner
    embed.add_field(name="👑 Propriétaire", 
                   value=f"{guild.owner.mention} ({guild.owner.name})")
    
    # Icon et banner
    if guild.icon:
        embed.set_thumbnail(url=guild.icon.url)
    if guild.banner:
        embed.set_image(url=guild.banner.url)
    
    embed.set_footer(text=f"ID: {guild.id}")
    await ctx.send(embed=embed)

@bot.command(name='clear')
@commands.has_permissions(manage_messages=True)
@commands.cooldown(1, 5, commands.BucketType.user)
async def clear(ctx, amount: int = 10):
    """Supprimer des messages (admin uniquement)"""
    if amount < 1 or amount > 100:
        await ctx.send("❌ Le nombre doit être entre 1 et 100")
        return
    
    try:
        deleted = await ctx.channel.purge(limit=amount + 1)  # +1 pour inclure la commande
        await ctx.send(f"✅ **{len(deleted) - 1}** messages supprimés", delete_after=5)
    except discord.Forbidden:
        await ctx.send("❌ Je n'ai pas la permission de supprimer des messages")
    except Exception as e:
        await ctx.send(f"❌ Erreur: {e}")

@bot.command(name='8ball')
@commands.cooldown(1, 3, commands.BucketType.user)
async def eight_ball(ctx, *, question: str):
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
    embed.set_footer(text=f"Demandé par {ctx.author.name}")
    await ctx.send(embed=embed)

@bot.command(name='quote')
@commands.cooldown(1, 5, commands.BucketType.user)
async def quote(ctx):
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
    embed.set_footer(text=f"Partagé par {ctx.author.name}")
    await ctx.send(embed=embed)

# Commandes slash (hybrides)
@bot.tree.command(name="ping", description="Test de connexion du bot")
async def ping_slash(interaction: discord.Interaction):
    """Commande slash pour ping"""
    latency = round(bot.latency * 1000)
    
    embed = discord.Embed(
        title="🏓 Pong !",
        description=f"Latence: **{latency}ms**",
        color=discord.Color.green() if latency < 100 else discord.Color.orange() if latency < 200 else discord.Color.red()
    )
    await interaction.response.send_message(embed=embed)

@bot.tree.command(name="info", description="Informations sur le bot")
async def info_slash(interaction: discord.Interaction):
    """Commande slash pour les infos du bot"""
    embed = discord.Embed(
        title=f"🤖 Informations - {BOT_NAME}",
        description="Bot Discord multifonctions avec interface de gestion moderne",
        color=discord.Color.blue()
    )
    
    total_guilds = len(bot.guilds)
    total_members = sum(guild.member_count for guild in bot.guilds)
    
    embed.add_field(name="📊 Statistiques", 
                   value=f"Serveurs: **{total_guilds}**\n"
                         f"Membres totaux: **{total_members:,}**\n"
                         f"Latence: **{round(bot.latency * 1000)}ms**")
    
    embed.set_thumbnail(url=bot.user.display_avatar.url if bot.user.display_avatar else bot.user.default_avatar.url)
    await interaction.response.send_message(embed=embed)

# Gestion des erreurs
@bot.event
async def on_command_error(ctx, error):
    """Gestion des erreurs de commandes"""
    if isinstance(error, commands.CommandNotFound):
        return
    elif isinstance(error, commands.MissingPermissions):
        await ctx.send("❌ Vous n'avez pas la permission d'utiliser cette commande")
    elif isinstance(error, commands.MissingRequiredArgument):
        await ctx.send(f"❌ Argument manquant: `{error.param}`")
    elif isinstance(error, commands.CommandOnCooldown):
        await ctx.send(f"❌ Cooldown: `{error.retry_after:.1f}s`")
    else:
        logger.error(f"Erreur commande {ctx.command}: {error}")
        await ctx.send("❌ Une erreur s'est produite")

@bot.event
async def on_tree_error(interaction: discord.Interaction, error):
    """Gestion des erreurs de commandes slash"""
    if isinstance(error, discord.app_commands.CommandOnCooldown):
        await interaction.response.send_message(f"❌ Cooldown: `{error.retry_after:.1f}s`", ephemeral=True)
    else:
        logger.error(f"Erreur commande slash {interaction.command}: {error}")
        if not interaction.response.is_done():
            await interaction.response.send_message("❌ Une erreur s'est produite", ephemeral=True)

# Démarrage du bot
if __name__ == "__main__":
    try:
        bot.run(BOT_TOKEN)
    except discord.LoginFailure:
        logger.error("Token Discord invalide")
    except Exception as e:
        logger.error(f"Erreur lors du démarrage: {e}")

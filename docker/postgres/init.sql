-- Initialize PostgreSQL database for Bot Panel
-- This script runs when the database is first created

-- Create extensions
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pg_trgm";

-- Create indexes for better performance
-- These will be created after tables are populated

-- Set default timezone
SET timezone = 'UTC';

-- Create custom types if needed
DO $$ BEGIN
    CREATE TYPE bot_status AS ENUM ('offline', 'online', 'starting', 'error', 'stopped');
EXCEPTION
    WHEN duplicate_object THEN null;
END $$;

-- Create user roles table
CREATE TABLE IF NOT EXISTS users (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    username TEXT UNIQUE NOT NULL,
    password TEXT NOT NULL,
    role TEXT DEFAULT 'user',
    email TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    last_login TIMESTAMP,
    is_active BOOLEAN DEFAULT true,
    CONSTRAINT users_username_check CHECK (length(username) >= 3),
    CONSTRAINT users_email_check CHECK (email ~* '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$' OR email IS NULL)
);

-- Create bots table
CREATE TABLE IF NOT EXISTS bots (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    name TEXT NOT NULL,
    token TEXT NOT NULL,
    bot_type TEXT DEFAULT 'discord-py-basic',
    port INTEGER,
    user_id INTEGER NOT NULL,
    status TEXT DEFAULT 'offline',
    memory_limit_mb INTEGER DEFAULT 256,
    cpu_limit_percent INTEGER DEFAULT 50,
    disk_limit_mb INTEGER DEFAULT 1024,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    last_start TIMESTAMP,
    pid INTEGER,
    uptime_seconds INTEGER DEFAULT 0,
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
    CONSTRAINT bots_port_unique UNIQUE (port),
    CONSTRAINT bots_memory_check CHECK (memory_limit_mb >= 64 AND memory_limit_mb <= 16384),
    CONSTRAINT bots_cpu_check CHECK (cpu_limit_percent >= 5 AND cpu_limit_percent <= 400),
    CONSTRAINT bots_disk_check CHECK (disk_limit_mb >= 128)
);

-- Create logs table
CREATE TABLE IF NOT EXISTS logs (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    bot_id INTEGER,
    level TEXT NOT NULL,
    message TEXT NOT NULL,
    timestamp TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (bot_id) REFERENCES bots(id) ON DELETE SET NULL,
    CONSTRAINT logs_level_check CHECK (level IN ('debug', 'info', 'warning', 'error', 'critical'))
);

-- Create settings table
CREATE TABLE IF NOT EXISTS settings (
    key TEXT PRIMARY KEY,
    value TEXT NOT NULL,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    description TEXT
);

-- Create bot_files table for file management
CREATE TABLE IF NOT EXISTS bot_files (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    bot_id INTEGER NOT NULL,
    file_path TEXT NOT NULL,
    file_name TEXT NOT NULL,
    file_size INTEGER DEFAULT 0,
    file_type TEXT DEFAULT 'file',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (bot_id) REFERENCES bots(id) ON DELETE CASCADE,
    CONSTRAINT bot_files_type_check CHECK (file_type IN ('file', 'directory'))
);

-- Insert default settings
INSERT OR IGNORE INTO settings (key, value, description) VALUES
    ('org_name', 'Bot Panel', 'Organization name displayed in the UI'),
    ('org_tagline', 'Discord Bot Management Panel', 'Tagline displayed in the UI'),
    ('org_logo_url', '', 'URL to organization logo'),
    ('allow_registration', '1', 'Allow new user registration (1=enabled, 0=disabled)'),
    ('default_memory_mb', '256', 'Default memory limit for new bots in MB'),
    ('default_cpu_percent', '50', 'Default CPU limit for new bots in percentage'),
    ('default_disk_mb', '1024', 'Default disk limit for new bots in MB'),
    ('client_bot_quota', '3', 'Maximum number of bots per client'),
    ('maintenance_mode', '0', 'Maintenance mode (1=enabled, 0=disabled)'),
    ('max_file_upload_size', '104857600', 'Maximum file upload size in bytes'),
    ('session_timeout', '3600', 'Session timeout in seconds');

-- Create default admin user (password: admin123)
INSERT OR IGNORE INTO users (id, username, password, role, email) VALUES
    (1, 'admin', 'pbkdf2:sha256:260000$salt$hash', 'admin', 'admin@botpanel.local');

-- Create indexes for performance
CREATE INDEX IF NOT EXISTS idx_bots_user_id ON bots(user_id);
CREATE INDEX IF NOT EXISTS idx_bots_status ON bots(status);
CREATE INDEX IF NOT EXISTS idx_bots_created_at ON bots(created_at);
CREATE INDEX IF NOT EXISTS idx_logs_bot_id ON logs(bot_id);
CREATE INDEX IF NOT EXISTS idx_logs_timestamp ON logs(timestamp);
CREATE INDEX IF NOT EXISTS idx_logs_level ON logs(level);
CREATE INDEX IF NOT EXISTS idx_bot_files_bot_id ON bot_files(bot_id);
CREATE INDEX IF NOT EXISTS idx_bot_files_path ON bot_files(file_path);
CREATE INDEX IF NOT EXISTS idx_users_username ON users(username);
CREATE INDEX IF NOT EXISTS idx_users_email ON users(email);

-- Create triggers for automatic timestamp updates
CREATE TRIGGER IF NOT EXISTS update_bots_timestamp 
    AFTER UPDATE ON bots
    FOR EACH ROW
    BEGIN
        UPDATE bots SET updated_at = CURRENT_TIMESTAMP WHERE id = NEW.id;
    END;

CREATE TRIGGER IF NOT EXISTS update_bot_files_timestamp 
    AFTER UPDATE ON bot_files
    FOR EACH ROW
    BEGIN
        UPDATE bot_files SET updated_at = CURRENT_TIMESTAMP WHERE id = NEW.id;
    END;

-- Create view for bot statistics
CREATE VIEW IF NOT EXISTS bot_stats AS
SELECT 
    u.id as user_id,
    u.username,
    COUNT(b.id) as total_bots,
    COUNT(CASE WHEN b.status = 'online' THEN 1 END) as online_bots,
    COUNT(CASE WHEN b.status = 'offline' THEN 1 END) as offline_bots,
    SUM(b.memory_limit_mb) as total_memory_mb,
    SUM(b.cpu_limit_percent) as total_cpu_percent,
    SUM(b.disk_limit_mb) as total_disk_mb,
    MAX(b.created_at) as last_bot_created
FROM users u
LEFT JOIN bots b ON u.id = b.user_id
GROUP BY u.id, u.username;

-- Create view for system logs
CREATE VIEW IF NOT EXISTS system_logs AS
SELECT 
    l.timestamp,
    l.level,
    l.message,
    b.name as bot_name,
    u.username as user_name
FROM logs l
LEFT JOIN bots b ON l.bot_id = b.id
LEFT JOIN users u ON b.user_id = u.id
ORDER BY l.timestamp DESC;

-- Grant permissions (if using PostgreSQL with specific users)
-- GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA public TO botpanel;
-- GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA public TO botpanel;

-- Vacuum analyze for better query planning
ANALYZE;

-- FinSight Database Schema
-- PostgreSQL 15+

-- ==========================================
-- EXTENSIONS
-- ==========================================
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pg_trgm"; -- For text search

-- ==========================================
-- ENUMS
-- ==========================================
CREATE TYPE market_type AS ENUM ('india', 'usa', 'china', 'hongkong');
CREATE TYPE sentiment_type AS ENUM ('positive', 'negative', 'neutral');
CREATE TYPE alert_type AS ENUM ('price_above', 'price_below', 'volume_spike', 'news_mention');

-- ==========================================
-- TABLES
-- ==========================================

-- Users (for future authentication)
CREATE TABLE users (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    email VARCHAR(255) UNIQUE NOT NULL,
    username VARCHAR(100) UNIQUE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    is_active BOOLEAN DEFAULT TRUE
);

-- Watchlists
CREATE TABLE watchlists (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID REFERENCES users(id) ON DELETE CASCADE,
    name VARCHAR(255) NOT NULL,
    description TEXT,
    market market_type NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Stocks/Symbols
CREATE TABLE symbols (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    symbol VARCHAR(20) NOT NULL,
    name VARCHAR(255) NOT NULL,
    market market_type NOT NULL,
    exchange VARCHAR(10) NOT NULL, -- NSE, BSE, NYSE, etc.
    sector VARCHAR(100),
    industry VARCHAR(100),
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    UNIQUE(symbol, market)
);

-- Watchlist items
CREATE TABLE watchlist_items (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    watchlist_id UUID REFERENCES watchlists(id) ON DELETE CASCADE,
    symbol_id UUID REFERENCES symbols(id) ON DELETE CASCADE,
    added_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    UNIQUE(watchlist_id, symbol_id)
);

-- Price data (time series)
CREATE TABLE price_data (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    symbol_id UUID REFERENCES symbols(id) ON DELETE CASCADE,
    timestamp TIMESTAMP WITH TIME ZONE NOT NULL,
    open_price DECIMAL(15,4),
    high_price DECIMAL(15,4),
    low_price DECIMAL(15,4),
    close_price DECIMAL(15,4),
    volume BIGINT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    UNIQUE(symbol_id, timestamp)
);

-- News articles
CREATE TABLE news_articles (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    title VARCHAR(500) NOT NULL,
    content TEXT,
    summary TEXT,
    url VARCHAR(1000) UNIQUE NOT NULL,
    source VARCHAR(255),
    published_at TIMESTAMP WITH TIME ZONE,
    symbols TEXT[], -- Array of mentioned symbols
    sentiment sentiment_type,
    relevance_score DECIMAL(3,2), -- 0.00 to 1.00
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- AI Insights/Analysis
CREATE TABLE ai_insights (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    symbol_id UUID REFERENCES symbols(id) ON DELETE CASCADE,
    insight_type VARCHAR(50) NOT NULL, -- 'forecast', 'sentiment', 'summary'
    content TEXT NOT NULL,
    confidence DECIMAL(3,2), -- 0.00 to 1.00
    model_used VARCHAR(255),
    generated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    expires_at TIMESTAMP WITH TIME ZONE
);

-- Alerts
CREATE TABLE alerts (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID REFERENCES users(id) ON DELETE CASCADE,
    symbol_id UUID REFERENCES symbols(id) ON DELETE CASCADE,
    alert_type alert_type NOT NULL,
    threshold DECIMAL(15,4), -- Price threshold for price alerts
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    triggered_at TIMESTAMP WITH TIME ZONE
);

-- Background jobs/tasks
CREATE TABLE jobs (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    job_type VARCHAR(50) NOT NULL, -- 'price_update', 'news_fetch', 'sentiment_analysis'
    status VARCHAR(20) DEFAULT 'pending', -- pending, running, completed, failed
    payload JSONB, -- Job parameters
    result JSONB, -- Job result
    error_message TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    started_at TIMESTAMP WITH TIME ZONE,
    completed_at TIMESTAMP WITH TIME ZONE
);

-- ==========================================
-- INDEXES
-- ==========================================
CREATE INDEX idx_price_data_symbol_timestamp ON price_data(symbol_id, timestamp DESC);
CREATE INDEX idx_news_articles_published_at ON news_articles(published_at DESC);
CREATE INDEX idx_news_articles_symbols ON news_articles USING GIN(symbols);
CREATE INDEX idx_ai_insights_symbol_type ON ai_insights(symbol_id, insight_type);
CREATE INDEX idx_alerts_user_active ON alerts(user_id, is_active) WHERE is_active = TRUE;
CREATE INDEX idx_jobs_status_created ON jobs(status, created_at);

-- Text search indexes
CREATE INDEX idx_symbols_name_trgm ON symbols USING GIN(name gin_trgm_ops);
CREATE INDEX idx_news_articles_title_trgm ON news_articles USING GIN(title gin_trgm_ops);

-- ==========================================
-- VIEWS
-- ==========================================

-- Latest prices view
CREATE VIEW latest_prices AS
SELECT DISTINCT ON (symbol_id)
    pd.*,
    s.symbol,
    s.name,
    s.market
FROM price_data pd
JOIN symbols s ON pd.symbol_id = s.id
ORDER BY symbol_id, timestamp DESC;

-- Active alerts view
CREATE VIEW active_alerts AS
SELECT
    a.*,
    s.symbol,
    s.name,
    lp.close_price as current_price
FROM alerts a
JOIN symbols s ON a.symbol_id = s.id
LEFT JOIN latest_prices lp ON a.symbol_id = lp.symbol_id
WHERE a.is_active = TRUE;

-- ==========================================
-- FUNCTIONS
-- ==========================================

-- Function to get price change percentage
CREATE OR REPLACE FUNCTION price_change_percentage(
    symbol_id UUID,
    hours_back INTEGER DEFAULT 24
) RETURNS DECIMAL(5,2) AS $$
DECLARE
    current_price DECIMAL(15,4);
    past_price DECIMAL(15,4);
BEGIN
    SELECT close_price INTO current_price
    FROM price_data
    WHERE symbol_id = $1
    ORDER BY timestamp DESC
    LIMIT 1;

    SELECT close_price INTO past_price
    FROM price_data
    WHERE symbol_id = $1
      AND timestamp <= NOW() - INTERVAL '1 hour' * $2
    ORDER BY timestamp DESC
    LIMIT 1;

    IF current_price IS NULL OR past_price IS NULL OR past_price = 0 THEN
        RETURN NULL;
    END IF;

    RETURN ((current_price - past_price) / past_price) * 100;
END;
$$ LANGUAGE plpgsql;

-- ==========================================
-- TRIGGERS
-- ==========================================

-- Update updated_at timestamp
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER update_users_updated_at
    BEFORE UPDATE ON users
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_watchlists_updated_at
    BEFORE UPDATE ON watchlists
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- ==========================================
-- INITIAL DATA
-- ==========================================

-- Insert some sample symbols for India market
INSERT INTO symbols (symbol, name, market, exchange, sector) VALUES
('RELIANCE', 'Reliance Industries Ltd', 'india', 'NSE', 'Energy'),
('TCS', 'Tata Consultancy Services Ltd', 'india', 'NSE', 'Technology'),
('HDFCBANK', 'HDFC Bank Ltd', 'india', 'NSE', 'Financial Services'),
('ICICIBANK', 'ICICI Bank Ltd', 'india', 'NSE', 'Financial Services'),
('INFY', 'Infosys Ltd', 'india', 'NSE', 'Technology');

-- Insert sample symbols for other markets
INSERT INTO symbols (symbol, name, market, exchange, sector) VALUES
('AAPL', 'Apple Inc', 'usa', 'NASDAQ', 'Technology'),
('MSFT', 'Microsoft Corporation', 'usa', 'NASDAQ', 'Technology'),
('000001', 'Ping An Bank', 'china', 'SHSE', 'Financial Services'),
('000002', 'China Vanke', 'china', 'SHSE', 'Real Estate'),
('0001', 'CK Hutchison', 'hongkong', 'HKEX', 'Conglomerates'),
('0002', 'CLP Holdings', 'hongkong', 'HKEX', 'Utilities');-- FinSight Database Schema
-- PostgreSQL 15+

-- ==========================================
-- EXTENSIONS
-- ==========================================
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pg_trgm"; -- For text search

-- ==========================================
-- ENUMS
-- ==========================================
CREATE TYPE market_type AS ENUM ('india', 'usa', 'china', 'hongkong');
CREATE TYPE sentiment_type AS ENUM ('positive', 'negative', 'neutral');
CREATE TYPE alert_type AS ENUM ('price_above', 'price_below', 'volume_spike', 'news_mention');

-- ==========================================
-- TABLES
-- ==========================================

-- Users (for future authentication)
CREATE TABLE users (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    email VARCHAR(255) UNIQUE NOT NULL,
    username VARCHAR(100) UNIQUE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    is_active BOOLEAN DEFAULT TRUE
);

-- Watchlists
CREATE TABLE watchlists (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID REFERENCES users(id) ON DELETE CASCADE,
    name VARCHAR(255) NOT NULL,
    description TEXT,
    market market_type NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Stocks/Symbols
CREATE TABLE symbols (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    symbol VARCHAR(20) NOT NULL,
    name VARCHAR(255) NOT NULL,
    market market_type NOT NULL,
    exchange VARCHAR(10) NOT NULL, -- NSE, BSE, NYSE, etc.
    sector VARCHAR(100),
    industry VARCHAR(100),
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    UNIQUE(symbol, market)
);

-- Watchlist items
CREATE TABLE watchlist_items (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    watchlist_id UUID REFERENCES watchlists(id) ON DELETE CASCADE,
    symbol_id UUID REFERENCES symbols(id) ON DELETE CASCADE,
    added_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    UNIQUE(watchlist_id, symbol_id)
);

-- Price data (time series)
CREATE TABLE price_data (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    symbol_id UUID REFERENCES symbols(id) ON DELETE CASCADE,
    timestamp TIMESTAMP WITH TIME ZONE NOT NULL,
    open_price DECIMAL(15,4),
    high_price DECIMAL(15,4),
    low_price DECIMAL(15,4),
    close_price DECIMAL(15,4),
    volume BIGINT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    UNIQUE(symbol_id, timestamp)
);

-- News articles
CREATE TABLE news_articles (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    title VARCHAR(500) NOT NULL,
    content TEXT,
    summary TEXT,
    url VARCHAR(1000) UNIQUE NOT NULL,
    source VARCHAR(255),
    published_at TIMESTAMP WITH TIME ZONE,
    symbols TEXT[], -- Array of mentioned symbols
    sentiment sentiment_type,
    relevance_score DECIMAL(3,2), -- 0.00 to 1.00
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- AI Insights/Analysis
CREATE TABLE ai_insights (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    symbol_id UUID REFERENCES symbols(id) ON DELETE CASCADE,
    insight_type VARCHAR(50) NOT NULL, -- 'forecast', 'sentiment', 'summary'
    content TEXT NOT NULL,
    confidence DECIMAL(3,2), -- 0.00 to 1.00
    model_used VARCHAR(255),
    generated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    expires_at TIMESTAMP WITH TIME ZONE
);

-- Alerts
CREATE TABLE alerts (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID REFERENCES users(id) ON DELETE CASCADE,
    symbol_id UUID REFERENCES symbols(id) ON DELETE CASCADE,
    alert_type alert_type NOT NULL,
    threshold DECIMAL(15,4), -- Price threshold for price alerts
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    triggered_at TIMESTAMP WITH TIME ZONE
);

-- Background jobs/tasks
CREATE TABLE jobs (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    job_type VARCHAR(50) NOT NULL, -- 'price_update', 'news_fetch', 'sentiment_analysis'
    status VARCHAR(20) DEFAULT 'pending', -- pending, running, completed, failed
    payload JSONB, -- Job parameters
    result JSONB, -- Job result
    error_message TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    started_at TIMESTAMP WITH TIME ZONE,
    completed_at TIMESTAMP WITH TIME ZONE
);

-- ==========================================
-- INDEXES
-- ==========================================
CREATE INDEX idx_price_data_symbol_timestamp ON price_data(symbol_id, timestamp DESC);
CREATE INDEX idx_news_articles_published_at ON news_articles(published_at DESC);
CREATE INDEX idx_news_articles_symbols ON news_articles USING GIN(symbols);
CREATE INDEX idx_ai_insights_symbol_type ON ai_insights(symbol_id, insight_type);
CREATE INDEX idx_alerts_user_active ON alerts(user_id, is_active) WHERE is_active = TRUE;
CREATE INDEX idx_jobs_status_created ON jobs(status, created_at);

-- Text search indexes
CREATE INDEX idx_symbols_name_trgm ON symbols USING GIN(name gin_trgm_ops);
CREATE INDEX idx_news_articles_title_trgm ON news_articles USING GIN(title gin_trgm_ops);

-- ==========================================
-- VIEWS
-- ==========================================

-- Latest prices view
CREATE VIEW latest_prices AS
SELECT DISTINCT ON (symbol_id)
    pd.*,
    s.symbol,
    s.name,
    s.market
FROM price_data pd
JOIN symbols s ON pd.symbol_id = s.id
ORDER BY symbol_id, timestamp DESC;

-- Active alerts view
CREATE VIEW active_alerts AS
SELECT
    a.*,
    s.symbol,
    s.name,
    lp.close_price as current_price
FROM alerts a
JOIN symbols s ON a.symbol_id = s.id
LEFT JOIN latest_prices lp ON a.symbol_id = lp.symbol_id
WHERE a.is_active = TRUE;

-- ==========================================
-- FUNCTIONS
-- ==========================================

-- Function to get price change percentage
CREATE OR REPLACE FUNCTION price_change_percentage(
    symbol_id UUID,
    hours_back INTEGER DEFAULT 24
) RETURNS DECIMAL(5,2) AS $$
DECLARE
    current_price DECIMAL(15,4);
    past_price DECIMAL(15,4);
BEGIN
    SELECT close_price INTO current_price
    FROM price_data
    WHERE symbol_id = $1
    ORDER BY timestamp DESC
    LIMIT 1;

    SELECT close_price INTO past_price
    FROM price_data
    WHERE symbol_id = $1
      AND timestamp <= NOW() - INTERVAL '1 hour' * $2
    ORDER BY timestamp DESC
    LIMIT 1;

    IF current_price IS NULL OR past_price IS NULL OR past_price = 0 THEN
        RETURN NULL;
    END IF;

    RETURN ((current_price - past_price) / past_price) * 100;
END;
$$ LANGUAGE plpgsql;

-- ==========================================
-- TRIGGERS
-- ==========================================

-- Update updated_at timestamp
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER update_users_updated_at
    BEFORE UPDATE ON users
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_watchlists_updated_at
    BEFORE UPDATE ON watchlists
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- ==========================================
-- INITIAL DATA
-- ==========================================

-- Insert some sample symbols for India market
INSERT INTO symbols (symbol, name, market, exchange, sector) VALUES
('RELIANCE', 'Reliance Industries Ltd', 'india', 'NSE', 'Energy'),
('TCS', 'Tata Consultancy Services Ltd', 'india', 'NSE', 'Technology'),
('HDFCBANK', 'HDFC Bank Ltd', 'india', 'NSE', 'Financial Services'),
('ICICIBANK', 'ICICI Bank Ltd', 'india', 'NSE', 'Financial Services'),
('INFY', 'Infosys Ltd', 'india', 'NSE', 'Technology');

-- Insert sample symbols for other markets
INSERT INTO symbols (symbol, name, market, exchange, sector) VALUES
('AAPL', 'Apple Inc', 'usa', 'NASDAQ', 'Technology'),
('MSFT', 'Microsoft Corporation', 'usa', 'NASDAQ', 'Technology'),
('000001', 'Ping An Bank', 'china', 'SHSE', 'Financial Services'),
('000002', 'China Vanke', 'china', 'SHSE', 'Real Estate'),
('0001', 'CK Hutchison', 'hongkong', 'HKEX', 'Conglomerates'),
('0002', 'CLP Holdings', 'hongkong', 'HKEX', 'Utilities');
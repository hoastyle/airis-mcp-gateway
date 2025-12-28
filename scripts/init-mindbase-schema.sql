-- MindBase Schema Initialization
-- Generated: 2025-12-28
-- Purpose: Create tables for mindbase MCP server
-- Based on: ghcr.io/agiletec-inc/mindbase-mcp schema

-- Enable pgvector extension (required for embeddings)
CREATE EXTENSION IF NOT EXISTS vector;

-- Drop existing tables if they exist (for clean reinstall)
DROP TABLE IF EXISTS conversations CASCADE;
DROP TABLE IF EXISTS sessions CASCADE;
DROP TABLE IF NOT EXISTS memories CASCADE;

-- Memories table
CREATE TABLE memories (
    id SERIAL PRIMARY KEY,
    name VARCHAR(255) UNIQUE NOT NULL,
    content TEXT NOT NULL,
    embedding vector(768),  -- nomic-embed-text produces 768-dim vectors
    metadata JSONB DEFAULT '{}',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Create index for vector similarity search
CREATE INDEX memories_embedding_idx ON memories
USING ivfflat (embedding vector_cosine_ops)
WITH (lists = 100);

-- Sessions table (extended schema with all required fields)
CREATE TABLE sessions (
    id SERIAL PRIMARY KEY,
    name VARCHAR(255) NOT NULL,
    description TEXT,
    parent_id INTEGER REFERENCES sessions(id) ON DELETE CASCADE,
    metadata JSONB DEFAULT '{}',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Conversations table
CREATE TABLE conversations (
    id SERIAL PRIMARY KEY,
    session_id INTEGER REFERENCES sessions(id) ON DELETE SET NULL,
    role VARCHAR(50) NOT NULL,
    content TEXT NOT NULL,
    embedding vector(768),
    metadata JSONB DEFAULT '{}',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Create index for conversation vector search
CREATE INDEX conversations_embedding_idx ON conversations
USING ivfflat (embedding vector_cosine_ops)
WITH (lists = 100);

-- Create index for session lookup
CREATE INDEX conversations_session_id_idx ON conversations(session_id);

-- Create index for parent_id lookup in sessions
CREATE INDEX sessions_parent_id_idx ON sessions(parent_id);

-- Create updated_at trigger for memories
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ language 'plpgsql';

CREATE TRIGGER update_memories_updated_at
    BEFORE UPDATE ON memories
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_sessions_updated_at
    BEFORE UPDATE ON sessions
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

-- Verify installation
SELECT
    'pgvector extension' as component,
    (SELECT extversion FROM pg_extension WHERE extname = 'vector') as version
UNION ALL
SELECT
    'memories table',
    (SELECT COUNT(*)::text FROM information_schema.tables WHERE table_name = 'memories')
UNION ALL
SELECT
    'sessions table',
    (SELECT COUNT(*)::text FROM information_schema.tables WHERE table_name = 'sessions')
UNION ALL
SELECT
    'conversations table',
    (SELECT COUNT(*)::text FROM information_schema.tables WHERE table_name = 'conversations')
UNION ALL
SELECT
    'sessions columns',
    (SELECT string_agg(column_name, ', ' ORDER BY ordinal_position)
     FROM information_schema.columns WHERE table_name = 'sessions');


-- Cloudflare D1 SQL schema for nanobot conversations, messages, and AI-generated file outputs [Commented by: Google AI Studio on 15/10/2026 09:22 AM]

-- 1. Conversations Table
CREATE TABLE IF NOT EXISTS conversations (
  id TEXT PRIMARY KEY,
  user_id TEXT NOT NULL,
  title TEXT NOT NULL,
  pinned INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);

-- Index for fast user conversation listing sorted by recency
CREATE INDEX IF NOT EXISTS idx_conversations_user_updated 
  ON conversations (user_id, updated_at DESC);

-- 2. Messages Table
CREATE TABLE IF NOT EXISTS messages (
  id TEXT PRIMARY KEY,
  conversation_id TEXT NOT NULL,
  user_id TEXT NOT NULL,
  role TEXT NOT NULL CHECK (role IN ('user', 'ai')),
  content TEXT NOT NULL,
  sources_json TEXT,
  reasoning TEXT,
  display_attachments_json TEXT,
  created_at TEXT NOT NULL,
  FOREIGN KEY (conversation_id) REFERENCES conversations(id) ON DELETE CASCADE
);

-- Indexes for fast conversation transcript retrieval
CREATE INDEX IF NOT EXISTS idx_messages_conversation_created 
  ON messages (conversation_id, created_at ASC);

CREATE INDEX IF NOT EXISTS idx_messages_user 
  ON messages (user_id);

-- 3. AI-Generated File Outputs Table (Persisting extracted text, reader scripts, and structured data summaries, NEVER original raw file bytes)
-- Added file_outputs table for cross-device AI output persistence with foreign-key cascading deletion [Commented by: Google AI Studio on 15/10/2026 09:22 AM]
CREATE TABLE IF NOT EXISTS file_outputs (
  id TEXT PRIMARY KEY,
  conversation_id TEXT NOT NULL,
  user_id TEXT NOT NULL,
  source_file_id TEXT NOT NULL,
  file_name TEXT NOT NULL,
  file_type TEXT NOT NULL,
  output_type TEXT NOT NULL, -- 'text_extraction' | 'reader_script' | 'structured_summary'
  output_content TEXT NOT NULL,
  metadata_json TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  FOREIGN KEY (conversation_id) REFERENCES conversations(id) ON DELETE CASCADE
);

-- Indexes for fast lookup of conversation file outputs
CREATE INDEX IF NOT EXISTS idx_file_outputs_conversation 
  ON file_outputs (conversation_id, updated_at DESC);

CREATE INDEX IF NOT EXISTS idx_file_outputs_user 
  ON file_outputs (user_id);

CREATE INDEX IF NOT EXISTS idx_file_outputs_source_file 
  ON file_outputs (source_file_id);

-- 4. Shared Chats Table (Public snapshot links with 30-day retention and scraper protection)
-- Added shared_chats table for 30-day snapshot sharing with automatic expiration [Commented by: Google AI Studio on 22/10/2026 04:48 AM]
CREATE TABLE IF NOT EXISTS shared_chats (
  id TEXT PRIMARY KEY,
  user_id TEXT NOT NULL,
  title TEXT NOT NULL,
  messages_json TEXT NOT NULL,
  created_at TEXT NOT NULL,
  expires_at TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_shared_chats_expires 
  ON shared_chats (expires_at);

-- 5. User MCP Connections Table (Storing verified provider connections, AES-GCM encrypted tokens, and dynamically discovered tools)
-- Added user_mcp_connections table for authenticated MCP tool persistence and server-side encrypted credentials [Commented by: Google AI Studio on 31/10/2026 10:31 AM]
CREATE TABLE IF NOT EXISTS user_mcp_connections (
  id TEXT PRIMARY KEY,
  user_id TEXT NOT NULL,
  provider_id TEXT NOT NULL,
  auth_type TEXT NOT NULL,
  encrypted_credentials TEXT NOT NULL,
  endpoint_url TEXT NOT NULL,
  cached_tools_json TEXT NOT NULL DEFAULT '[]',
  status TEXT NOT NULL DEFAULT 'connected',
  error_message TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  UNIQUE(user_id, provider_id)
);

CREATE INDEX IF NOT EXISTS idx_mcp_connections_user 
  ON user_mcp_connections (user_id);

CREATE INDEX IF NOT EXISTS idx_mcp_connections_provider 
  ON user_mcp_connections (provider_id);

-- 6. MCP OAuth PKCE States Table (Short-lived OAuth 2.1 authorization code + PKCE transactions)
-- Added mcp_oauth_states table for MCP 2026-07-28 backend OAuth 2.1 PKCE state tracking [Commented by: Google AI Studio at 22/11/2026 11:48]
CREATE TABLE IF NOT EXISTS mcp_oauth_states (
  state TEXT PRIMARY KEY,
  user_id TEXT NOT NULL,
  provider_id TEXT NOT NULL,
  pkce_verifier TEXT NOT NULL,
  redirect_uri TEXT NOT NULL,
  return_origin TEXT NOT NULL,
  token_endpoint TEXT NOT NULL,
  client_id TEXT NOT NULL,
  client_secret TEXT,
  resource TEXT,
  mcp_endpoint TEXT NOT NULL,
  scopes TEXT,
  expires_at TEXT NOT NULL,
  created_at TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_mcp_oauth_states_expires
  ON mcp_oauth_states (expires_at);

-- 7. User Preferences Table (Theme, Accent Colour, and Fish Audio Voice selection synced across devices)
-- Added user_preferences table for cloud-synced theme, accent color, and voice choice [Commented by: Google AI Studio on 28/11/2026 06:47]
CREATE TABLE IF NOT EXISTS user_preferences (
  user_id TEXT PRIMARY KEY,
  theme TEXT NOT NULL DEFAULT 'Neon Black',
  accent_family TEXT NOT NULL DEFAULT 'green',
  accent_color TEXT NOT NULL DEFAULT '#10b981',
  voice_id TEXT NOT NULL DEFAULT 'random',
  updated_at TEXT NOT NULL
);

-- 8. OpenRouter Credit Usage Table (Tracks daily OpenRouter request counter with 00:00 UTC automatic rollover)
-- Added openrouter_credit_usage table for per-user daily OpenRouter request tracking [Commented by: Google AI Studio on 30/11/2026 17:30]
CREATE TABLE IF NOT EXISTS openrouter_credit_usage (
  user_id TEXT PRIMARY KEY,
  credits_used INTEGER NOT NULL DEFAULT 0,
  usage_date_utc TEXT NOT NULL,
  updated_at TEXT NOT NULL
);

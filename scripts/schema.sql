-- Lens PostgreSQL Schema
-- Run this against a fresh Railway PostgreSQL database

-- Enable UUID extension
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- ─────────────────────────────────────────
-- TOPICS & CONTENT TAXONOMY
-- ─────────────────────────────────────────

CREATE TABLE topics (
  id          UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  slug        TEXT UNIQUE NOT NULL,
  name        TEXT NOT NULL,
  tier        SMALLINT NOT NULL DEFAULT 1, -- 1 = launch tier, 2 = later
  color_hex   TEXT,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE subtopics (
  id          UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  topic_id    UUID NOT NULL REFERENCES topics(id) ON DELETE CASCADE,
  slug        TEXT UNIQUE NOT NULL,
  name        TEXT NOT NULL,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ─────────────────────────────────────────
-- USERS
-- ─────────────────────────────────────────

CREATE TABLE users (
  id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  supabase_uid    TEXT UNIQUE NOT NULL, -- Supabase Auth UID
  username        TEXT UNIQUE NOT NULL,
  display_name    TEXT,
  is_creator      BOOLEAN NOT NULL DEFAULT FALSE,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE user_interests (
  user_id     UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  topic_id    UUID NOT NULL REFERENCES topics(id) ON DELETE CASCADE,
  weight      FLOAT NOT NULL DEFAULT 0.5, -- 0.0 to 1.0
  updated_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  PRIMARY KEY (user_id, topic_id)
);

CREATE TABLE user_subtopic_weights (
  user_id       UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  subtopic_id   UUID NOT NULL REFERENCES subtopics(id) ON DELETE CASCADE,
  weight        FLOAT NOT NULL DEFAULT 0.5,
  updated_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  PRIMARY KEY (user_id, subtopic_id)
);

-- ─────────────────────────────────────────
-- ARCS (series / episodic content)
-- ─────────────────────────────────────────

CREATE TABLE arcs (
  id                UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  creator_id        UUID NOT NULL REFERENCES users(id),
  topic_id          UUID NOT NULL REFERENCES topics(id),
  title             TEXT NOT NULL,
  description       TEXT,
  total_episodes    SMALLINT NOT NULL,
  status            TEXT NOT NULL DEFAULT 'active', -- active | completed | paused
  average_completion FLOAT,                          -- updated periodically
  watching_now      INT NOT NULL DEFAULT 0,
  published_at      TIMESTAMPTZ,
  created_at        TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at        TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE arc_follows (
  user_id     UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  arc_id      UUID NOT NULL REFERENCES arcs(id) ON DELETE CASCADE,
  followed_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  PRIMARY KEY (user_id, arc_id)
);

-- ─────────────────────────────────────────
-- VIDEOS
-- ─────────────────────────────────────────

CREATE TABLE videos (
  id                UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  creator_id        UUID NOT NULL REFERENCES users(id),
  topic_id          UUID NOT NULL REFERENCES topics(id),
  subtopic_id       UUID REFERENCES subtopics(id),
  arc_id            UUID REFERENCES arcs(id),
  arc_episode       SMALLINT,                         -- e.g. 3 (of 8)
  title             TEXT NOT NULL,
  description       TEXT,
  format            TEXT NOT NULL,                    -- motion_graphic | talking_head | annotated_clip | illustrated_arc | curated
  difficulty        TEXT NOT NULL DEFAULT 'accessible', -- accessible | intermediate | deep
  recency_tier      TEXT NOT NULL DEFAULT 'evergreen', -- breaking | today | this_week | evergreen
  duration_seconds  INT NOT NULL,
  s3_key            TEXT,                             -- raw upload path
  hls_key           TEXT,                             -- processed HLS manifest path
  cloudfront_url    TEXT,                             -- served URL
  thumbnail_url     TEXT,
  status            TEXT NOT NULL DEFAULT 'pending',  -- pending | processing | review | live | rejected
  hook_type         TEXT,                             -- pattern_interrupt | curiosity_gap | value_promise | social_proof
  intro_retention   FLOAT,                            -- updated from watch events
  completion_rate   FLOAT,                            -- updated from watch events
  published_at      TIMESTAMPTZ,
  created_at        TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at        TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE video_tags (
  video_id  UUID NOT NULL REFERENCES videos(id) ON DELETE CASCADE,
  tag       TEXT NOT NULL,
  PRIMARY KEY (video_id, tag)
);

-- ─────────────────────────────────────────
-- WATCH EVENTS (partitioned by month)
-- ─────────────────────────────────────────

CREATE TABLE watch_events (
  id                  BIGSERIAL,
  user_id             UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  video_id            UUID NOT NULL REFERENCES videos(id) ON DELETE CASCADE,
  watch_percent       FLOAT NOT NULL,       -- 0.0 to 1.0
  rewatched           BOOLEAN NOT NULL DEFAULT FALSE,
  session_id          UUID,
  device_type         TEXT,
  watched_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  PRIMARY KEY (id, watched_at)
) PARTITION BY RANGE (watched_at);

-- Create initial partitions
CREATE TABLE watch_events_2025_01 PARTITION OF watch_events
  FOR VALUES FROM ('2025-01-01') TO ('2025-02-01');
CREATE TABLE watch_events_2025_06 PARTITION OF watch_events
  FOR VALUES FROM ('2025-06-01') TO ('2025-07-01');
CREATE TABLE watch_events_2025_07 PARTITION OF watch_events
  FOR VALUES FROM ('2025-07-01') TO ('2025-08-01');
CREATE TABLE watch_events_2025_08 PARTITION OF watch_events
  FOR VALUES FROM ('2025-08-01') TO ('2025-09-01');
CREATE TABLE watch_events_2025_09 PARTITION OF watch_events
  FOR VALUES FROM ('2025-09-01') TO ('2025-10-01');

-- ─────────────────────────────────────────
-- SAVES & SHARES
-- ─────────────────────────────────────────

CREATE TABLE saves (
  user_id   UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  video_id  UUID NOT NULL REFERENCES videos(id) ON DELETE CASCADE,
  saved_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  PRIMARY KEY (user_id, video_id)
);

CREATE TABLE shares (
  id          BIGSERIAL PRIMARY KEY,
  user_id     UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  video_id    UUID NOT NULL REFERENCES videos(id) ON DELETE CASCADE,
  channel     TEXT NOT NULL DEFAULT 'dm',   -- dm | external
  shared_at   TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ─────────────────────────────────────────
-- DISCUSS (arc-gated discussion rooms)
-- ─────────────────────────────────────────

CREATE TABLE discuss_messages (
  id          BIGSERIAL PRIMARY KEY,
  arc_id      UUID NOT NULL REFERENCES arcs(id) ON DELETE CASCADE,
  user_id     UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  content     TEXT NOT NULL,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ─────────────────────────────────────────
-- PULSE (daily challenges)
-- ─────────────────────────────────────────

CREATE TABLE pulse_questions (
  id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  type            TEXT NOT NULL,          -- arc_callback | now_question | surprise
  question_text   TEXT NOT NULL,
  correct_answer  TEXT NOT NULL,
  insight_text    TEXT NOT NULL,          -- the "reward" shown after answering
  related_video_id UUID REFERENCES videos(id),
  related_arc_id  UUID REFERENCES arcs(id),
  submitted_by    UUID REFERENCES users(id), -- null = editorial
  status          TEXT NOT NULL DEFAULT 'pending', -- pending | approved | rejected
  created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE daily_pulse_assignments (
  question_id   UUID NOT NULL REFERENCES pulse_questions(id),
  assigned_date DATE NOT NULL,
  slot          SMALLINT NOT NULL CHECK (slot BETWEEN 1 AND 3),
  PRIMARY KEY (assigned_date, slot)
);

CREATE TABLE pulse_answers (
  user_id       UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  question_id   UUID NOT NULL REFERENCES pulse_questions(id) ON DELETE CASCADE,
  answered_at   TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  was_correct   BOOLEAN NOT NULL,
  PRIMARY KEY (user_id, question_id)
);

-- ─────────────────────────────────────────
-- INDEXES
-- ─────────────────────────────────────────

CREATE INDEX idx_videos_topic_status ON videos(topic_id, status);
CREATE INDEX idx_videos_arc ON videos(arc_id) WHERE arc_id IS NOT NULL;
CREATE INDEX idx_videos_published_at ON videos(published_at DESC) WHERE status = 'live';
CREATE INDEX idx_arc_follows_user ON arc_follows(user_id);
CREATE INDEX idx_saves_user ON saves(user_id);
CREATE INDEX idx_discuss_arc ON discuss_messages(arc_id, created_at DESC);
CREATE INDEX idx_watch_events_user_video ON watch_events(user_id, video_id);

-- ─────────────────────────────────────────
-- SEED: LAUNCH TOPICS (Tier 1)
-- ─────────────────────────────────────────

INSERT INTO topics (slug, name, tier, color_hex) VALUES
  ('ai-technology',      'AI & Technology',       1, '#6366f1'),
  ('economics-markets',  'Economics & Markets',   1, '#10b981'),
  ('geopolitics-news',   'Geopolitics & News',    1, '#f59e0b'),
  ('science',            'Science',               1, '#3b82f6'),
  ('history',            'History',               1, '#8b5cf6'),
  ('space-cosmos',       'Space & Cosmos',        1, '#06b6d4');

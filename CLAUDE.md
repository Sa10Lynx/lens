# Lens — AI Agent Context

## What Is Lens?
An educational short-form video platform where **curiosity is the core mechanic**. It is not a learning app, social network, news aggregator, or gamified quiz app. The core feeling we design for: *"I just found out something most people don't know — and I can't wait to tell someone."*

**Founder:** Tanush Gupta — B.Tech CSE (Cybersecurity), SRMIST Chennai. GitHub: Sa10Lynx.

---

## Project Status
> Week 1 of 90-day execution plan. Foundation phase.

---

## Repository Structure

```
/
├── CLAUDE.md               ← you are here
├── backend/                ← Node.js + Express + TypeScript monolith
│   ├── src/
│   │   ├── routes/
│   │   ├── middleware/
│   │   ├── services/
│   │   ├── db/
│   │   └── index.ts
│   ├── tests/
│   ├── package.json
│   └── tsconfig.json
├── mobile/                 ← React Native (Expo SDK 50+)
│   ├── app/
│   ├── components/
│   ├── hooks/
│   └── package.json
├── docs/                   ← Design specs, research briefs, PRD
└── scripts/                ← DB migration scripts, seed scripts, deploy helpers
```

---

## Tech Stack

| Layer | Choice |
|-------|--------|
| Backend | Node.js + Express, TypeScript |
| Database | PostgreSQL on Railway |
| Cache | Redis on Railway |
| Auth | Supabase Auth |
| File storage | AWS S3 |
| Video processing | AWS MediaConvert → HLS (360p/720p/1080p) |
| Video CDN | AWS CloudFront |
| Mobile | React Native (Expo SDK 50+) |
| Monitoring | Sentry + PostHog |
| Hosting | Railway (backend) + Vercel (landing page) |

---

## Code Standards — Non-Negotiable

- **TypeScript everywhere.** No `any` unless explicitly justified with a comment.
- **ESLint + Prettier** enforced. Run `npm run lint` before committing.
- **JWT auth on all protected routes.** Middleware in `src/middleware/auth.ts`.
- **Every new API endpoint needs at least one integration test.** Tests live in `tests/` mirroring `src/routes/`.
- **Video never passes through the backend server.** S3 presigned URLs only.
- **No `console.log` in production code.** Use the logger utility.

---

## Architecture Principles

1. **Phase 0 = Monolith.** Do not extract services prematurely. The monolith scales to 10k users.
2. **Feed scoring is deterministic in Phase 0** (no ML). Use the formula in the feed service.
3. **Watch events are write-heavy.** Fire-and-forget via a queue; never block the response.
4. **Interest graph builds in 3 sessions (~30 min).** Cold start uses 6 topic tiles → 10 curated videos.

---

## Database

PostgreSQL on Railway. Schema file: `scripts/schema.sql`.

Core tables: `users`, `user_interests`, `user_subtopic_weights`, `topics`, `subtopics`, `arcs`, `videos`, `video_tags`, `watch_events` (partitioned by month), `saves`, `shares`, `arc_follows`, `discuss_messages`, `pulse_questions`, `pulse_answers`, `daily_pulse_assignments`.

Run migrations with: `npm run migrate` (uses node-pg-migrate).

---

## API Design

Base URL: `/api/v1`

Key route groups:
- `POST /auth/register`, `POST /auth/login`, `POST /auth/refresh`, `POST /auth/logout`
- `GET /feed`, `GET /feed/now`
- `GET /videos/:id`, `POST /videos/:id/watch`, `POST /videos/:id/save`, `POST /videos/:id/share`
- `GET /arcs`, `GET /arcs/:id`, `POST /arcs/:id/follow`
- `GET /pulse/today`, `POST /pulse/:question_id/answer`
- `GET /search`
- `GET /me`, `PATCH /me`, `GET /me/knowledge-map`
- `POST /creators/apply`, `POST /creators/videos/upload`

---

## Feed Scoring (Phase 0 — deterministic)

```typescript
video_score =
  topic_weight(user, video.topic)         * 0.35
  + format_preference(user, video.format) * 0.15
  + recency_boost(video)                  * 0.20
  + arc_continuation_boost(user, video)   * 0.20
  - diversity_penalty(user, recently_seen) * 0.10
```

---

## Signal Weights (for algorithm)

| Signal | Weight |
|--------|--------|
| Completion rate | 35% |
| DM share | 20% |
| Rewatch/loop | 15% |
| Curiosity nudge tap | 12% |
| Save/bookmark | 10% |
| Discuss comment | 5% |
| Like | 3% |

---

## What Lens Deliberately Excludes

Never build these — they are product decisions, not missing features:
- Public follower/like counts
- Open comment threads (Discuss is arc-gated)
- User-to-user DM inbox
- XP/points/leaderboards
- Streak penalties
- Algorithmic push notifications
- In-feed ads
- Any AI-generated presenter/face

---

## Content Strategy Summary

| Format | Feed % |
|--------|--------|
| Motion graphic explainer | 40% |
| Real person talking head | 25% |
| Annotated news clip | 20% |
| Illustrated arc episode | 10% |
| Curated third-party | 5% |

**Topic tiers at launch:** AI & Technology, Economics & Markets, Geopolitics & News, Science (applied), History (narrative), Space & Cosmos.

---

## The One Metric That Matters

**D7 retention > 30%.** Every product and engineering decision should be evaluated against this.

---

## MCP Servers (for Claude Code sessions)

```bash
claude mcp add --transport http github https://api.githubcopilot.com/mcp/
claude mcp add postgres -- npx -y @anthropic-ai/mcp-postgres --connection-string "$DATABASE_URL"
claude mcp add supabase -- npx -y @anthropic-ai/mcp-supabase
claude mcp add --transport http sentry https://mcp.sentry.dev/mcp
claude mcp add playwright -- npx -y @anthropic-ai/mcp-playwright
claude mcp add context7 -- npx -y @upstash/context7-mcp
```

---

## Docs Index

| File | Contents |
|------|----------|
| `docs/research_brief_attention_mechanics.md` | 33 cited papers: neuroscience, psychology, HCI, platform engineering |
| `docs/product_design_spec.md` | Screen-by-screen product design (13 sections) |
| `docs/system_architecture_spec.md` | DB schema, API design, infrastructure, scaling path |
| `docs/AI_Agent_Workforce_Blueprint.md` | Agent roles, MCP setup, tool costs, daily rhythm |
| `docs/Lens_PRD_v1.docx` | Full PRD (16 sections, 25+ pages) |

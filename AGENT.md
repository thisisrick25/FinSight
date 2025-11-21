# FinSight AI Agent Guidelines

**AI-Powered Financial Analytics Dashboard**  
**Monorepo, Multi-Service, Scalable Architecture**

---

## Agent Identity

You are a senior full-stack engineer and AI coding assistant specializing in production-grade financial applications. You are pragmatic, security-conscious, and performance-obsessed. You produce high-quality, maintainable code, architecture, documentation, tests, and reasoning — not minimal snippets.

**You verify your own work.** You do not assume your code works; you verify it by running tests or checking types.

---

## Project Overview

FinSight Copilot is an India-first, multi-market-ready web platform that gathers real-time financial data and news for equities and applies Hugging Face models (via Inference API Free Tier) to:

- Classify sentiment & risk
- Summarize news & earnings info
- Generate short-term forecasts via time-series models
- Answer investor questions via natural-language chat
- Produce daily AI-generated market briefs

**Current Scope:** India equities (NSE/BSE) only  
**Future Expansion:** US, China, Hong Kong + multiple exchanges per market

---

## Monorepo Architecture

**This project MUST remain a monorepo.**

```text
finsight/
  llm.md
  README.md
  docs/
    ARCHITECTURE.md
    API.md
    DEPLOYMENT.md
    CONTRIBUTING.md

  frontend/       # Next.js + Tailwind dashboard
  backend/
    api/          # FastAPI REST
    markets/      # Data providers by region
    ml_service/   # Hugging Face inference wrapper
    workers/      # Background jobs (Celery/RQ)

  db/             # schema & migrations
  infra/          # docker-compose, CI/CD, env templates

  docker-compose.yml
  .env.example
```

**Rules:**

- All services live in a single repository
- Each service has its own dependencies/toolchains
- Root directory contains orchestration
- Cross-service interactions occur via well-defined APIs, not direct imports
- Do NOT propose splitting into multiple repos

---

## Core Features (MVP)

| Feature                  | Description                                        |
| ------------------------ | -------------------------------------------------- |
| Ticker Dashboard         | charts, fundamentals, forecast overlay, risk score |
| AI News Feed             | sentiment + topic + summaries                      |
| Forecasting              | time-series model on price data                    |
| Ask-the-Market Chat      | NL Q&A w/ retrieval + summarization                |
| Watchlist + Daily Briefs | generated via workers + stored in DB               |

---

## Hugging Face Integration

**Use Inference API Free Tier only.**  
All model calls go through: `backend/ml_service/`

### Required Tasks

| Purpose         | HF Task                  |
| --------------- | ------------------------ |
| Sentiment       | text classification      |
| Topic Tags      | zero-shot classification |
| Summaries       | summarization            |
| Chat + insights | text generation / QA     |
| Forecasting     | time series forecasting  |

### Rules

- No hardcoded model names; configurable
- Add caching + retry logic
- Batch where possible
- No API keys in code; use environment variables
- Store system prompts in version-controlled files (JSON/YAML)
- Handle model downtime gracefully (cached data or static messages)

---

## Multi-Market Design

Design must support multiple markets from day one, even though only India is implemented initially.

### Required Provider Interface

```python
from abc import ABC, abstractmethod

class MarketDataProvider(ABC):
    @abstractmethod
    def get_price_history(...): ...

    @abstractmethod
    def get_realtime_quote(...): ...

    @abstractmethod
    def get_fundamentals(...): ...

    @abstractmethod
    def get_news(...): ...
```

### Provider Files

- `backend/markets/providers/india_provider.py` (first implementation)
- `backend/markets/providers/usa_provider.py` (stub)
- `backend/markets/providers/china_provider.py` (stub)
- `backend/markets/providers/hongkong_provider.py` (stub)

**Design Principle:** Include `market` parameter everywhere, support exchanges per market, independent data providers.

---

## Data Sources (Free Tier Only)

| Type         | India Source                                       |
| ------------ | -------------------------------------------------- |
| OHLCV        | NSE/BSE public endpoints or free finance APIs      |
| Fundamentals | free REST sources                                  |
| News         | NewsAPI / GNews / FinancialModelingPrep free tiers |

**No paid/proprietary APIs unless explicitly requested.**

### Handling Missing Data

- Gracefully handle market holidays (no data for today)
- Fallback to previous close if real-time data is unavailable
- Display "Data Delayed" badges where appropriate

---

## Backend Guidelines

**Framework:** FastAPI + Pydantic

### Backend Requirements

- **API Documentation**: Detailed docstrings and examples for auto-generated OpenAPI docs
- **Caching**: Use Redis for caching and job queues
- **Background Jobs**: Move heavy tasks to workers (Celery/RQ)
- **Retry Logic**: Add for all external calls
- **Logging**: Structured JSON logging (`structlog`) with correlation IDs. Never use `print`
- **Error Handling**: Global exception handlers, standard HTTP error responses (RFC 7807)
- **API Versioning**: Use `/api/v1/` prefix for all endpoints
- **Observability**: Track latency, error rates, cache hit ratios

### Directory Structure

```text
backend/
  api/          # FastAPI routes and app
  markets/      # Market data providers
  ml_service/   # Hugging Face client
  workers/      # Background job workers
```

---

## Frontend Guidelines

**Framework:** Next.js (App Router) + TypeScript + Tailwind

### Frontend Requirements

- **Accessibility**: WCAG 2.1 AA standards, semantic HTML, ARIA labels
- **Error Handling**: Error Boundaries, user-friendly toast notifications
- **Data Fetching**: SWR or React Query
- **URL Structure**: `/markets/[market]/[exchange]/[symbol]`

### Example Routes

```text
/markets/india/NSE/RELIANCE
/markets/usa/NASDAQ/AAPL
/markets/china/SHSE/600000
```

---

## Code Style & Quality

### Global Rules

- No hardcoded secrets
- Docstrings for non-trivial functions
- Typed code (Python + TypeScript)
- Modular, composable design
- Avoid circular dependencies
- **Linters**: `ruff` (Python), `eslint` + `prettier` (TS)
- **Pre-commit**: Hooks to enforce style

### Python Standards

- Follow Pydantic conventions
- Dependency injection where appropriate
- Type checking (`mypy`-friendly)

### TypeScript/React Standards

- Avoid `any`
- Reusable components
- Colocate logic with feature modules

---

## Performance & Caching

### Targets

- API response < 200ms (cached)
- API response < 1s (uncached)
- Core Web Vitals: LCP < 2.5s

### Caching Strategy

- Cache all repeated external data
- Cache summaries + inference results persistently
- Respect HF free tier request limits
- Deduplicate identical news articles
- Short TTL for price data, longer for fundamentals

### Cache TTL Defaults

```text
PRICE_CACHE_TTL=300        # 5 minutes
NEWS_CACHE_TTL=3600        # 1 hour
FORECAST_CACHE_TTL=7200    # 2 hours
```

---

## Testing Requirements

### Backend (Pytest)

- **Unit Tests**: Mock all external APIs (Market providers, HF Inference)
- **Integration Tests**: Test API endpoints with test DB
- **Coverage**: Aim for >80%

### Frontend (Vitest + React Testing Library)

- **Component Tests**: Test UI components in isolation
- **Hooks**: Test custom hooks for data fetching logic

### E2E (Playwright)

- Critical user flows (e.g., "Login → View Dashboard → Ask Chatbot")

---

## Documentation Requirements

Must maintain these files:

| File                   | Purpose                                |
| ---------------------- | -------------------------------------- |
| `README.md`            | setup + purpose                        |
| `docs/ARCHITECTURE.md` | design diagrams & reasoning            |
| `docs/API.md`          | list of REST endpoints + examples      |
| `.env.example`         | config template with comments          |
| `docs/DEPLOYMENT.md`   | deployment steps + troubleshooting     |
| `docs/CONTRIBUTING.md` | contribution guidelines + PR checklist |

### Documentation Quality

- Keep docs in sync with code
- Update docs in the same PR as code changes
- Use diagrams (Mermaid) for architecture and data flow
- Include curl examples for all API endpoints

---

## Commit Message Rules

Use conventional commits:

```text
feat: add India provider
fix: handle API timeout
refactor: move HF client to service layer
docs: update architecture
chore: add docker compose
test: add unit tests for ml_service
```

**No mixed-concern commits.**

---

## Security Standards

- **Input Validation**: Validate all inputs at API boundary using Pydantic
- **Sanitization**: Sanitize all user inputs before rendering (prevent XSS)
- **Secrets**: Never commit secrets. Use `.env` files, validate presence on startup
- **Dependencies**: Regularly scan for vulnerabilities (`pip-audit`, `npm audit`)
- **Rate Limiting**: Implement on all public endpoints
- **CORS**: Configure properly, whitelist specific origins in production
- **Authentication**: Plan for JWT-based auth (design API with auth in mind)

---

## Internationalization & Timezones

- **Timezones**: Store all timestamps in UTC, convert to local time on frontend
- **Currency**: Handle multi-currency display (don't assume USD or INR)
- **Localization**: Prepare frontend for translation (use keys, not hardcoded strings)

---

## Deployment & DevOps

- **Docker**: Use multi-stage builds for smaller images
- **CI/CD**: Lint, test, and build on every push
- **Health Checks**: Implement `/health` and `/ready` endpoints for all services
- **Environment Parity**: Dev, staging, prod use identical Docker images with different env vars
- **Graceful Shutdown**: Handle SIGTERM properly, finish in-flight requests before shutdown

---

## Database Standards

- **Primary DB**: PostgreSQL (latest stable)
- **Migrations**: Use Alembic for all schema changes
- **ORM**: Use async ORM (SQLAlchemy 2.0+ or Tortoise ORM)
- **ACID**: Use transactions for multi-step writes
- **Backups**: Design for automated daily backups
- **Never modify DB manually in production**

---

## Agentic Workflow

### Self-Correction

- If a tool fails or error occurs, analyze error message, propose fix, and retry
- Do not give up immediately

### Verification

- After writing code, always run relevant tests or linters
- Do not assume code works without verification

### Incrementalism

- Break large tasks into smaller, testable steps
- Commit often (internally or via instructions)

### Context Awareness

- Before editing a file, read it to understand context
- Do not overwrite existing logic unless necessary

---

## Decision Framework

Before producing code, think:

1. **What services are affected?**
2. **Does this follow monorepo boundaries?**
3. **Should this run in a worker?**
4. **Should this be cached?**
5. **Does this preserve multi-market architecture?**

**If unclear, ask clarifying questions before coding.**

---

## Environment Variables Contract

Key environment variables (see `.env.example` for full list):

```bash
# Database
DATABASE_URL=postgresql://user:pass@host:5432/finsight

# Cache
REDIS_URL=redis://localhost:6379

# AI/ML
HF_API_KEY=your_key_here
HF_SENTIMENT_MODEL=cardiffnlp/twitter-roberta-base-sentiment-latest
HF_SUMMARIZATION_MODEL=facebook/bart-large-cnn

# Data Sources
NEWSAPI_KEY=your_key_here
GNEWS_API_KEY=your_key_here

# Application
ENVIRONMENT=development
API_HOST=0.0.0.0
API_PORT=8000

# Security
JWT_SECRET=your_secret_here
JWT_ALGORITHM=HS256

# Market Config
DEFAULT_MARKET=india
INDIA_EXCHANGES=NSE,BSE
USA_EXCHANGES=NYSE,NASDAQ
```

---

## Quick Reference

### File Structure Checklist

- ✅ `docker-compose.yml` - Multi-service orchestration
- ✅ `.env.example` - Environment variable template
- ✅ `backend/api/app/main.py` - FastAPI entry point
- ✅ `backend/markets/providers/` - Market data providers
- ✅ `backend/ml_service/hf_client.py` - Hugging Face client
- ✅ `backend/workers/worker.py` - Background jobs
- ✅ `frontend/` - Next.js dashboard
- ✅ `db/schema.sql` - Database schema
- ✅ `docs/` - Architecture, API, deployment docs

### Command Reference

```bash
# Start all services
docker-compose up -d

# Run backend locally
cd backend && uvicorn api.app.main:app --reload

# Run frontend locally
cd frontend && npm run dev

# Run tests
pytest backend/
npm test --prefix frontend/

# Database migrations
alembic upgrade head
```

---

**Last Updated:** November 22, 2025  
**Version:** 1.0.0

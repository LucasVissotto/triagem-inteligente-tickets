# Smart ticket triage with n8n + LLM

[![testes](https://github.com/LucasVissotto/triagem-inteligente-tickets/actions/workflows/testes.yml/badge.svg)](https://github.com/LucasVissotto/triagem-inteligente-tickets/actions/workflows/testes.yml)

**CI:** GitHub Actions runs the pre-filter tests (`scripts/testes-prefiltro.js`) and validates the workflow JSONs on every push/pull request to `main`.

**Smart ticket triage with n8n + LLM** — a personal project that automates the first pass of B2B technical support triage, built and evaluated end to end.

### How it works

```
Form/Webhook → exact-duplicate filter → deterministic pre-filter (impact × deadline
signals + PII masking) → LLM classification (gpt-4o-mini, validated JSON with a
confidence score) → knowledge-base retrieval (embeddings + cosine similarity,
top-3) → LLM draft reply → priority routing → Trello card for analyst review
```

- **Deterministic guardrails around the LLM:** a rule-based pre-filter separates *impact* from *deadline* (a ticket is only `critical` with high impact **and** a deadline today), masks PII (email/CPF/CNPJ/phone) before anything reaches the model, and caps the model's self-reported confidence at 0.5 when the ticket is vague.
- **Human in the loop:** low-confidence tickets (< 0.6) and possible semantic duplicates land on a **Review** list instead of being auto-routed. The draft reply is never sent automatically — an analyst reviews every card.
- **Fallback:** if the LLM call fails, a deterministic classifier takes over, marks confidence 0.4, and routes the ticket to Review. No ticket is ever lost.
- **Semantic deduplication:** each ticket's embedding is compared against the last 100 tickets (cosine ≥ 0.80 flags a possible duplicate for human review instead of silently dropping it).
- **SLA and routing:** every card carries the responsible team (by category) and a first-response SLA deadline (by priority).
- **Feedback loop:** analysts log classification corrections through a form into a spreadsheet; a metrics dashboard tracks volume, average confidence, review rate, and corrections by field.

### Evaluation

Measured against answer keys, not impressions:

| Battery | Score |
|---|---|
| 10 tickets, prompt v1 → v2 | 33/40 → 35/40 fields (priority 10/10) |
| 30 tickets, prompt v8 | 109/120 fields (90.8%) |
| 30 tickets, prompt v9 | 112/120 fields (93.3%) |
| 30 tickets, prompt v10 | 112/120 fields (93.3%) |
| 50 tickets (30 + 20 foreign-trade cases), prompt v10 | 181/200 fields (90.5%) |
| 50 tickets, prompt v11 | **194/200 fields (97%)** — category 50/50, priority 46/50, sentiment 48/50, missing-info 50/50 |

Each prompt revision targeted the error patterns found in the previous battery (e.g., desperate tone ≠ real criticality, empty report ≠ high priority, DUIMP rejection = system error). Full results in `avaliacao.md`, prompts in `prompts.md`.

### Stack

n8n (Community, self-hosted via Docker) · OpenAI gpt-4o-mini + text-embedding-3-small · Google Sheets (knowledge base + logs, via Apps Script) · Trello · PowerShell test battery.

### Limitations (honest ones)

- Knowledge base is a spreadsheet; retrieval embeds the whole base per ticket — fine at this scale, a vector database would be the production step.
- Semantic-duplicate history lives in workflow static data (last 100 tickets) and resets if the workflow is re-imported.
- All test tickets are fictional; the 97% figure is on synthetic data with an answer key, not production traffic.

### Validation highlights (v11)

- **Fallback tested for real:** the classifier model was swapped for an invalid name and a ticket sent through the webhook — the card landed on the Review list with confidence 0.4, classified by deterministic rules only. No ticket lost with the LLM down.
- **Semantic dedup calibrated:** the initial 0.92 threshold never fired on paraphrases; at 0.80, a reworded DUIMP-rejection ticket matched the original at 0.87 similarity and was flagged for human review.
- **Dashboard:** 326 tickets logged at v11 publication, average confidence 0.78, 24.8% routed to review, 20.2% missing information.

Portuguese version with screenshots: `README.md`. Full evaluation in `avaliacao.md`, prompts in `prompts.md`, exported workflows in `workflow.json` and `workflow-correcao-feedback.json` (credentials removed; Apps Script URL is a placeholder).

### Update v12 (2026-12-25) — decision trail, draft evaluation, bigger knowledge base, cost/latency

- **Decision trail on the card:** every card records which rule decided what, for audit — deterministic pre-filter signals (impact, deadline, urgent tone, short description), LLM vs. fallback classification, confidence cap applied, semantic duplicate with similarity, top RAG chunk, and why the card landed on that list. Suggested by a peer on the project post, shipped in v12.
- **SLA in local time:** first-response deadline now formatted in `America/Sao_Paulo` instead of UTC.
- **Deterministic draft evaluation:** new `AvaliaRascunho` node with 4 no-AI checks — draft uses the knowledge-base solution, asks for information when it's missing, doesn't invent menu paths or resolution deadlines, and keeps a professional tone. Score 0–4 on the card, in the log, and averaged on the dashboard.
- **Knowledge base expanded:** from 8 to **24 items** (2 new per category, foreign-trade cases included). On the DUIMP-rejection test case, top-chunk similarity rose from ~0.4 to **0.75**.
- **Cost and latency per ticket:** duration and estimated cost logged via Apps Script (`apps-script.gs`, now versioned in the repo) and summarized on the dashboard. On the 50-ticket battery re-run on v12 (2026-12-25): **classification 193/200 fields (96.5%), average draft score 3.9/4, average duration ~5.7s, cost ~US$ 0.00029/ticket** — details in `avaliacao.md`. Dashboard at v12 publication: **328 tickets, average confidence 0.77, 25.3% routed to review, 20.4% missing information**.

Screenshots in the Portuguese `README.md` (`docs/card-trilha-decisao-1.jpg`, `docs/card-trilha-decisao-2.jpg`, `docs/fluxo-n8n-v12.jpg`, `docs/dashboard-v12.jpg`).

### Update v13 (2026-12-25) — prompt v12, form entry, SLA alert, tests

- **Classification prompt v12**: rules derived from the previous battery's errors (blocked user without same-day deadline = medium; rejected DUIMP / Portal Único down = critical; blank screen = medium; frustrated sentiment for slow queries, save errors and next-day shipments). 50-ticket battery rerun: **196/200 fields (98%)**, average draft score 3.9/4 — best score in the series. See `avaliacao.md` and `prompts.md`.
- **Form as entry point**: Form Trigger wired into the same flow as the webhook (title + description), validated with a real ticket producing a critical card with the decision trail.
- **SLA alert** (`workflow-alerta-sla.json`): hourly schedule lists cards in the Critica list, filters those idle for over 1h (first-response SLA) and posts an alert comment on the card.
- **Pre-filter tests** (`scripts/testes-prefiltro.js`): fixed cases for the deterministic signal logic, runnable outside n8n with `node scripts/testes-prefiltro.js`.

![Card created from the form](docs/card-formulario-v13.jpg)

## v14 update (2026-12-25) — email intake, attachment, per-team metrics and validated SLA alert

- **Email intake (IMAP)**: third entry point, alongside the form and webhook. Subject becomes the title, body becomes the description; the pre-filter reads `subject`/`text` in addition to the form fields. Validated with a real email producing a critical card with decision trail and 4/4 draft score.
- **Form attachment**: optional file field; the attachment name is recorded on the card (the binary does not survive the Code nodes, so the file name is what gets registered).
- **Classification prompt v13**: rules from the remaining battery errors. 50-ticket battery: **195/200 fields (97.5%)**, draft score 3.9/4. Series: 194 → 193 → 196 → 195, stable around 97–98% (see `avaliacao.md`).
- **Per-team and correction metrics on the dashboard**: volume per responsible team (via category) and analyst corrections per field — the feedback loop showing which field the model gets wrong most.
- **SLA alert validated**: the `alerta-sla` workflow automatically commented on a critical card idle for over 1h, with no manual intervention.

![Card created from email](docs/card-email-v14.jpg)

![Board with automatic SLA alert comment](docs/quadro-alerta-sla-v14.jpg)

### Documentation

Full technical write-up (in Portuguese): [`docs/resumo-completo.md`](docs/resumo-completo.md) — architecture, every node in the flow, code and prompts explained, evaluations and the v1→v14 evolution, with screenshots.

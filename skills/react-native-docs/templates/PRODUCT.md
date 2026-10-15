---
ownership: co-owned
last-updated: {{DATE}}
updated-by: /rn-docs
---

# Product

> Question: What does this app serve, and which user journeys matter?
> Audience: Engineers, QA, and product. This is the human-readable map of the domain.
> Update trigger: New user journey, changed entry point, or newly discovered flow during brownfield analysis.
> Honesty rule: Every business-rule claim carries a `file:line` citation. Inferred behaviour is marked `[inferred]`. Intent not evidenced in code goes to Open Questions.

## Domain overview

<!-- One paragraph. What does the app do? Who are the primary users? What is the core outcome? -->

{{DOMAIN_OVERVIEW}}

## Flow index

| Flow | Business outcome | Entry point | Modules | Key API(s) | Status |
|------|-----------------|-------------|---------|------------|--------|
| {{FLOW_NAME}} | {{OUTCOME}} | {{ROUTE_OR_SCREEN}} | {{MODULES}} | {{APIS}} | documented |

> Status values: `documented` (has a block below), `partial` (block below is incomplete), `indexed-only` (no block yet), `documented-at <path>` (journey lives in that unit FEATURE.md; do not also write a block here).
> `/rn-docs` asks which `indexed-only` flows to expand if the index exceeds 15 rows. Do not expand a flow whose status is `documented-at <path>` — use `/rn-docs --scope` on that unit instead.
> Full `/rn-docs` (no `--scope`) never auto-creates FEATURE.md files. `/rn-docs --scope` writes FEATURE.md under `{docs_dir}/units/` or `{docs_dir}/flows/` and sets status to `documented-at <path>`. `<path>` is relative to `{docs_dir}`.

## Navigation overview

<!-- One system-level mermaid diagram showing how the primary flows connect. -->
<!-- Keep it at route-group level; individual screens are details. -->

```mermaid
flowchart LR
  A["(auth)"] -->|sign in| B["(tabs)"]
  B --> C[orders]
  B --> D[profile]
  C --> E["order detail"]
```

---

## Flow: {{FLOW_NAME}}

**Purpose:** {{PURPOSE}}

**Happy path:**

1. User {{ACTION}} at `{{file:line}}`
2. App calls `{{API_ENDPOINT}}` via `{{hook:file:line}}`
3. On success: {{RESULT}} → navigates to `{{route}}`

**Business rules:**
- {{RULE}} — `{{file:line}}`
- [inferred] {{INFERRED_RULE}} — `{{file:line}}`

**Error paths:**
- {{ERROR_CONDITION}} → {{HANDLING}} — `{{file:line}}`

**External dependencies:** {{EXTERNAL_SERVICES}}

---
<!-- Repeat the above block for each documented flow. -->
<!-- Flows with status indexed-only do not have a block — they live in the index table only. -->
<!-- Flows with status documented-at <path> do not have a block here — the block lives in that FEATURE.md. -->

## Open questions

<!-- Business intent that could not be determined from code. Never record these as facts. -->
<!-- Format: "What is the expected behaviour when X happens?" — file:line (where the ambiguity is) -->

| Question | File | Found during |
|----------|------|-------------|
| — | — | — |

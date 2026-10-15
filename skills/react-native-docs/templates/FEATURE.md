---
ownership: co-owned
last-updated: {{DATE}}
updated-by: /rn-docs
---

# Feature: {{UNIT_NAME}}

> Question: What does this unit serve, and which journeys live here?
> Audience: Engineers, QA, and the agent during triage of this unit.
> Written by: `/rn-docs --scope {{SCOPE_ARG}}`
> App map: `{docs_dir}/PRODUCT.md` indexes this file. Do not copy app-wide domain or the stack radar here.
> Honesty rule: Every business-rule claim carries a `file:line` citation. Inferred behaviour is marked `[inferred]`. Intent not evidenced in code goes to Open Questions.

## Domain

<!-- One paragraph. What does this unit do? Who uses it? What is the core outcome? -->

{{UNIT_DOMAIN_OVERVIEW}}

## Flow index

| Flow | Business outcome | Entry point | Key API(s) | Status |
|------|-----------------|-------------|------------|--------|
| {{FLOW_NAME}} | {{OUTCOME}} | {{ROUTE_OR_SCREEN}} | {{APIS}} | documented |

> Status values: `documented` (has a block below), `partial` (block below is incomplete), `indexed-only` (no block yet).

## Navigation

<!-- Unit-level mermaid only. App-wide topology lives in {docs_dir}/PRODUCT.md. -->

```mermaid
flowchart LR
  A[{{ENTRY}}] --> B[{{SCREEN}}]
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
<!-- Repeat the above block for each documented flow in this unit. -->
<!-- Flows with status indexed-only do not have a block — they live in the index table only. -->

## Shape

<!-- Directory tree of this unit only. -->

```
{{UNIT_DIRECTORY_TREE}}
```

## Dependency rules

<!-- What this unit may import, and what is forbidden. -->

- Allowed: `{{allowed import}}`
- Forbidden: `{{forbidden import}}`

## Open questions

<!-- Business intent that could not be determined from code. Never record these as facts. -->

| Question | File | Found during |
|----------|------|-------------|
| — | — | — |

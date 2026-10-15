---
ownership: co-owned
last-updated: {{DATE}}
updated-by: /rn-docs
---

# Structure

> Question: What shape is this codebase?
> Audience: New contributors, code reviewers, and the agent during triage and scaffold.
> Update trigger: Any structural change — new module, new navigation segment, change to layer boundaries.
> Product domain and journeys live in `{docs_dir}/PRODUCT.md`. Do not duplicate them here.
> Unit journeys may live in `{docs_dir}/units/<unit>/FEATURE.md` or `{docs_dir}/flows/<slug>/FEATURE.md`. Do not copy those flow blocks here.

## Layout style

<!-- Choose one and remove the other -->
- [ ] Feature-first (see `react-native-standards/references/architecture-feature-first.md`)
- [ ] Layer-first (see `react-native-standards/references/architecture-layer-first.md`)

## Module / directory map

<!-- For brownfield: derived from actual directory scan by rn-codebase-analyzer. -->
<!-- For greenfield: prescriptive target. -->

```
{{DIRECTORY_TREE}}
```

## Layer or feature boundaries

<!-- Describe what each top-level directory or feature folder is responsible for. -->
<!-- One line per entry. E.g. "features/auth/ — authentication, session management, token refresh" -->

| Path | Responsibility |
|------|---------------|
| {{PATH}} | {{RESPONSIBILITY}} |

## Dependency rules

<!-- What imports what? What is forbidden? -->

- `{{allowed import direction}}`
- `{{forbidden import pattern}}`

## Navigation topology

<!-- How are screens organised? Expo Router segment names or React Navigation stack names. -->
<!-- Show the top-level tree; no need to list every leaf screen. -->

```
{{NAVIGATION_TREE}}
```

## State ownership

| State type | Home | Notes |
|------------|------|-------|
| Server / remote | TanStack Query (query cache) | Invalidated on mutation |
| Client / UI | Zustand store | {{store file path}} |
| Form | React Hook Form | Local to screen |
| Shared values (animation) | Reanimated `useSharedValue` | UI thread only |

## Data flow

<!-- Describe the path a server response takes from network to screen. -->
<!-- E.g.: API client → query fn → TanStack Query cache → hook → screen component -->

{{DATA_FLOW_DESCRIPTION}}

## Key external dependencies

<!-- List external services (auth provider, push, analytics, maps) and how the app talks to them. -->

| Service | SDK / library | Notes |
|---------|---------------|-------|
| {{SERVICE}} | {{LIBRARY}} | {{NOTES}} |

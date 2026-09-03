---
last_reviewed: 2026-09-03
rn_version: "0.87"
expo_sdk: "56"
react_version: "19.2"
review_interval_days: 90
---

# React Native Stack Radar

Living source of truth for the Principal React Native Engineer skill set. Updated only via `/rn-radar`. Every entry carries a status and a date first seen so the time-bomb guard in `/rn-triage` can act on it.

## Current Stable Versions

| Component | Version | Notes |
|-----------|---------|-------|
| React Native | 0.87 | Strict TypeScript API default. Metro 0.87. Node ≥22, AGP 9, Kotlin 2.0+ |
| Expo SDK | 56 | Bundles RN 0.85, React 19.2, Hermes v1. SDK 57 (canary) will bundle RN 0.87 |
| React | 19.2 | React Compiler (opt-in) |
| TypeScript | 5.6+ | Strict mode required |
| Hermes | v1 (default) | Faster startup; JIT removed — no eval() |

## Toolchain Requirements (RN 0.87)

| Tool | Minimum |
|------|---------|
| Node.js | 22 |
| Android Gradle Plugin | 9 |
| Kotlin | 2.0+ |
| Xcode | 16+ (iOS 17+ SDK) |
| Ruby | 3.3+ (CocoaPods) |

## Recommended Stack by Layer

### Framework

| Pick | Rationale |
|------|-----------|
| Expo managed workflow (SDK 56) | Full EAS integration, auto-linking, config plugins. Default for new projects. |
| Expo bare workflow | When a config plugin is unavailable or deep native customisation is required. |
| Vanilla RN | Only if Expo is explicitly ruled out by the business. |

### Navigation

| Pick | Rationale |
|------|-----------|
| **Expo Router v4** (file-based) | Drops down to React Navigation. Deep-link and web-URL support out of the box. First choice for all new projects. |
| React Navigation v7 (manual) | When Expo Router is not viable. |

### State

| Layer | Pick | Notes |
|-------|------|-------|
| Server state | **TanStack Query v5** | Caching, background refetch, optimistic updates, offline persistence |
| Client/UI state | **Zustand v5** | Single-store, middleware, MMKV persist adapter |
| Atomic client state (alternative) | **Jotai v2** | Fine-grained atoms, derived state; prefer when avoiding a global store |
| Forms | **React Hook Form + Zod** | Uncontrolled inputs, schema validation, RHF Controller for RN |

### Storage

| Pick | Use case |
|------|----------|
| **MMKV** | Fast synchronous key-value; primary persistence layer |
| **expo-secure-store** | Tokens, credentials; hardware-backed on iOS |
| **expo-sqlite / Drizzle** | Relational local data |
| AsyncStorage | Only to maintain legacy compatibility |

### Styling

| Pick | Rationale |
|------|-----------|
| **NativeWind v4** | Tailwind ergonomics, zero runtime, New Architecture native |
| **Unistyles v3** | Strongly typed design tokens; prefer for design-system-heavy apps |
| `StyleSheet.create` | Always valid as the base; the above wrap it |

### Animation and Gestures

| Pick | Version | Notes |
|------|---------|-------|
| **Reanimated** | 4+ | UI-thread worklets; only supports New Architecture (SDK 55+) |
| **Gesture Handler** | 2.20+ | Compose with Reanimated for gesture-driven animation |
| Layout animations | via Reanimated | `FadeIn`, `FadeOut`, `Layout` transition presets |

### Lists

| Pick | Notes |
|------|-------|
| **LegendList** | Primary; virtualized, New Architecture native |
| **FlashList v4** | Alternative; also New Architecture |
| `FlatList` | Only for simple non-performance-critical lists |
| `ScrollView` | Only for static content that fits on screen |

### Images

| Pick | Notes |
|------|-------|
| **expo-image** | Blurhash, cross-platform, New Architecture |

### Networking

| Pick | Notes |
|------|-------|
| **TanStack Query** + fetch or Axios | Always via a typed API layer; screens never call fetch directly |
| tRPC (optional) | Full-stack TypeScript type safety when backend is also JS/TS |

### Build and Distribution

| Pick | Notes |
|------|-------|
| **EAS Build** | Cloud builds for iOS and Android |
| **EAS Submit** | App Store + Play Store submission |
| **EAS Update** | OTA JS-only updates |

### Error Monitoring

| Pick | Notes |
|------|-------|
| **Sentry** | Crash reporting, performance, session replay |

### Testing

| Layer | Pick | Notes |
|-------|------|-------|
| Unit / component | **Jest 30 + React Native Testing Library** | Node.js environment; replaces `react-test-renderer` |
| E2E | **Maestro** | YAML-based, zero native deps, fast CI setup |
| E2E (gray-box) | **Detox** | Deep native synchronisation; nightly / pre-release cadence |

### Linting and Formatting

| Pick | Notes |
|------|-------|
| **Biome** | Primary formatter + linter (replaces Prettier, covers most ESLint rules) |
| **ESLint + `expo lint`** | Expo/RN-specific rules; keep alongside Biome for framework checks |
| **TypeScript strict** | Non-negotiable. `"strict": true` in tsconfig |

### Monorepo (when needed)

| Pick | Notes |
|------|-------|
| **pnpm workspaces + Turborepo** | Standard. `node-linker=hoisted` required for RN native modules |
| NX | Alternative for teams familiar with it |
| Yarn workspaces | Acceptable; avoid Berry (PnP incompatible with Metro) |

### Native Modules

| Pick | Notes |
|------|-------|
| **Expo Modules API** | First choice for new native modules. Swift/Kotlin. |
| **Nitro Modules** | High-performance C++ shared logic; use when JSI performance is the bottleneck |
| Old Architecture NativeModules | Blocked by time-bomb guard. Frozen since RN 0.82 |

## Frozen / Deprecated — Time-Bomb Guard

Any code relying on the items below must be flagged by `/rn-triage`. Do not introduce new usage; do not upgrade to it.

| Item | Status | Frozen/EOL | Reason |
|------|--------|------------|--------|
| Legacy Architecture (Bridge) | FROZEN | Jun 2025 | Removed in RN 0.82. No new features or fixes. |
| `react-test-renderer` | DEPRECATED | SDK 55 | Replaced by React Native Testing Library |
| Old Architecture `NativeModules` API | FROZEN | RN 0.82 | Use Expo Modules API or Nitro |
| AsyncStorage (new usage) | SUNSET | — | Superseded by MMKV; retain only for migration paths |
| LiveData / MobX (new usage) | AVOID | — | Community preference shifted to Zustand/Jotai/TanStack Query |
| Redux (new projects) | AVOID | — | Acceptable in existing Redux codebases; do not start new projects with it |
| XML layouts / View Binding | N/A RN | — | Android-only artefact; not applicable |
| `GlobalScope` coroutines | N/A RN | — | Android-only; see android-standards skill |
| Yarn Berry PnP | INCOMPATIBLE | — | Metro cannot resolve PnP symlinks |
| ESLint v8 | EOL | Oct 2024 | Migrate to ESLint v9 flat config |
| Detox as primary E2E (new projects) | RECONSIDER | — | Maestro preferred for new projects unless deep native sync is required |
| Expo Go (production debugging) | LIMITED | SDK 55 | New Architecture apps must use development builds |

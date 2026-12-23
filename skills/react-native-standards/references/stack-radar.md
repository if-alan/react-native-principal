---
last_reviewed: 2026-10-16
rn_version: "0.88"
expo_sdk: "58"
react_version: "19.3"
review_interval_days: 90
---

# React Native Stack Radar

Living source of truth for the Principal React Native Engineer skill set. Updated only via `/rn-radar`. Every entry carries a status and a date first seen so the time-bomb guard in `/rn-implement` can act on it.

## Current Stable Versions

| Component | Version | Notes |
|-----------|---------|-------|
| React Native | 0.88.0 | Strict TypeScript API default. Metro ≥0.87.1. Published 2026-10-15. 0.87 remains supported and is no longer latest. |
| Expo SDK | 58 | RN 0.88, React 19.3.0. `create-expo-app` still scaffolds SDK 57 until Expo Go 58 is on the stores; SDK 58 needs `--template default@sdk-58` and a dev build. |
| React | 19.3 | Pin 19.3.0 (latest patch 19.3.1). React Compiler stays opt-in for existing apps. Do not assume React DOM View Transitions work in React Native. |
| TypeScript | ~6.0.3 | SDK 58 blank templates. Strict mode required. TypeScript 7.0.2 is not the template pin; `typescript-eslint` peers `typescript <6.1.0`. |
| Hermes | v1 (only) | Default and only engine on 0.87 and 0.88. JIT and static JS-to-native were not shipped. |

## Toolchain Requirements (RN 0.88 / Expo SDK 58)

| Tool | Minimum |
|------|---------|
| Node.js | ≥22.13. Also 24.3+ and 26+. Odd lines 23 and 25 are unsupported. SDK 56’s documented minimum remains 20.19. |
| Android Gradle Plugin | 9. Required until AGP 10: `android.builtInKotlin=false` and `android.newDsl=false`. |
| Kotlin | 2.0+ (bundled 2.2.0 on RN 0.87) |
| JDK | 17 |
| Android SDK | compileSdk and build-tools 37, targetSdk 36, `minCompileSdk` 34. SDK 56/57 stay on compileSdk 36 and targetSdk 36. |
| Xcode | 26.4+ for Expo SDK 58. The RN support table lists ≥26.0 for 0.87/0.88. Deployment target iOS 16.4+. SDK 58 uses the iOS 27 scene lifecycle. |
| Ruby | 3.3+ (CocoaPods). CocoaPods stays the default iOS path. |
| Swift Package Manager | Experimental opt-in (`npx react-native spm`). Not for production. SDK 58 only lays Expo autolinking groundwork. |

## Recommended Stack by Layer

### Framework

| Pick | Rationale |
|------|-----------|
| Expo managed workflow (SDK 58) | Full EAS integration, auto-linking, config plugins. Default for new projects. |
| Expo bare workflow | When a config plugin is unavailable or deep native customisation is required. |
| Vanilla RN | Only if Expo is explicitly ruled out by the business. |

### Navigation

| Pick | Rationale |
|------|-----------|
| **expo-router 58.0.20** (file-based) | First choice for Expo apps. Do not import `@react-navigation/*` beside it; use `expo-router/react-navigation`. SDK 58 adds loaders, SSR, middleware, and native tabs. Previous line: SDK 56 `expo-router` 56.2.21. |
| React Navigation v7 (manual) | When Expo Router is not viable. Core 7.24.0. v8 is alpha; do not adopt. |

### State

| Layer | Pick | Notes |
|-------|------|-------|
| Server state | **TanStack Query v5** | Caching, background refetch, optimistic updates, offline persistence |
| Client/UI state | **Zustand v5** | Single-store, middleware, MMKV persist adapter |
| Atomic client state (alternative) | **Jotai v3** (3.0.1) | ESM-only. `atomFamily` moves to `jotai-family`. `loadable` becomes `unwrap`. `jotai/babel`, `setSelf`, and `delay` are removed. Min React 18, TypeScript 5.5, Node ≥22.12. |
| Forms | **React Hook Form + Zod** | Uncontrolled inputs, schema validation, RHF Controller for RN |

### Storage

| Pick | Use case |
|------|----------|
| **MMKV** | Fast synchronous key-value; primary persistence layer |
| **expo-secure-store** | Tokens, credentials; hardware-backed on iOS |
| **expo-sqlite / Drizzle** | Relational local data. SDK 58 removes libSQL (`syncLibSQL`, `libSQLOptions`; `useLibSQL` is a no-op). Drizzle stable 0.45.4. Do not adopt `drizzle-orm@rc` or `expo-sqlite@next`. |
| AsyncStorage | Only to maintain legacy compatibility |

### Styling

| Pick | Rationale |
|------|-----------|
| **NativeWind 4.2.7** | Tailwind ergonomics, New Architecture native. Conditional styles still run at runtime. v5 is `5.0.0-rc.0` and is not a production pin. |
| **Unistyles 3.5.3** | Strongly typed design tokens; prefer for design-system-heavy apps. 3.4.0+ requires React Native ≥ 0.81. |
| `StyleSheet.create` | Always valid as the base; the above wrap it |

### Animation and Gestures

| Pick | Version | Notes |
|------|---------|-------|
| **Reanimated** | 4.7.1 | UI-thread worklets. New Architecture only. Peer `react-native-worklets` 0.13.x. 4.7 makes the light-tree layout-animations engine the default (`USE_LEGACY_LAYOUT_ANIMATIONS_PROXY` reverts it and cannot be combined with shared element transitions). SDK 56 stays on 4.3.1 / worklets 0.8.3. |
| **Gesture Handler** | 3.3.0 | Current line. Hook API, New Architecture only, Reanimated on by default. SDK 58 pins ~3.3.0. Compose with Reanimated. |
| Layout animations | via Reanimated | `FadeIn`, `FadeOut`, `Layout`. On 4.7 they run on the new engine unless the legacy proxy flag is set. |

### Lists

| Pick | Notes |
|------|-------|
| **LegendList** | Primary; virtualized, New Architecture native |
| **FlashList 2.3.3** | Alternative. New Architecture only. No stable v4. v1 is old-architecture only. |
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
| Prebuilt `expo-modules-core` | SDK 58 ships prebuilt Android `.so` files. Opt out with `android.buildExpoModulesCoreFromSource`. |
| R8 | SDK 58 release builds enable minify (`android.enableMinifyInReleaseBuilds=true`). Can break reflection-based libraries. |
| Fingerprint | SDK 58 default preset is `balanced`. Version bumps and `node_modules` churn no longer force a new native fingerprint. |

### Error Monitoring

| Pick | Notes |
|------|-------|
| **Sentry** | Crash reporting, performance, session replay |
| **Expo Observe** (optional) | First-party JS errors, native crashes, and startup/navigation performance. `AppMetrics` is deprecated in favor of Observe. Does not replace Sentry. |

### Testing

| Layer | Pick | Notes |
|-------|------|-------|
| Unit / component | **Jest + React Native Testing Library 14.1.0** | Jest 30.5.2 is the latest Jest. SDK 58 `jest-expo` 58.0.11 accepts Jest 29 or 30. SDK 56 `jest-expo` 56.0.5 and `@react-native/jest-preset` 0.87 are still Jest 29; do not mix Jest 30 with those presets. Await `render`, `renderHook`, `fireEvent`, and `act`. Peer `test-renderer`, matched to the React 19 minor (19.3 → 1.3). 14.1.0 deprecates bubbling of direct `fireEvent` calls. Node environment. |
| E2E | **Maestro** CLI 2.11.0 | YAML-based, zero native deps, fast CI setup. Android 17 (API 37). Selectors reject `start` / `end`. `setDarkMode` and `setAirplaneMode` accept only `enabled` or `disabled`. iPhone simulators only. |
| E2E (gray-box) | **Detox** 20.51.4 | Deep native synchronisation only. Official React Native range ends at 0.84. Newer React Native is unverified, not a confirmed failure. |

### Linting and Formatting

| Pick | Notes |
|------|-------|
| **Biome** | Primary formatter + linter (replaces Prettier, covers most ESLint rules) |
| **ESLint + `expo lint`** | ESLint 10.12.0 is current and flat-config-only. v9 reached EOL on 2026-08-06. Expo SDK 56 `eslint-config-expo@56.0.4` must stay on ESLint 9 (`eslint-plugin-react` 7.37.x crashes on ESLint 10). Do not upgrade an SDK 56 app to ESLint 10 until Expo confirms support. |
| **TypeScript strict** | Non-negotiable. `"strict": true` in tsconfig |

### Monorepo (when needed)

| Pick | Notes |
|------|-------|
| **pnpm workspaces + Turborepo** | Standard. Isolated installs are supported since SDK 54. `node-linker=hoisted` is the fallback when a native library breaks. Monorepo autolinking resolution is on by default from SDK 55. |
| NX | Alternative for teams familiar with it |
| Yarn workspaces | Acceptable; avoid Berry (PnP incompatible with Metro) |

### Native Modules

| Pick | Notes |
|------|-------|
| **Expo Modules API 1.0** | First choice for new native modules. `definition()` DSL. Swift/Kotlin. Stays the default and can coexist with 2.0. |
| **Expo Modules 2.0** | Beta on SDK 58 (RN 0.88). `@ExpoModule` / `@JS` annotations. Not the default. |
| **Nitro Modules** | High-performance C++ shared logic; use when JSI performance is the bottleneck |
| `ArrayBuffer` | Prefer `ArrayBuffer` in TurboModules on the SDK 58 pin. `NativeArrayBuffer` is deprecated. |
| Old Architecture NativeModules | Blocked by time-bomb guard. Frozen since RN 0.82. Interop removal flags stay opt-in and default off. |

## Frozen / Deprecated — Time-Bomb Guard

Any code relying on the items below must be flagged by `/rn-implement`. Do not introduce new usage; do not upgrade to it.

| Item | Status | Frozen/EOL | Reason |
|------|--------|------------|--------|
| Legacy Architecture (Bridge) | REMOVED | Frozen Jun 2025, removed RN 0.82 | New Architecture is the only runtime. |
| `react-test-renderer` | DEPRECATED | SDK 55 | Replaced by React Native Testing Library. `jest-expo@56.0.5` still depends on it; the preset drops it in `jest-expo@58.0.6`. |
| Old Architecture `NativeModules` API | FROZEN | RN 0.82 | 0.82 removed the legacy runtime opt-out, not the interop layer. On 0.88, `RCT_REMOVE_LEGACY_MODULE_INTEROP` and `RCT_REMOVE_LEGACY_COMPONENT_INTEROP` are opt-in and default off. RN 0.87 removed `useTurboModules` (TurboModules are always on). Use Expo Modules API or Nitro. |
| Gesture Handler 2.x | FROZEN | After RN 0.87 | 2.33.0 is the last 2.x release and the RN 0.87 ceiling. SDK 58 uses 3.x. SDK 56 still pins ~2.31.1. |
| AsyncStorage (new usage) | SUNSET | — | Superseded by MMKV; retain only for migration paths |
| MobX (new usage) | AVOID | — | Community preference shifted to Zustand/Jotai/TanStack Query |
| Redux (new projects) | AVOID | — | Acceptable in existing Redux codebases; do not start new projects with it |
| Yarn Berry PnP | INCOMPATIBLE | — | Metro cannot resolve PnP symlinks |
| ESLint v8 | EOL | Oct 2024 | Current line is ESLint 10 (flat config only). Expo SDK 56 stays on ESLint 9. |
| Detox as primary E2E (new projects) | RECONSIDER | — | Maestro preferred for new projects unless deep native sync is required. 20.51.4 documents React Native through 0.84. |
| Expo Go (production debugging) | LIMITED | SDK 55 | New Architecture apps must use development builds. Store Expo Go does not include SDK 58 yet, and Expo Go requires a login. |

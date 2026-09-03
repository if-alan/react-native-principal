# Testing and Quality

Testing strategy and quality tooling for React Native / Expo projects as of 2026.

## Testing Pyramid

```
          E2E (Maestro)            ~10% — critical user journeys
        Integration (RNTL)         ~20% — screen and component behaviour
      Unit (Jest)                   ~70% — business logic, hooks, utilities
```

The ratios are guidelines, not targets. A well-structured project with 30 Jest tests and 2 Maestro flows is healthier than one with 300 snapshot tests and no E2E coverage.

## Layer 1 — Unit Tests (Jest 30 + React Native Testing Library)

### What to unit-test

- Business logic functions in `lib/utils/`
- Custom hooks (use `renderHook` from RNTL)
- Zustand store slices (test state transitions)
- Zod schemas and validation logic
- Data-mapping functions in `lib/api/`

### What not to unit-test

- Implementation details (internal state, private methods)
- Snapshot tests for styling — they break on every style change and add no safety
- Third-party libraries (TanStack Query, Zustand) — they have their own tests

### Configuration

```ts
// jest.config.ts (Jest 30 native TypeScript config)
import type { Config } from 'jest';

const config: Config = {
  preset: 'jest-expo',
  transformIgnorePatterns: [
    'node_modules/(?!((jest-)?react-native|@react-native(-community)?)|expo(nent)?|@expo(nent)?/.*|@expo-google-fonts/.*|react-navigation|@react-navigation/.*|@unimodules/.*|unimodules|sentry-expo|native-base|react-native-svg)',
  ],
  setupFilesAfterFramework: ['@testing-library/react-native/extend-expect'],
  coverageThreshold: {
    global: { branches: 70, functions: 70, lines: 70 },
  },
};

export default config;
```

### Writing tests

```ts
// Test behaviour, not implementation
// ✅ — tests what the user sees
test('displays error message when sign in fails', async () => {
  server.use(http.post('/auth/sign-in', () => HttpResponse.error()));
  const { getByRole, getByText } = render(<SignInScreen />);

  fireEvent.changeText(getByRole('textbox', { name: /email/i }), 'test@example.com');
  fireEvent.press(getByRole('button', { name: /sign in/i }));

  await waitFor(() => {
    expect(getByText(/failed to sign in/i)).toBeTruthy();
  });
});

// ❌ — tests implementation details
test('calls setIsLoading(true) on submit', () => { ... });
```

### Mocking MSW for network requests

```ts
// Use MSW v2 for request interception in tests
import { http, HttpResponse } from 'msw';
import { setupServer } from 'msw/node';

const server = setupServer(
  http.get('/orders/:id', ({ params }) => {
    return HttpResponse.json({ id: params.id, status: 'pending' });
  })
);

beforeAll(() => server.listen({ onUnhandledRequest: 'error' }));
afterEach(() => server.resetHandlers());
afterAll(() => server.close());
```

### Mocking MMKV

```ts
// __mocks__/react-native-mmkv.ts
export const MMKV = jest.fn().mockImplementation(() => ({
  set: jest.fn(),
  getString: jest.fn(),
  getNumber: jest.fn(),
  getBoolean: jest.fn(),
  delete: jest.fn(),
  getAllKeys: jest.fn(() => []),
}));
```

## Layer 2 — Integration Tests (React Native Testing Library)

Component and screen-level tests that render a component tree and test user interactions.

```ts
// Prefer queries in this order (most accessible to least)
getByRole         // best — matches by ARIA role
getByLabelText    // inputs with labels
getByPlaceholderText
getByText         // visible text
getByTestId       // last resort; use testID only when no semantic query works
```

- Wrap the component in all providers it needs (QueryClientProvider, navigation mock, Zustand store).
- Use `user-event` for realistic events over `fireEvent` where available.

## Layer 3 — E2E Tests (Maestro)

### What to cover

- Sign in / sign out flow
- The primary happy path of the app's core value proposition
- Critical error states (offline, expired session, payment failure)

### Flow anatomy

```yaml
# .maestro/flows/sign-in.yaml
appId: com.example.app
---
- launchApp
- assertVisible: "Sign In"
- tapOn:
    id: "email-input"
- inputText: "test@example.com"
- tapOn:
    id: "password-input"
- inputText: "password123"
- tapOn:
    text: "Sign In"
- assertVisible: "Home"
```

### testID conventions

```tsx
// Add testID to all interactive elements in screens
<TextInput testID="email-input" ... />
<Pressable testID="sign-in-button" ... />
```

- Use `kebab-case` for testIDs.
- testIDs for static structural elements are not needed; use them for interactive targets.
- Detox uses the same `testID` convention — compatible if you later add Detox.

### When to use Detox instead of Maestro

Use Detox when you need:
- Deep synchronisation with the JS thread (e.g. testing animation completion)
- Timing assertions on native animations
- Complex multi-app workflows or native share sheets

Detox is slower to set up and slower to run. Run it nightly or on a release branch, not on every PR.

## Quality Tooling

### Biome

```json
// biome.json
{
  "$schema": "https://biomejs.dev/schemas/1.9/schema.json",
  "organizeImports": { "enabled": true },
  "linter": {
    "enabled": true,
    "rules": {
      "recommended": true,
      "correctness": { "noUnusedVariables": "error" },
      "suspicious": { "noExplicitAny": "warn" }
    }
  },
  "formatter": { "indentStyle": "space", "indentWidth": 2 }
}
```

### ESLint (Expo)

Keep alongside Biome for Expo/RN-specific rules:

```bash
npx expo lint
```

Do not add Prettier when Biome is present — Biome handles formatting exclusively.

### TypeScript

```json
// tsconfig.json (minimum — follow expo base and extend)
{
  "extends": "expo/tsconfig.base",
  "compilerOptions": {
    "strict": true,
    "noUncheckedIndexedAccess": true,
    "exactOptionalPropertyTypes": true
  }
}
```

### CI checklist

```yaml
# Every PR
- biome check --diagnostic-level=error
- expo lint
- tsc --noEmit
- jest --coverage --ci

# Every PR (after EAS build)
- maestro test .maestro/flows/ --env APP_ID=$APP_ID

# Nightly / pre-release (optional, requires emulator)
- detox test --configuration release
```

### Git hooks (Lefthook)

```yaml
# lefthook.yml
pre-commit:
  commands:
    biome:
      run: npx biome check --staged --diagnostic-level=error
    tsc:
      run: npx tsc --noEmit
commit-msg:
  commands:
    conventional:
      run: npx commitlint --edit {1}
```

# Blooma (prenatalPregnancy)

Blooma is a UIKit prenatal wellness app with gestational-week–aware routines, progress tracking, insights, and Firebase-backed sync.

## Project structure

```
prenatalPregnancy/
├── Application/          # AppDelegate, SceneDelegate, MainTabBarController
├── Features/             # UIViewControllers, cells, feature UI (Views)
├── Domain/
│   ├── Models/           # Codable/value types (no UIKit, no Firestore)
│   ├── Interfaces/       # Service & data-source protocols
│   └── ViewModels/       # Auth, Profile, Insights, Home (Phase 2)
├── Data/
│   ├── Controllers/      # DataController coordinator
│   ├── Services/         # I/O and orchestration
│   │   ├── Firestore/
│   │   ├── Progress/
│   │   ├── Routine/
│   │   └── Debug/        # DebugSeedService (#if DEBUG)
│   ├── Engines/          # Stateless routine filter/scoring/generation
│   └── ViewModels/       # RoutineViewModel (Phase 1)
├── Core/
│   ├── DesignSystem/
│   ├── Extensions/
│   └── Helpers/          # ValueHelpers (static parsing, Array safe subscript)
└── Assets.xcassets/
```

## MVVM boundaries

| Layer | Responsibility | May import |
|-------|----------------|------------|
| **Model** | Data shapes (`UserProfile`, `RoutineItem`, …) | Foundation only |
| **View** | UIKit screens; holds `DataController` reference | UIKit |
| **ViewModel** | State, transforms, orchestrates services | Foundation, Domain protocols; `ProfileViewModel` may import UIKit for `UIImage` only |
| **Service** | Firestore, UserDefaults, HealthKit I/O | Firebase, Foundation |
| **Controller** | `DataController`: owns services/ViewModels, `userProfile`, `currentUserId`, posts `progressDidChangeNotification` | All wired types |

Views never call Firestore directly. Services never post to `NotificationCenter` (only `DataController.notifyProgressChanged()`).

## Data flow (typical)

1. `SceneDelegate` creates `DataController(userProfile:)`.
2. `MainTabBarController` injects `dataController` into feature VCs.
3. VC calls `dataController.getRoutineItems(...)` (unchanged public API).
4. `DataController` forwards to `RoutineViewModel` → `RoutineEngine` + cache/snapshot services.
5. Progress saves flow: `RoutineViewModel` / VC → `ProgressStoreService` → `ProgressFirestoreService`.
6. Views observe `DataController.progressDidChangeNotification`.

## Firestore schema (unchanged)

- `users/{userId}` — `userDetails`, optional `schedule`, `schemaVersion`
- `users/{userId}/progress_weeks/W{week}` — nested `days.{dayKey}.records.{key}`
- `users/{userId}/routine_days/{dayKey}` — daily routine snapshot

## Onboarding (local dev)

1. Open `Blooma.xcodeproj`, select the **Blooma** scheme.
2. Add `GoogleService-Info.plist` for Firebase/Auth (not committed).
3. Build & run on simulator or device (`⌘R`).
4. Guest flow works without sign-in; username/Google auth require Firestore rules and plist.

## Migration status

**Phase 1 & 2 complete.** `DataController` (~576 lines) is a coordinator with one-line forwarding stubs. Remaining multi-line logic: legacy activity schedule (`updateSessionProgress` / Firestore schedule blob) and `loadProfileFromFirestore` completion wiring.

See [prenatalPregnancy/Data/Controllers/TRACKER.md](prenatalPregnancy/Data/Controllers/TRACKER.md) for the full checklist.

## Architecture doc

See [prenatalPregnancy/ARCHITECTURE.md](prenatalPregnancy/ARCHITECTURE.md) for layer rules from the original folder layout.

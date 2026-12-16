# Contributing to Momeet Frontend

**[한국어 버전](CONTRIBUTING.ko.md)**

Thank you for your interest in contributing to Momeet Frontend. This document describes the contribution process and guidelines.

## Table of Contents

- [Before You Start](#before-you-start)
- [Development Environment](#development-environment)
- [Coding Standards](#coding-standards)
- [Commit Guidelines](#commit-guidelines)
- [Pull Request Process](#pull-request-process)
- [Review Process](#review-process)

---

## Before You Start

### Check Existing Issues

Before starting work, check if there's already an issue or PR for your intended change:

1. Search [existing issues](https://github.com/onprem-hipster-timer/frontend/issues)
2. Search [existing pull requests](https://github.com/onprem-hipster-timer/frontend/pulls)

If none exists, create an issue first to discuss the change.

### Issue First Policy

**All non-trivial changes require an issue first.**

- Bug fixes: Create a bug report issue
- New features: Create a feature request issue
- Documentation: Small fixes can go directly to PR

This ensures your work aligns with project direction and prevents duplicate effort.

---

## Development Environment

### Prerequisites

- [FVM](https://fvm.app/documentation/getting-started/installation) (Flutter Version Management)
- Git
- Android Studio or VS Code
- Android SDK (for Android builds)
- Xcode (macOS only, for iOS builds)

### Setup

```bash
# Fork and clone
git clone https://github.com/YOUR_USERNAME/frontend.git
cd frontend

# Install Flutter SDK via FVM
fvm install stable
fvm use stable

# Install dependencies
fvm flutter pub get

# Run code generation
fvm dart run build_runner build --delete-conflicting-outputs

# Install Git Hooks (Lefthook)
dart pub global activate lefthook_dart
lefthook install
```

### Running the App

```bash
# Check environment
fvm flutter doctor -v

# Run on connected device or emulator
fvm flutter run
```

### Running Tests

**All code changes must pass tests.**

```bash
# Run all tests
fvm flutter test

# Run specific test file
fvm flutter test test/widget_test.dart

# Run with coverage
fvm flutter test --coverage
```

#### Layout audit

Every widget test is audited after it finishes: overlapping text, RenderFlex overflow, clipped or off-screen text and ellipsized text are reported, never failed. When something is found, the console prints one line per test and the full table goes to `build/layout_audit/<name>.md` and to `<name>.html`, which you open in a browser. On GitHub Actions the same findings appear as annotations on the source line and in the job summary.

```bash
# See what the audit found for one screen
fvm flutter test test/features/mypage -r expanded

# Fail on warnings (overlap, overflow, clipped, off-screen)
fvm flutter test --dart-define=LAYOUT_AUDIT_STRICT=true

# Turn the audit off
LAYOUT_AUDIT=off fvm flutter test

# Library tests
cd packages/layout_audit && fvm flutter test
```

High-risk widgets also have `*_layout_test.dart` files that render them across 16 viewports × text scales × long texts with `pumpAndAuditLayout`. See `packages/layout_audit/README.md` for the finding kinds, how to ignore an intentional overlay, and the known limits.

### Git Hooks (Lefthook)

This project uses [Lefthook](https://github.com/evilmartians/lefthook) to manage Git Hooks. Quality checks run automatically on commit and push.

| Hook | Command | Description |
|------|---------|-------------|
| `pre-commit` | `dart format` | Format staged files and auto-fix |
| `pre-commit` | `dart analyze` | Static analysis (includes architecture lints) |
| `pre-push` | `flutter test` | Full test suite |

> If FVM is installed, commands run via `fvm` automatically. Otherwise, system Flutter/Dart is used.

**Installation:**

```bash
dart pub global activate lefthook_dart
lefthook install
```

**Bypass temporarily** (emergency commits only):

```bash
git commit --no-verify -m "hotfix: ..."
```

> Only use `--no-verify` in emergencies. CI runs the same checks again.

### Running Architecture Lints

The architecture lints (`packages/momeet_lints`) are an analyzer plugin, so they run inside `dart analyze` and the IDE. `flutter analyze` does not wait for plugin results, so use `dart analyze`.

```bash
fvm dart analyze --fatal-infos

# Tests for the rules themselves
cd packages/momeet_lints && fvm dart test
```

Rules enforced:

| Rule | Description |
|------|-------------|
| `auth_action_no_loading_state` | Disallow `AuthStatus.loading()` in action methods |
| `no_manual_route_path` | Disallow building paths from `AppRoute.xxx.path` strings (use `goNamed`/`pushNamed`) |
| `max_widget_class_lines` | Widget and State classes in `lib/` are at most 200 lines |
| `max_build_lines` | A widget's or State's `build` is at most 80 lines |
| `max_file_lines` | Files in `lib/` are at most 400 lines |
| `no_widget_helper_methods` | Use widget classes instead of methods, getters, or top-level functions that return a Widget (`build`, `@override`, abstract declarations, local functions, and builder callbacks are exempt) |
| `shared_ui_import_boundary` | `lib/shared/ui/` does not import `features/`, Riverpod, or go_router |
| `no_raw_flutter_overlays` | Outside `lib/shared/ui/`, do not call Flutter's `show…` functions or methods (sheets, dialogs, snack bars, date and time pickers) directly. Use a `showApp…` function, and add one to `lib/shared/ui/` if none exists |
| `one_public_widget_per_file` | A file in `lib/` declares at most one public widget class |
| `duplicate_widget_tree` | When the same widget tree shape (30+ nodes) appears twice in one file, extract one widget class |
| `no_hardcoded_colors` | No Material named colors (`Colors.blue`, …) outside `lib/shared/ui/theme/` (transparent, white, black, and grey are allowed) |
| `unused_consumer_ref` | A `ConsumerWidget` or `ConsumerState` that never uses `ref` should be a `StatelessWidget` or `State` |
| `prefer_media_query_aspect` | Use aspect accessors such as `MediaQuery.sizeOf(context)` instead of `MediaQuery.of(context).size` |
| `prefer_when_or_null` | A `when` whose `loading` and `error` only return `null` should be `whenOrNull(data: …)` |
| `require_widgetbook_use_case` | Public widgets in `lib/shared/ui/`, `lib/shared/widgets/`, and `lib/features/<feature>/presentation/widgets/` have a Widgetbook use case (see Widget Catalog below) |
| `require_widgetbook_view` | Consumer widgets in the same folders have a `<Widget>View` in the neighbouring file `<widget file name>_view.dart` (see Widget Catalog below) |

> To allow a single line, use `// ignore: momeet_lints/<rule>`. Restart the IDE's analysis server after changing the plugin code.

### Widget Catalog (Widgetbook)

`widgetbook/` is a catalog for viewing app widgets across the app themes, screen sizes, text scales and locales. Pushing to main deploys it to https://onprem-hipster-timer.github.io/frontend/widgetbook/ via `.github/workflows/widgetbook.yml`. The same workflow deploys the `site/` Storybook to https://onprem-hipster-timer.github.io/frontend/storybook/ and a front page linking both catalogs (`.github/pages/index.html`) to https://onprem-hipster-timer.github.io/frontend/.

```bash
# The catalog imports app code, so run the app's code generation first
fvm dart run build_runner build --delete-conflicting-outputs

cd widgetbook
fvm flutter pub get
fvm dart run build_runner build   # lib/main.directories.g.dart
fvm flutter run -d chrome
```

Every public, non-abstract widget under `lib/shared/ui/`, `lib/shared/widgets/`, or `lib/features/<feature>/presentation/widgets/` (including subfolders) must have a use case, except InheritedWidgets and Consumer widgets (checked by `require_widgetbook_use_case`). The use case goes in `widgetbook/lib/<shared or feature>/<same file name>.dart`, with subfolders flattened.

A widget that reads providers (a Consumer widget) is split in two. The widget with the original name only reads providers and owns side effects such as requests and notices; the rendering lives in `<Widget>View` in the neighbouring file `<widget file name>_view.dart`, which takes only values and callbacks. `<Widget>View` does not import provider files or use `ref`, and the use case is written for `<Widget>View`. A `<Widget>View` that renders its own loading and error states takes an `AsyncValue`. State used only on screen, such as text fields and checkboxes, belongs to `<Widget>View`; state that comes from requests, such as submitting, belongs to the original widget. If a type `<Widget>View` needs is declared in a provider file, move it to `domain/` and re-export it from the provider file. `require_widgetbook_view` checks that `<Widget>View` exists. Do not split a widget whose rendering is only an assembly of widgets that already have use cases; put `// ignore: momeet_lints/require_widgetbook_view` on the line right above its class declaration instead.

The catalog is also where planning and design look at screen elements and judge them. Show each widget the way a user meets it in the app.

Adding a use case:

1. In `widgetbook/lib/<shared or feature>/<widget file name>.dart`, add a top-level function annotated with `@widgetbook.UseCase(name: …, type: <Widget>, path: '[모임]/추천 시간')`. The `[…]` in `path` is the catalog category and the rest is a folder. `name` is what the element is called in the app's on-screen Korean wording; write knob `label`s the same way. A widget with a single use case is listed in the menu as `name (ClassName)`.
2. Keep one use case per widget and take the states needed to judge it (empty, long text, error, disabled, narrow width, …) from `context.knobs`. Match the width and background the widget has in the app, and for widgets that change when tapped, hold the state in the use case so they react. The catalog is a public site, so example names and text must not be real people, and dates and times are fixed values.
3. Run `fvm dart run build_runner build` in `widgetbook/` again. Generated files are not committed.

The catalog provides app images, the timezone database and navigation (`widgetbook/lib/main.dart`). A tap that goes to an app screen shows a placeholder page naming that screen, and a sheet or dialog that closes itself is drawn again. Sheets, dialogs and pickers the app opens with `showApp…` open inside the preview in the selected theme and read the use case's `SampleProviderScope` values. If a use case needs its own router, use `PreviewRouter` (`widgetbook/lib/preview_router.dart`). Do not use `MaterialApp.router`; it rewrites the catalog site's URL.

There is no catalog-wide `ProviderScope`. For a widget whose children read providers, wrap the use case in `SampleProviderScope(overrides: […])` (`widgetbook/lib/sample_provider_scope.dart`) and override every provider that tree reads with a fixed value. Reading a provider that is not overridden throws.

```bash
# Renders every use case on a 360x800 screen in light and dark mode and fails on any exception (overflow included)
cd widgetbook && fvm flutter test
```

When you change dependencies in the root `pubspec.yaml`, also run `fvm flutter pub get` in `widgetbook/` and commit `widgetbook/pubspec.lock`. CI installs it with `--enforce-lockfile`.

---

## Coding Standards

### Dart Style

This project follows the [Effective Dart](https://dart.dev/effective-dart) guidelines with the following specifics:

- Line length: 80 characters maximum (Dart default)
- Use type annotations for public APIs
- Use `///` doc comments for all public classes, methods, and properties
- Follow `analysis_options.yaml` linter rules

### Code Examples

```dart
// Good
/// Fetches the list of schedules within the given date range.
Future<List<ScheduleRead>> fetchSchedules({
  required DateTime startDate,
  required DateTime endDate,
}) async {
  // ...
}

// Bad
Future<List<ScheduleRead>> fetchSchedules(DateTime s, DateTime e) async {
  // ...
}
```

### Architecture Principles

1. **Feature-first**: Each feature is an independent module under `lib/features/`
2. **Riverpod for state**: Use `@riverpod` annotation for all providers
3. **Freezed for models**: Immutable data classes with `@freezed`
4. **FVM always**: All Flutter/Dart commands must use `fvm` prefix

### File Naming

| Type             | Pattern | Example |
|------------------|---------|---------|
| Page             | `lib/features/{feature}/presentation/pages/{name}_page.dart` | `calendar_page.dart` |
| Widget           | `lib/features/{feature}/presentation/widgets/{name}.dart` | `schedule_card.dart` |
| Provider         | `lib/features/{feature}/presentation/providers/{name}_provider.dart` | `calendar_providers.dart` |
| Model(REST)      | `lib/shared/api/rest/models/{name}.dart` | `schedule_read.dart` |
| API Client(REST) | `lib/shared/api/rest/{feature}/{feature}_client.dart` | `schedules_client.dart` |

### Generated Files

- **Never manually edit** `*.freezed.dart` or `*.g.dart` files
- These are regenerated by `build_runner`
- Add them to `.gitignore` if they are not already tracked

---

## Commit Guidelines

### Commit Message Format

Follow the conventional commit format:

```
<type>(<scope>): <subject>

<body>

<footer>
```

### Types

| Type | Description |
|------|-------------|
| `feat` | New feature |
| `fix` | Bug fix |
| `docs` | Documentation only |
| `style` | Code style (formatting, no logic change) |
| `refactor` | Code change that neither fixes a bug nor adds a feature |
| `test` | Adding or updating tests |
| `chore` | Build process, dependencies, etc. |

### Examples

```
feat(calendar): add drag-and-drop schedule rescheduling

Implement drag-and-drop on calendar week view to allow
users to move schedules between time slots.

- Add DraggableEvent widget
- Add DroppableTimeSlot widget
- Update schedule_mutations provider

Closes #42
```

```
fix(todo): prevent circular reference in tree structure

The previous implementation allowed A→B→A parent cycles.
Now validates ancestor chain before setting parent.

Fixes #87
```

### Commit Principles

1. **Atomic commits**: Each commit should be a single logical change
2. **Buildable**: Each commit should pass all tests
3. **Descriptive**: Subject line describes what, body explains why
4. **Reference issues**: Use `Closes #N` or `Fixes #N` in footer

---

## Pull Request Process

### Before Submitting

- [ ] All tests pass (`fvm flutter test`)
- [ ] Analysis and architecture lints pass (`fvm dart analyze --fatal-infos`)
- [ ] New code has appropriate tests
- [ ] Code generation runs cleanly (`fvm dart run build_runner build --delete-conflicting-outputs`)
- [ ] Documentation updated if needed
- [ ] Commit messages follow guidelines
- [ ] Rebased on latest `dev`

### PR Title Format

Same as commit message subject:

```
feat(timer): add pause/resume functionality
fix(auth): handle Supabase token refresh failure
docs: update setup guide for macOS
```

### PR Description

Use the PR template. Include:

1. **Summary**: What this PR does
2. **Related Issue**: Link to issue (`Closes #N`)
3. **Changes**: List of changes made
4. **Test Plan**: How to verify the changes
5. **Screenshots**: If UI changes are involved

### Size Matters

- Keep PRs focused and reasonably sized
- Large changes should be split into logical, reviewable chunks
- If a PR grows too large, discuss splitting it

---

## Review Process

### What Reviewers Look For

1. **Correctness**: Does the code do what it claims?
2. **Tests**: Are edge cases covered?
3. **Architecture**: Does it follow project patterns (Riverpod, Freezed, feature-first)?
4. **Performance**: Any unnecessary rebuilds or expensive operations?
5. **UI/UX**: Does it follow Material Design guidelines?

### Responding to Reviews

- Address all comments before requesting re-review
- Explain your reasoning if you disagree
- Mark conversations as resolved after addressing

### Review Timeline

- Maintainers aim to provide initial review within 3-5 business days
- Complex PRs may take longer
- Ping in the PR if no response after a week

---

## Getting Help

- **Questions**: Open a [Discussion](https://github.com/onprem-hipster-timer/frontend/discussions)
- **Bugs**: Create an [Issue](https://github.com/onprem-hipster-timer/frontend/issues)
- **Security**: See [SECURITY.md](SECURITY.md)

---

*Good code comes from good reviews. Thank you for contributing.*

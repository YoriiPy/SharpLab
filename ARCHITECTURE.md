# SharpLab local-first architecture

## Decision

SharpLab is local-first. The iPhone app must open, edit, analyse, complete, navigate, document, format and run supported C# without network. The server is an enhancement for full Roslyn diagnostics, full .NET execution and heavier analysis, never a requirement for ordinary work.

No JIT is embedded in the app. A local tutor AI is included for learning: it explains errors and style and does not generate ready-made code.

## Options compared

### Native Swift local engine (current, shipping)

- Compatibility: fully compatible with iOS sandbox and W^X; pure interpretation, no dynamic native code.
- Size: current IPA is about 0.87 MB (6.9.0), still sub-megabyte.
- RAM: editor plus parser/interpreter state; no second runtime.
- Speed: instant startup, local completions immediately, interpreter is slower than native code for heavy loops.
- Coverage: growing C# subset and local project analysis; not full Roslyn semantics and not full .NET BCL.
- Risk: lowest. This is the reliable shipping path today.

### Roslyn inside a .NET iOS app with Mono/CoreCLR interpreter

- Compatibility: Microsoft documents an interpreter for iOS because dynamically generated native code is disallowed; AOT compiles the app, interpreter can execute some managed code at runtime.
- Size: a .NET runtime plus Roslyn and reference assemblies would grow the app from sub-megabyte to tens of megabytes.
- RAM: runtime, Roslyn workspaces and metadata caches are materially heavier than the Swift engine.
- Speed: analysis quality is best; interpreted user code is slower than AOT/server execution, startup is heavier.
- Coverage: potentially near-full C# compilation to IL and execution of supported BCL surface.
- Risk: high for this project today. It means rebuilding the SwiftUI app as .NET iOS/MAUI or embedding a .NET runtime into the Swift app, then proving assembly loading, Console redirection, trimming, AOT generic instantiations and App Store/sideload behaviour on a real iPhone. Promising future branch, not a safe same-day replacement.

### NativeAOT / Mono AOT only

- Compatibility: excellent for code known at build time.
- Size/speed: fast startup and native speed for the app itself.
- Coverage: cannot compile arbitrary new user C# into native code on device; dynamic loading and Reflection.Emit are restricted.
- Verdict: good for the IDE shell, not a user-code compiler.

### WebAssembly / Blazor Roslyn in WKWebView

- Compatibility: WebKit can run WASM; a .NET WASM runtime plus Roslyn is possible in principle.
- Size/RAM: runtime, Roslyn and reference assemblies are heavy for a phone IDE; bridge copies add latency.
- Speed: slower startup and analysis than native Swift for small files; user-code execution still interpreted by the WASM .NET runtime.
- Risk: medium-high, plus WebView lifecycle and memory pressure.
- Verdict: not better than the native local engine for SharpLab now.

### Server Roslyn (enhancement only)

- Compatibility: full Roslyn and full .NET on the server.
- Speed: measured repeat analysis about 3 ms from cache, repeat run about 6 ms from cache; first requests are hundreds of milliseconds plus network.
- Verdict: keep as optional enhancement. Local results render first; server results replace them only when they arrive.

## Roadmap

1. Expand the Swift local engine systematically: collections, control flow, classes, inheritance, exceptions, string/BCL surface, diagnostics and Quick Info.
2. Keep every ordinary IDE function local: projects, session restore, templates, search, formatting, rename, documentation.
3. Prototype .NET iOS interpreter plus Roslyn only as a separate branch with real-device measurements of IPA size, RAM, startup, analysis latency and user-code execution before considering migration.

## Update from 2026-12-21 research

- .NET 11: CoreCLR is the default MAUI runtime on Android/iOS; Mono is not supported for MAUI apps targeting .NET 11+.
- iOS: JIT remains prohibited. CoreCLR uses composite full ReadyToRun plus an interpreter for code that was not precompiled. NativeAOT has no JIT/interpreter and no dynamic loading or Reflection.Emit, so it fits only the app shell, not user-code execution.
- Android: local JIT execution of user IL is technically possible later; iOS user code is interpretation only.
- Local Roslyn analysis is realistic on device because analysis is ordinary managed code; the cost is app size and RAM for Roslyn plus reference assemblies.
- Server remains the place for untrusted code, NuGet, filesystem/network projects and isolation. SharpLab server run is bubblewrap-sandboxed without network.
- Priorities stay: local analysis first, server run as reliable enhancement, Android JIT later, iOS interpreter, trimming/AOT only for the shell.

## Audit fixes applied 2026-12-21

- UI, interpreter and backend audits were applied in slices: keyword word boundaries, typed Length/Count, comparison assignment, Russian keyboard, gutter inset, bracket overtype, wrap selection, stale analysis guard, this.field, field initializers, enum values, comment stripping, target-typed new.
- Backend: fail-closed auth, pairing limits, diagnostic spans, cancellation, one compilation per analyze, bubblewrap sandbox verified for file and network access.
- Remaining structural work: AST-based interpreter, reference semantics for collections, exception propagation through methods, overloads by arity, static storage, proper gutter synchronization, sheet routing.

## Compiler modes, automatic

- Local iOS: C# front-end compiles supported expressions to SharpLab bytecode, executed by a stack VM interpreter. No JIT, no native code generation, no assembly loading.
- Server: full Roslyn compiler plus .NET JIT in bubblewrap sandbox without network.
- Mode choice is automatic and not shown as a switch in the working interface: supported subset runs locally, full or heavy code goes to the server compiler, offline falls back to local.
- This is not a hidden JIT bypass and is not masked from review.

## Update 2026-12-21 evening (6.x-7.x)

- Custom colorful C# keyboard as inputView replaces the system keyboard: symbol strip with swipe-up alternatives, Лат/Код/Рус layer cycle, caps lock, Tab snippet expansion, space-swipe cursor, long-press symbols and delete-word with repeat, size presets Компакт/Обычная/Крупная.
- 19 themes (Rider, VS Code, Visual Studio, Solarized, Monokai, Dracula, Nord, One Dark, GitHub, SharpLab Neon/Ocean/Sunset/Forest/Mono/Dark/Light, Horror Ink) recolor editor tokens, keyboard, panels, status bar and IntelliSense together; live preview in settings.
- Landscape IDE: one-line top bar, methods strip, split code+console, focus mode; portrait IntelliSense popup is about 5 rows of 36pt with context ranking (WriteLine first after Console., exceptions demoted), signature help is a fixed 32pt strip.
- Editor highlight results are cached by text/theme/font/cursor line; cursor moves inside a line do not rerun token regexes.
- Local tutor AI: style score, error history, weakest-area mini-task, quiz with Знал/Не знал stats and weakest-question selection. No ready-made code generation.
- Backend token is stored in iOS Keychain; server endpoints validate file payloads; user code runs in a bwrap sandbox without network, separate dotnet process with RyuJIT flags.
- Local numeric safety: NaN/Infinity formatting like C#, unchecked integer wrap instead of Swift traps, clamped conversions.

## Update 2026-12-21 night (8.x)

- Run is local-first with one Пуск and no mode indicator: local errors block the run, unsupported constructs go to the server when online and fail honestly offline. The button becomes Стоп while running.
- Backend sandbox is fail-closed outside loopback, unshares PID/IPC/UTS, drops capabilities, caps the GC heap at 256 MB, and health reports sandbox availability. Pairing claim/approve are atomic and issued tokens are stored hashed.
- CI iOS depends on backend and runs basic backend smoke on loopback before packaging the IPA.
- NWPathMonitor plus exponential backoff keep local analysis instant when the server is unreachable.
- Keyboard height presets are exact: portrait 196/236/276 pt, landscape 120/150/174 pt.
- Tutor output is sanitized against ready-made solutions and error history covers 7 days. Custom themes export/import as JSON by token role.
- Vec3 is a local learning double (x/y/z, Length, Normalized, Distance, Dot, Cross), explicitly not UnityEngine.

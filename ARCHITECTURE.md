# SharpLab local-first architecture

## Decision

SharpLab is local-first. The iPhone app must open, edit, analyse, complete, navigate, document, format and run supported C# without network. The server is an enhancement for full Roslyn diagnostics, full .NET execution and heavier analysis, never a requirement for ordinary work.

No JIT is embedded in the app. No AI assistant is included.

## Options compared

### Native Swift local engine (current, shipping)

- Compatibility: fully compatible with iOS sandbox and W^X; pure interpretation, no dynamic native code.
- Size: current IPA is about 0.33 MB.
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

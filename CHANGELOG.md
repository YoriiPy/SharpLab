# SharpLab changelog

## 8.32.0
- Язык и Caps в одном месте: Shift+Space меняет язык RU/EN внутри SharpLab без пробела, одиночный Shift включает и выключает Caps, Shift+буква даёт заглавную и Caps не переключает. Работает с физической клавиатурой, кастомной клавиатурой и макетом; поведение отключается в кастомизации.
- Полноценный макет физической клавиатуры: пресеты 60%, 75%, TKL и полная с цифровым блоком, ряды Esc/F1–F12, цифры, QWERTY/ЙЦУКЕН, модификаторы, стрелки и навигация. Каждая клавиша реально печатает или вызывает действие редактора, модификаторы липкие, F1–F12 назначены на действия IDE, Insert переключает замену.
- Переназначение клавиш макета на действия и символы с сохранением профиля.
- Целый раздел «Кастомизация» в приложении: редактор, тема, клавиатура и язык, макет клавиатуры, сброс к комфортному виду. Настройки применяются сразу и сохраняются, сервер и токен при сбросе не трогаются.
- Макет по умолчанию свёрнут и не крадёт место у кода; размер, высота, прозрачность, положение и группы клавиш настраиваются.
- Self-tests: 93.

## 8.31.0
- Кнопка языка EN/RU в редакторе (портрет, ландшафт и при скрытой клавиатуре) и Win+Space / Ctrl+Space переключают раскладку SharpLab, состояние сохраняется; системная раскладка физической клавиатуры меняется клавишей Globe или Ctrl+Space на самой клавиатуре.
- Максимальный комфорт на iPhone: код заметно меньше по умолчанию (12.5, ландшафт не больше 12), одноразовая миграция ужимает старый крупный шрифт и высокую клавиатуру, настройка высоты строки, компактные отступы и gutter, убрана отдельная полоса хлебных крошек в портрете, панели и подсказки компактнее, кастомная клавиатура ниже (портрет около 200, ландшафт около 143 по умолчанию).
- Настройка «Скрыть клавиатуру» сохраняется: экранная клавиатура полностью скрыта, редактор занимает весь экран для физической клавиатуры; вернуть кнопкой с клавиатурой, в меню или Cmd+K.
- Физическая клавиатура: Tab/Shift+Tab, Home/End, PageUp/PageDown, Cmd+стрелки, Option+стрелки по словам, Delete вперёд, Cmd+R/Enter запуск, Cmd+S сохранение, Cmd+F поиск, Cmd+L строка, Cmd+K клавиатура, Cmd+/ комментарий, Cmd+D дубль, Cmd+=/-/0 шрифт, Esc закрывает подсказки.
- Локальный C#: ranges и index from end (a[^1], a[1..4], text[0..5]), диагностика LOCAL014 о несовпадении типа литерала.
- Self-tests: 93.

## 8.30.0
- Локальный C#: struct с копированием по значению при присваивании, передаче в метод и foreach; interface как контракт с диагностикой LOCAL013 о нереализованном методе; операторы is/as/is not и паттерн-переменная `x is Player player`; base.Method(), base.Field и конструктор `: base(...)` с вызовом базового конструктора.
- Честный unsupportedLocalReason: tuple, деконструкция, switch-выражение, delegate и event не запускаются локально с пустым успехом, а объясняются.
- Self-tests: 91.

## 8.29.0
- Локальный C#: числовые литералы 0x/0b/1_000_000/экспонента/суффиксы f d m l u, escape-последовательности строк и char включая \\uXXXX, verbatim-строки @"..." и $@, формат интерполяции {x:F2}/{x:P0}/{x:0.00}, выравнивание {x,5}, экранированные {{ }}.
- Self-tests: 86.

## 8.28.0
- Производительность интерфейса: структура файла, число строк и позиция курсора кэшируются и пересчитываются только при изменении текста/курсора, а не на каждый скролл и перерисовку; хлебные крошки, полоса методов, номера строк и полоса ошибок читают кэш; regex структуры компилируются один раз.

## 8.27.0
- Локальный C#: LINQ-цепочки на вычисленной коллекции — Where/Select/OrderBy/OrderByDescending/Any/All/First/FirstOrDefault/Last/LastOrDefault/Count/Sum/Average/Min/Max/ToList/ToArray/Skip/Take/Distinct/Reverse, сортировка по строковому ключу. Циклы while/for/foreach без фигурных скобок и for(;;) с пустыми частями. Foreach по Dictionary отдаёт пару Key/Value.
- Self-tests: 84.

## 8.26.0
- Локальный C#: catch различает тип исключения — первый подходящий блок по иерархии (DivideByZeroException ловится ArithmeticException и Exception, но не FormatException), несколько catch подряд, фильтр when, throw; сохраняет исходный тип и сообщение, ex.Message отдаёт сообщение без префикса типа. Релиз 8.25.0 не собрался из-за нехватки macOS-раннеров GitHub, его изменения вошли сюда.
- Self-tests: 81.

## 8.25.0
- Подсказки: добавлены ключевые слова const/readonly/ref/out/params/virtual/override/abstract/sealed/do/is/as/nameof/get/set и другие; подписи твоих методов показывают типы и виды параметров и значения по умолчанию; перегрузки больше не схлопываются в одну подсказку.
- Диагностика опечаток LOCAL012: ближайшее имя ищется по расстоянию редактирования (Consol → Console, WriteLin → WriteLine), колонка ошибки настоящая.
- Локальный C#: Array.Sort/Reverse реально меняют массив, Array.IndexOf и Random.Shared.Next работают как обещают подсказки.
- Self-tests: 79.

## 8.24.0
- Локальный C#: префиксные и постфиксные ++/-- в выражениях с правильной семантикой старого/нового значения, побитовые & | ^ ~ и сдвиги << >> с приоритетом C#, null-conditional ?. для свойств и методов, ??= присваивание только при null. Байткод fast-path больше не берёт выражения с этими операторами.
- Self-tests: 78.

## 8.23.0
- Клавиатура: подавление обычного нажатия после long-press/swipe действует до отпускания пальца, а не 1.2 секунды — долгое удержание больше не вставляет лишнюю букву, пробел или символ после альтернативы. В русской раскладке долгое нажатие х даёт ъ, е даёт ё, с учётом Shift/Caps.
- Подсказки: кнопка закрытия dock до следующего изменения текста, счётчик показывает видимые/все, идентификаторы с подчёркиванием завершаются целиком и не ломаются.

## 8.22.0
- Учебный ИИ: словарь сохраняет форму свойства с проверкой, но прячет само выражение проверки; квиз записывает статистику один раз по выбранному ответу; следующая мини-задача выбирается среди невыполненных по слабой области; LOCAL012 назван по-русски в истории. Добавлены знания, вопросы квиза и задачи по params, необязательным и именованным аргументам, ref/out, перегрузкам и ссылочной семантике коллекций. Объяснения ошибок Roslyn CS1501/CS1503/CS7036/CS0165/CS0122 простым русским.

## 8.21.0
- Локальный C#: именованные аргументы методов и конструкторов, включая пропуск необязательных параметров и перестановку порядка. Неизвестное имя аргумента даёт понятную ошибку вместо тихого null. Документация дополнена.
- Self-tests: 75.

## 8.20.0
- Локальный C#: свойства с проверкой работают по-настоящему — custom get/set блоками и через =>, backing field, присваивание снаружи, this., внутри метода, compound += и object initializer идут через setter, чтение идёт через getter. Auto-property initializer Health { get; set; } = 100 сохраняется. Expression-bodied методы и read-only свойства исполняются локально. Рекурсия свойства в само себя останавливается с понятной ошибкой.
- Self-tests: 73.

## 8.19.0
- Локальный C# больше не прячет ошибки: деление целого на ноль, выход за индекс и отсутствующий ключ Dictionary бросают исключения и ловятся try/catch; double-деление даёт Infinity, остаток double считается честно. Stack.Peek смотрит верхний элемент, HashSet не хранит дубли и Add возвращает bool, Dictionary.Add дубликата бросает ArgumentException, Remove возвращает факт удаления, пустые Pop/Dequeue/Peek бросают InvalidOperationException. Console.Clear работает, Math.Round учитывает число цифр, bool.Parse плохого текста бросает FormatException, Guid/Thread/Array/Char не дают ложный LOCAL012.
- Интерфейс: поколения подсказок и диагностики разделены, движение курсора больше не отменяет диагностику и серверный анализ при печати.
- Self-tests: 69.

## 8.18.0
- Локальный C#: params-параметры собирают любое число последних аргументов в массив, включая пустой вызов и передачу готового массива; необязательные параметры получают значение по умолчанию в методах и конструкторах. Выбор перегрузки учитывает params и необязательные параметры, signature help показывает типы, значения по умолчанию и текущий параметр. Self-tests: 63.

## 8.17.0
- Локальный C#: List/Dictionary/массив, переданные параметром метода, ведут себя как ссылки — Add и запись по ключу внутри метода видны вызывающему; переприсваивание параметра вызывающего не трогает. Self-tests на List и Dictionary aliasing.

## 8.16.0
- Локальный C#: ref/out параметры пользовательских методов с записью обратно в переменные вызывающего, включая out var; self-tests на Swap(ref) и Half(out).
- Клавиатура: SharpKeyboardView теперь UIInputView с allowsSelfSizing; режим EN/RU/Код/Ещё сохраняется и восстанавливается после поворота и пересоздания.
- ProjectStore: кэш списка файлов и содержимого с инвалидацией при записи/создании/удалении/переименовании/импорте.
- Поиск по проекту и символы структуры считаются Task.detached, главный поток не блокируется на каждый символ.
- Словарь тьютора показывает сигнатуру и форму без готовых тел методов.

## 8.15.0
- IntelliSense docks under the editor instead of covering code; outline regexes compile once per file; self-tests run off the main thread.

## 8.14.0
- Audit fixes: UILaunchScreen replaces empty UILaunchStoryboardName so iOS gives native landscape geometry (reinstall the app once); keyboard height includes safe area with continuous scale, row weights honor the first key, landscape detection ignores keyboard height, backspace repeat starts after a pause, delete-word skips punctuation; Tab snippet cursors land inside the snippet; bottom bar fits portrait (icon console, no duplicate tutor button), banner wraps 3 lines, breadcrumbs hide when empty and show class, column is 1-based; local C# bool no longer prints 1, Exception Message propagates, TryGetValue/TryParse negation works, compact missing-semicolon and namespace/class() diagnostics catch every occurrence; tutor report computed once, sanitize applied at render.

## 8.13.0
- Local C#: collection aliasing. var b = a for List/Dictionary/array now shares mutations (Add/Remove/Clear/index assignment) through alias groups; rebinding a name unlinks it, matching reference semantics for the common learning cases.

## 8.12.0
- Video fixes: token highlight is applied after font/typing attributes so colors are no longer wiped to monochrome; custom keyboard frame follows the window in landscape; settings sliders stack vertically and the keyboard preview is clipped to its row; breadcrumbs show namespace > class > method without duplicating the file tab; tutor banner wraps to two lines; completion popup is compact (12 rows); ex.Message resolves in catch blocks.

## 8.11.0
- Analysis off the main thread: local completions, signature help and diagnostics run detached with a generation guard, so typing never waits and stale results cannot overwrite fresh ones.
- Keyboard: long-press and swipe alternates no longer double-insert the plain key on touch-up (letters, symbols, mode, backspace, space-pan); snippet keys land the cursor inside the snippet.
- Local C#: method overloads resolved by argument count and type score, constructors included; static fields get real shared storage via Class.Field; unknown names and Console/Math/Convert member typos are LOCAL012 errors that block the run; unknown method calls throw instead of silently returning null; bytecode VM only takes int/double/bool variables.
- Tutor quiz now has four answer choices with immediate right/wrong marking; LOCAL012 explained in plain Russian.
- Streaming output: local runs stream chunks to the console as they print; backend adds POST /api/run/stream (NDJSON stdout/stderr chunks plus a final result) and the app consumes it live.

## 8.10.0
- Completions: ?. opens the member list, unknown owners get an empty list instead of object methods, CamelCase matching (WL finds WriteLine), cap raised to 50.
- Math.Round and Convert.ToInt32 use banker's rounding like C#; int.Parse/double.Parse/Convert from bad text throw FormatException instead of silently returning 0.
- Console sheet uses theme colors and medium/large detents; deleting the current file no longer resurrects it on the next save.

## 8.9.0
- Audit P0 local C#: recursion depth limit 256, exception propagation through methods/loops/finally and uncaught throw exit code, identity equality so player == null works, true short-circuit for &&, ||, ?: and ?? in the interpreter.
- Bytecode fast path no longer handles division/remainder or large values, so 5/2 is integer 2; output capped at 64K, strings at 1M, arrays at 100K, total Sleep budget 2 seconds, local wall-clock deadline 5 seconds.
- Portrait symbol strip is 11 wide keys instead of 21; operators live in Код/Ещё layers. Landscape keeps all 21.
- Dirty indicator on the tab, forced save on file switch/disappear/background even with autosave off, per-file cursor, session saved on scenePhase background, restored cursor applied and scrolled into view.
- Highlight interpolation layer no longer recolors plain blocks, punctuation uses a muted base color, accent key text color is chosen by luminance contrast, line-number gutter is hidden from VoiceOver.

## 8.8.0
- Backend analyze cache is LRU with 200 entries instead of clearing everything.
- Backend warmup also emits the template program and seeds the run DLL cache.

## 8.7.0
- Local references are honestly labelled as text matches until the server confirms semantic references.
- VoiceOver labels for settings, new project, new file and close-console buttons.
- Server run has a 25 second overall deadline covering diagnostics, emit and file writes, linked to client disconnect.
- Removed committed Python bytecode and expanded .gitignore.

## 8.6.0
- Session restore uses saved line and column, not only a raw offset.
- Vec3 learning vector locally: x/y/z, Length, Normalized, Distance, Dot, Cross, completions, documentation and a self-test. It is not UnityEngine.
- Backend complete/definition/references/rename share the analysis semaphore with a 10 second deadline and cancellation; workspaces are disposed.
- Highlighting degrades to a 60K window around the cursor in large files and bracket matching uses UTF-16 offsets so emoji do not shift it.

## 8.5.0
- Tutor output is sanitized so long ready-made code fragments become a guiding question instead of a solution.
- Tutor error history is counted over the last 7 days.
- Custom theme JSON export/import with all token roles; selecting a built-in theme clears the custom theme.

## 8.4.0
- Keyboard height presets are exact: portrait 196/236/276 pt and landscape 120/150/174 pt, with row height derived from the target.

## 8.3.0
- NWPathMonitor gates server analysis and unsupported-code server runs when the network path is unsatisfied, without showing a mode indicator in the editor.
- Failed server analysis backs off exponentially up to 60 seconds; local diagnostics and completions keep working.

## 8.2.0
- Hardware keyboard shortcuts: Cmd+R run/stop, Cmd+S save, Cmd+F find, Cmd+/ comment, Cmd+D duplicate line, Cmd+Shift+K delete line.

## 8.1.0
- Run button becomes a red Stop button while a program runs, in both portrait bottom bar and landscape compact bar; keyboard Run also toggles stop.
- Local VM checks a stop flag in statements and loops; server run is cancelled through the Swift task.

## 8.0.2
- CI iOS job now depends on backend, workflow permissions are split by job, and both jobs have timeouts.
- CI starts the backend on loopback and runs basic smoke tests before building the IPA.

## 8.0.1
- Fixed backend runtimeconfig generation found by server publish; backend 8.0.0 deployed and smoke-tested live with sandbox, network, proc and JIT canary checks.

## 8.0.0
- Backend sandbox is fail-closed outside loopback, health reports sandbox availability, and bwrap now unshares PID/IPC/UTS, drops capabilities and starts a new session.
- Backend run process has a 256 MB GC heap hard limit, TMPDIR inside the run directory and bounded stdout/stderr reader waits.
- Pairing claim and approve are atomic; issued tokens are stored as SHA-256 hashes with 0600 permissions and legacy plaintext tokens migrate on startup.
- Auth comparison is fixed-time, pair approve is no longer exempt from the auth middleware, and loopback URL parsing cannot be bypassed by substring.
- File validation rejects nulls, control characters and duplicate paths case-insensitively, and limits are measured in UTF-8 bytes.
- Analyze cache is checked before taking an analysis slot; references stop at 200 locations across all documents.

## 7.9.0
- Fixed Сейф с кодом template: removed an extra opening brace that made the template invalid C#.
- Typing path: completions stay immediate, while diagnostics, tutor history and autosave are debounced by 350 ms.
- Analyze cache key is SHA-256 of paths, texts and cursor instead of a collision-prone hashValue.
- Parsed user classes are cached for the current source snapshot with a lock for background runs.
- File writes skip unchanged text instead of rewriting and backing up on every save.

## 7.8.0
- Backend caches emitted IL by source hash so a repeated Пуск skips Roslyn emit and goes straight to a fresh sandboxed process.
- Backend run output limit is 64 KB, execution timeout is 15 seconds with a clear stopped message.
- Pairing codes are unique among active pairings; rename rejects invalid identifiers.
- Backend health version synced to 7.8.0; duplicate definition return removed.

## 7.7.0
- Keyboard extra layer on long-press of the layer key: compound operators, directives, escapes and named snippets, with Назад returning to the previous layer.
- Accent semicolon key is now in the bottom row of every layer; swipe-up inserts semicolon plus newline.
- Swipe-up alternatives are labeled on symbol keys; haptics only on semicolon, brackets, Enter and Пуск; Reduce Motion disables key animation.
- Keyboard Run key renamed to Пуск.
- Settings keyboard preview rebuilds live when theme, height, radius, intensity or animations change.

## 7.6.0
- Run is local-first with one Пуск and no execution-mode wording or online indicator in the editor; unsupported local constructs route automatically or fail honestly offline.
- Bytecode VM && and || now short-circuit with jump instructions.
- LOCAL011 marks constructs outside the local subset; tutor explains it without ready code.
- Server diagnostics replace local diagnostics for the same snapshot instead of merging.
- CI cancels superseded builds so the newest IPA publishes first.
- Two new self-tests (51 total).

## 7.5.0
- Numeric trap sweep: all Double->Int conversions clamp (Substring/Pad/Insert/RemoveAt/Random/casts/indexers/array size), negative string index and huge Pad width no longer crash or allocate unbounded.

## 7.4.1
- Fix QuickFix self-test input to a realistic multiline program.

## 7.4.0
- QuickFix no longer appends ; after if/while/for/foreach/switch/catch/else/using lines or comments. New self-test (49 total).

## 7.3.0
- Local rename matches on blanked text: symbol mentions inside strings and comments are no longer renamed. New self-test (48 total).

## 7.2.0
- Tutor: +3 dictionary topics (checked property, indexer, recursion), +6 quiz questions. ARCHITECTURE/COVERAGE updated to 6.x-7.x state.

## 7.1.0
- Local char.IsDigit/IsLetter/IsWhiteSpace/IsUpper/IsLower/ToUpper/ToLower, Convert.ToInt64/ToChar, long.Parse; Convert.ToInt32 clamps instead of trapping. New self-test (47 total).

## 7.0.0
- Formatter brace counting ignores strings, char literals and comments; empty lines stay empty.

## 6.9.0
- Backend: file validation on diagnostics/complete/definition/references/rename endpoints, health version 6.9.0.
- Backend token moved from settings.json to iOS Keychain with automatic migration of the existing token.

## 6.8.0
- New project templates: Монстр добреет (humanity/suspicion scales from the game idea) and Сейф с кодом (1947, 5 attempts, TryParse). DEVICE_CHECK extended to 15 steps.

## 6.7.0
- Local numeric safety: double NaN/Infinity print like C#, huge doubles no longer trap, integer arithmetic wraps unchecked instead of crashing Swift. New self-test (46 total).

## 6.6.0
- Editor highlight cache: cursor moves inside a line no longer rerun all token regexes; theme/font/intensity changes now recolor immediately without editing text.

## 6.5.0
- Tutor quiz self-check: Знал/Не знал buttons, persistent stats, next question picked by weakest area. Backend health version synced to 6.5.0.

## 6.4.0
- Local constants: int/long/double MaxValue/MinValue, double.NaN/Infinity, string.Empty execute locally and appear in IntelliSense. Removed duplicate Environment member table that shadowed the full one. Two new self-tests (45 total).

## 6.3.0
- Keyboard size presets (Компакт/Обычная/Крупная) in settings, slider stays for fine tune.
- Signature help is a fixed 32pt themed strip; IntelliSense rows fixed 36pt, about 5 visible in portrait and 3 in landscape, never covering half the screen.

## 6.2.0
- Live theme preview block in settings colored by current theme roles.

## 6.1.0
- Keyboard: double-tap shift caps lock with indicator, long-press backspace deletes word then repeats.

## 6.0.0
- Outline filter search and jump stack: definition/outline jumps remember origin, menu returns back.

## 5.9.0
- About section with version/build and theme; execution mode wording removed from UI, one Пуск.

## 5.8.0
- Pinch gesture in editor adjusts code font size 10-22pt and saves it.

## 5.7.0
- Live keyboard preview in settings: real SharpKeyboardView, taps insert into preview line, theme and beauty settings apply.

## 5.6.0
- Tutor style metrics: deep nesting and magic numbers in conditions with guiding questions, no ready code.

## 5.5.0
- Backend user process runs with real RyuJIT flags (ReadyToRun off, tiered compilation on, QuickJitForLoops), health version 5.5.0, JIT canary loop test in backend smoke.

## 5.4.0
- Keyboard layer cycle Лат→Код→Рус, swipe-up alternatives on symbol strip (;+newline, =→==, /→//), Tab snippet expansion (cw/if/for/fore/while/prop/cls/void/try), error tick strip on editor right edge.

## 5.3.0
- Grok spec priorities: SharpLab Dark/Light and Horror Ink themes, keyboard heights to landscape ~150pt/portrait ~210pt presets, accent semicolon key, breadcrumbs file>type>method without namespace, 5-row IntelliSense popup, WriteLine ranked first after Console., Run renamed Пуск, DEVICE_CHECK.txt.

## 5.2.0
- Landscape methods strip: horizontal class/method chips, tap jumps to line. Completion popup uses theme panel color.

## 5.1.1
- Fix keyboard height computed before super.init (CI error).

## 5.1.0
- Portrait fixes: compact IntelliSense popup (about 6 visible, max 24 ranked), Console/WriteLine first, exceptions demoted, deduped one-line breadcrumbs, thin dismissible tutor banner, compact toolbar, status bar with always-visible Ln:Col.

## 5.0.1
- Fix current-line highlight theme reference (CI error in 5.0.0).

## 5.0.0
- Landscape IDE: one-line compact top bar, deduped breadcrumbs, thin error chip, focus mode with floating Run/Console, split code+console panel, smaller IntelliSense.
- Custom colorful C# keyboard replacing system keyboard: symbol strip, EN/RU/123, shift, Tab, snippets, space-swipe cursor, long-press symbols and delete-word, arrows, hide, Run, Enter; press animation and haptics.
- 16 themes gallery with preview (Rider, VS Code, VS Light, Solarized, Monokai, Dracula, Nord, One Dark, GitHub, SharpLab Neon/Ocean/Sunset/Forest/Mono) applied to editor tokens, keyboard, panels.
- Beauty settings: keyboard height, key radius, color intensity, animations.

## 4.6.0
- Project templates: EnemyAI (enum + switch brain) and Shop (Dictionary prices + input).

## 4.5.0
- Snippets: while, switch, method, property, List, Dictionary, enum, interface, TryParse input, Main.

## 4.4.0
- Local documentation: Environment, Guid, Math.Clamp, string.Join/Format, enum, interface, properties, ref/out, null operators, ternary.

## 4.3.0
- Tutor: 8 new quiz questions and 4 new tasks (switch, arrays, try/catch, properties).

## 4.2.0
- Local Environment members: MachineName, UserName, OSVersion, ProcessorCount, CurrentDirectory, IntelliSense and self-test.

## 4.1.0
- Diagnostics LOCAL009 semicolon after condition and LOCAL010 division by literal zero (blocks local run), tutor explanations, self-test.

## 4.0.0
- Backend health version synced to 4.0.0; settings show server version and capability count from /health.

## 3.9.0
- Editor commands: move line up/down, indent/outdent line, select line in quick actions menu.

## 3.8.0
- Local Dictionary.TryGetValue with out var, string TrimStart/TrimEnd, Math Log/Exp/Sin/Cos/Tan, List.AddRange; IntelliSense and self-tests updated.

## 3.7.0
- Correct string/comment blanking for analysis: code mentioned in strings or comments no longer creates false diagnostics, interpolated expressions stay visible.
- New local diagnostics LOCAL006 assignment in condition, LOCAL007 unreachable code, LOCAL008 empty catch; tutor explains LOCAL005-LOCAL008 in plain Russian.
- IntelliSense dedupe by display name, unused-variable check by word boundary.

## 3.6.0
- Toggle line comment command, local unused-variable warning LOCAL005.

## 3.5.3
- Duplicate line and delete line editor commands in quick actions menu.

## 3.5.2
- Tutor explains Roslyn CS1002/CS1513/CS0246/CS0103/CS1061/CS0029/CS0117/CS0120/CS0161/CS1525 in plain Russian.

## 3.5.1
- Tutor quiz with reveal-after-thinking answers, System. namespace IntelliSense.

## 3.5.0
- Find next in file with wrap-around selection, chained member IntelliSense after LINQ/string methods, tutor daily plan.

## 3.4.5
- Fix CodeEditor argument order (onQuickInfo before onScroll) from CI annotation.

## 3.4.4
- Split TutorView patterns/dictionary sections to avoid Swift type-check timeouts.

## 3.4.3
- Fix Swift compiler type-check timeout in WorkspaceView body by splitting editor stack, tutor hint and IntelliSense overlay into subviews.

## 3.4.2
- Local run in background task so UI never freezes, console autoscroll, tutor hints adapt to personal error history.

## 3.4.1
- Gutter line numbers follow editor scroll, tutor game patterns, ex.Message self-test, backend health version 3.4.1 deployed and smoke-tested.

## 3.4.0
- Video bug fixes: settings docs on separate screen, opens Program.cs not .csproj, compact IDE bottom bar, namespace/class never get (), breadcrumbs without (), Console. IntelliSense popup immediately, missing semicolon and namespace/class() are local errors, run blocked with explanation, keyboard accessory starts with ; . . ,
- IntelliSense rewrite: member popup with kind icons, signatures, docs, ranking, cursor inside method parentheses, user classes/objects/variables, signature help, Quick Info on long press.
- Local tutor AI: style analysis, error explanations in plain Russian, guiding questions, mini-tasks by weak area, C# dictionary, error history and progress. No cloud, no ready-made code generation.
- Problems/Output segmented bottom panel, tutor hint bar on first error.

## 3.3.0
- VM program counter, jumps, storeVar.

## 3.2.x
- Local analysis immediately, highlight debounce 16ms, cached regexes, VM tests.

## 3.1.x
- Local bytecode compiler and stack VM, automatic compiler modes.

## 3.0.x
- No minimap, 44pt accessory, 350ms semantic debounce, textStorage highlight, Enter expands braces.

## 2.9.0
- Backend health version sync, bool.Parse, coverage checklist, docs topics.

## 2.7.2
- More local string methods: PadLeft, PadRight, Remove, Insert, LastIndexOf.

## 2.7.0
- Target-typed new(), more declaration types.

## 2.6.x
- Field initializers, enum values, comment stripping, WriteLine format args, List methods, keyboard order, backend smoke tests.

## 2.5.x
- Audit P0 fixes: keyword boundaries, Length/Count, comparison assignment, Russian keyboard, gutter, bracket overtype, wrap selection, stale analysis guard, this.field.

## 2.4.x
- Dictionary initializer, IntelliSense badges, problems badge, local docs, analysis cache fix, home status.

## 2.3.x
- TryParse, diagnostic spans with underlines, quick actions menu, backend cancellation.

## 2.2.x
- HashSet, Queue, Stack, StringBuilder, current line and bracket highlighting.

## 2.1.x
- Mobile IDE layout, token highlighting, backend fail-closed auth and pairing limits.

## 2.2.1
- Current line and matching bracket highlighting.

## 2.2.0
- Local HashSet, Queue, Stack, StringBuilder with self-tests.

## 2.1.1
- Backend fail-closed auth, pairing rate limit, network sandbox verified.

## 2.1.0
- Mobile IDE layout: breadcrumbs, outline, minimap, status bar with Ln/Col, errors, online/offline.
- Token-level syntax highlighting: keywords, types, classes, methods, properties, locals, strings, interpolation, numbers, comments, attributes, namespaces, operators, punctuation. Dark and light themes.

## 2.0.2
- Guid.NewGuid local support, .NET 11 architecture notes.

## 2.0.1
- Local await and Task.Delay support.

## 2.0.0
- Sandboxed server run (bubblewrap, no network), expanded local BCL.

## 1.9.0
- Searchable expanded local documentation.

## 1.8.0
- Share and duplicate files, backend capabilities, faster completions.

## 1.7.0
- On-device interpreter self-tests, chained LINQ/string calls.

## 1.6.0
- Local quickfix, project outline, server codefix suggestions.

## 1.5.0
- Local LINQ lambdas, do-while, enum, object initializer, static access, backend limits, one-time pairing.

## 1.4.0
- Roslyn rename online, local rename offline.
- Deeper local diagnostics.
- Backend smoke tests.

## 1.3.0
- Session restore: open tabs, current file, cursor, stdin.
- Project templates: Console, Game/Player, Collections.
- Project-wide search, local Quick Info, snippets, file backups.

## 1.2.0
- Expanded offline C#: arrays, List, Dictionary, foreach, switch, try/catch, constructors, inheritance, string methods, ternary, Random, DateTime.
- Local-first architecture document.

## 1.1.1
- Full offline mode with local analysis, completions, navigation, documentation and local run.
- Seamless online/offline: local results first, server Roslyn enhances.
- Analysis and run caches on phone and server.

## 1.1.0
- Roslyn backend deployed, pairing by code, definition/references.

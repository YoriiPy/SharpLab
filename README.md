# SharpLab

Мобильная C# IDE для iPhone и iPad. AI-помощника в проекте нет по требованию владельца.

## Что уже реализовано

- Проекты, избранное, поиск, импорт файлов.
- Файловое дерево, создание, удаление и переименование файлов.
- Вкладки открытых файлов.
- Редактор с подсветкой C#, номерами строк, автоотступами и закрытием скобок.
- Специальная клавиатурная панель: скобки, операторы, стрелки, Tab, Enter и скрытие клавиатуры.
- Тёмная и светлая темы, размер шрифта, перенос строк.
- Поиск, замена, переход к строке, форматирование отступов.
- Roslyn-подсказки с пониманием классов, методов, свойств и библиотек.
- Roslyn-диагностика ошибок и предупреждений с переходом к строке.
- Запуск консольных C# программ с вводом, stdout, stderr, кодом выхода и временем.
- Локальный fallback редактора, если сервер недоступен.
- Go to definition и Find references через Roslyn.
- Подключение iPhone к серверу по одноразовому коду, без ручного ввода токена.
- Local-first: локальный анализатор, IntelliSense, документация, навигация, rename, quickfix и интерпретатор поддерживаемого C# работают без интернета.
- Серверный Roslyn — усиление онлайн: полный анализ и запуск полного .NET в sandbox без сети.
- Мобильная IDE-компоновка: вкладки, хлебные крошки, outline, мини-карта, статус-бар, панель проблем и консоли, токен-подсветка как в настоящей IDE.
- Режим без JIT и без AI-помощника по требованию владельца.

## Текущее состояние

Версия 3.3.x, 29 локальных self-tests: мобильная IDE-компоновка, токен-подсветка, локальный интерпретатор с self-tests в настройках, backend Roslyn с sandbox и одной компиляцией на analyze. На реальном iPhone владельца приложение ещё не проверено.

## Архитектура

- `UltraCSharpIDE/` — SwiftUI + UIKit iOS-приложение.
- `Backend/` — ASP.NET Core + Roslyn сервер.
- `.github/workflows/build-ipa.yml` — проверка backend и сборка IPA на macOS runner.

Полноценный локальный .NET SDK внутри обычного iOS-приложения недоступен: iOS запрещает произвольные процессы и JIT для обычных приложений. Поэтому редактор и проекты локальные, а Roslyn-анализ и выполнение кода идут на сервере. Приложение честно показывает, когда сервер недоступен.

## Backend

Локально:

```bash
cd Backend
IDE_TOKEN=change-me dotnet run -c Release
```

Docker:

```bash
cd Backend
docker build -t ultra-csharp-backend .
docker run --rm -p 5187:5187 -e IDE_TOKEN=change-me ultra-csharp-backend
```

В приложении указать адрес сервера и тот же токен в настройках.

## IPA

GitHub Actions собирает unsigned IPA artifact. Для установки нужен SideStore, AltStore, LiveContainer или другой способ подписи, который использует владелец.

## Следующие этапы

- NuGet и зависимости проекта.
- Rename через Roslyn.
- Quick Fix и refactoring.
- Удалённый debugger.
- Git.
- Несколько target framework и шаблоны проектов.


## Local-first

SharpLab works without internet: projects, editor, local IntelliSense, diagnostics, navigation, documentation, formatting, rename and local run of supported C# are on-device. The Roslyn server is an enhancement for full .NET analysis and execution when online. See ARCHITECTURE.md for the runtime comparison and roadmap. No JIT and no AI assistant are embedded.

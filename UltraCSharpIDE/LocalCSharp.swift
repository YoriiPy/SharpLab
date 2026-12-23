import Foundation

// Double -> Int without Swift traps on NaN/huge values.
func safeClampedInt(_ number: Double) -> Int {
    if number.isNaN { return 0 }
    if number >= Double(Int.max) { return Int.max }
    if number <= Double(Int.min) { return Int.min }
    return Int(number)
}

enum LocalValue {
    case int(Int)
    case double(Double)
    case bool(Bool)
    case string(String)
    case object(LocalObject)
    case array([LocalValue])
    case dictionary([String: LocalValue])
    case null

    var text: String {
        switch self {
        case .int(let value): return String(value)
        case .double(let value):
            if value.isNaN { return "NaN" }
            if value.isInfinite { return value > 0 ? "Infinity" : "-Infinity" }
            if value.truncatingRemainder(dividingBy: 1) == 0 && abs(value) < 9_007_199_254_740_992 {
                return String(Int(value))
            }
            return String(value)
        case .bool(let value): return value ? "True" : "False"
        case .string(let value): return value
        case .object(let value):
            if let message = value.fields["Message"] { return message.text }
            if value.className == "Vec3" {
                return "Vec3(\(value.fields["x"]?.text ?? "0"), \(value.fields["y"]?.text ?? "0"), \(value.fields["z"]?.text ?? "0"))"
            }
            return value.className
        case .array(let values): return "[" + values.map { $0.text }.joined(separator: ", ") + "]"
        case .dictionary(let values): return "{" + values.keys.sorted().map { "\($0): \(values[$0]?.text ?? "")" }.joined(separator: ", ") + "}"
        case .null: return ""
        }
    }

    var number: Double {
        switch self {
        case .int(let value): return Double(value)
        case .double(let value): return value
        case .bool(let value): return value ? 1 : 0
        case .string(let value): return Double(value) ?? 0
        default: return 0
        }
    }

    var truthy: Bool {
        switch self {
        case .bool(let value): return value
        case .int(let value): return value != 0
        case .double(let value): return value != 0
        case .string(let value): return !value.isEmpty
        case .object, .array, .dictionary: return true
        case .null: return false
        }
    }
}

final class LocalObject {
    let className: String
    var fields: [String: LocalValue] = [:]
    init(className: String) { self.className = className }
    func copied() -> LocalObject {
        let copy = LocalObject(className: className)
        copy.fields = fields
        return copy
    }
}

struct LocalMethod {
    let name: String
    let className: String?
    let parameters: [String]
    var parameterTypes: [String] = []
    var parameterKinds: [String] = []
    var parameterDefaults: [String] = []
    var baseInitializer: String?
    let body: String
}

struct LocalProperty {
    let type: String
    var getter: String?
    var setter: String?
}

struct LocalClass {
    let name: String
    var kind: String = "class"
    var baseName: String?
    var interfaceNames: [String] = []
    var interfaceMethods: [String] = []
    var fields: [String: String] = [:]
    var fieldInitializers: [String: String] = [:]
    var methods: [String: LocalMethod] = [:]
    var overloads: [String: [LocalMethod]] = [:]
    var staticFields: [String: String] = [:]
    var properties: [String: LocalProperty] = [:]
}

enum LocalCSharp {
    static let keywords = ["using", "namespace", "class", "struct", "interface", "enum", "public", "private", "protected", "static", "void", "int", "double", "float", "bool", "string", "char", "var", "if", "else", "while", "for", "foreach", "return", "break", "continue", "new", "true", "false", "null", "this", "base", "switch", "case", "default", "try", "catch", "finally", "throw", "async", "await", "const", "readonly", "ref", "out", "params", "virtual", "override", "abstract", "sealed", "do", "is", "as", "nameof", "get", "set", "record", "delegate", "event", "operator", "checked", "unchecked", "sizeof", "typeof", "long", "decimal", "Task", "List", "Dictionary", "Console", "Math", "Convert", "String", "DateTime", "Random", "Vec3"]
    struct DocumentationItem { let title: String; let signature: String; let text: String }
    static let documentation: [DocumentationItem] = [
        DocumentationItem(title: "Console.WriteLine", signature: "void WriteLine(object value)", text: "Печатает значение и перевод строки. Пример: Console.WriteLine(\"Привет\");"),
        DocumentationItem(title: "Console.Write", signature: "void Write(object value)", text: "Печатает значение без перевода строки. В конце оператора нужна точка с запятой."),
        DocumentationItem(title: "Console.ReadKey", signature: "ConsoleKeyInfo ReadKey()", text: "Ждёт нажатия одной клавиши."),
        DocumentationItem(title: "Console.Clear", signature: "void Clear()", text: "Очищает консоль."),
        DocumentationItem(title: "Console.ReadLine", signature: "string ReadLine()", text: "Читает строку ввода. Для числа: int.Parse(Console.ReadLine()!)."),
        DocumentationItem(title: "Math.Max", signature: "double Max(double a, double b)", text: "Возвращает большее из двух чисел."),
        DocumentationItem(title: "Math.Pow", signature: "double Pow(double x, double y)", text: "Возводит x в степень y."),
        DocumentationItem(title: "Convert.ToInt32", signature: "int ToInt32(object value)", text: "Преобразует значение в целое число int."),
        DocumentationItem(title: "List<T>", signature: "List<T> items = new();", text: "Динамический список. Методы: Add, Remove, Contains, Count."),
        DocumentationItem(title: "HashSet<T>", signature: "HashSet<int> set = new();", text: "Множество уникальных значений. Методы: Add, Remove, Contains, Count."),
        DocumentationItem(title: "Queue<T>", signature: "Queue<int> q = new();", text: "Очередь FIFO: Enqueue добавляет, Dequeue забирает первый, Peek смотрит первый."),
        DocumentationItem(title: "Stack<T>", signature: "Stack<int> s = new();", text: "Стек LIFO: Push кладёт, Pop забирает верхний, Peek смотрит верхний."),
        DocumentationItem(title: "StringBuilder", signature: "StringBuilder sb = new();", text: "Быстрая сборка строк: Append, AppendLine, ToString."),
        DocumentationItem(title: "int.TryParse", signature: "if (int.TryParse(text, out var n))", text: "Безопасный разбор числа: true и значение в n, если получилось; иначе false и 0."),
        DocumentationItem(title: "try/catch", signature: "try { } catch (Exception ex) { }", text: "Обработка исключений. Локально поддерживается частично, полный вариант на сервере."),
        DocumentationItem(title: "async/await", signature: "await Task.Delay(100);", text: "Асинхронность. Локально упрощённая синхронная форма, полный вариант на сервере."),
        DocumentationItem(title: "Vec3", signature: "Vec3 v = new Vec3(1, 2, 3);", text: "Учебный вектор SharpLab: x, y, z, Length, Normalized(), Vec3.Distance(a, b), Dot, Cross. Это не UnityEngine, а локальный двойник для учёбы."),
        DocumentationItem(title: "Файлы и потоки", signature: "File.ReadAllText(path)", text: "Файловый ввод-вывод и потоки выполняются на сервере в sandbox, не локально."),
        DocumentationItem(title: "Dictionary<TKey,TValue>", signature: "Dictionary<string,int> map = new();", text: "Словарь ключ-значение для быстрого поиска по ключу."),
        DocumentationItem(title: "string.Length", signature: "int Length { get; }", text: "Количество символов в строке."),
        DocumentationItem(title: "if / else", signature: "if (condition) { } else { }", text: "Выполняет блок, если условие истинно, иначе else."),
        DocumentationItem(title: "while", signature: "while (condition) { }", text: "Повторяет блок, пока условие истинно."),
        DocumentationItem(title: "for", signature: "for (int i = 0; i < 10; i++) { }", text: "Цикл со счётчиком."),
        DocumentationItem(title: "class", signature: "class Player { public int Health { get; set; } }", text: "Класс описывает объект, его поля, свойства и методы."),
        DocumentationItem(title: "foreach", signature: "foreach (var item in items) { }", text: "Перебирает элементы массива, List, Dictionary и строки."),
        DocumentationItem(title: "switch", signature: "switch (x) { case 1: break; default: break; }", text: "Выбирает ветку по значению."),
        DocumentationItem(title: "List.Where", signature: "items.Where(x => x > 0)", text: "LINQ-фильтр по условию-лямбде."),
        DocumentationItem(title: "List.Select", signature: "items.Select(x => x * 2)", text: "LINQ-преобразование каждого элемента."),
        DocumentationItem(title: "Random.Next", signature: "int Next(int min, int max)", text: "Случайное целое от min до max, не включая max."),
        DocumentationItem(title: "DateTime.Now", signature: "DateTime Now { get; }", text: "Текущие дата и время."),
        DocumentationItem(title: "string.Contains", signature: "bool Contains(string value)", text: "Проверяет, есть ли подстрока."),
        DocumentationItem(title: "Dictionary", signature: "map[\"key\"] = value;", text: "Доступ к значению по ключу через квадратные скобки."),
        DocumentationItem(title: "Environment", signature: "Environment.MachineName", text: "Информация об устройстве и системе: MachineName, UserName, OSVersion, ProcessorCount, NewLine."),
        DocumentationItem(title: "Guid.NewGuid", signature: "Guid id = Guid.NewGuid();", text: "Уникальный идентификатор. Подходит для id объектов и сохранений."),
        DocumentationItem(title: "Math.Clamp", signature: "Math.Clamp(value, min, max)", text: "Ограничивает значение диапазоном. Классика для здоровья: Clamp(health, 0, maxHealth)."),
        DocumentationItem(title: "string.Join", signature: "string.Join(\", \", items)", text: "Склеивает элементы коллекции разделителем в одну строку."),
        DocumentationItem(title: "string.Format", signature: "string.Format(\"HP: {0}\", health)", text: "Форматирование с плейсхолдерами {0}, {1}. Современная замена — интерполяция $\"HP: {health}\"."),
        DocumentationItem(title: "enum", signature: "enum EnemyState { Patrol, Chase, Search, Attack }", text: "Перечисление допустимых состояний вместо магических чисел 0, 1, 2."),
        DocumentationItem(title: "interface", signature: "interface IInteractable { void Interact(); }", text: "Контракт: класс обещает реализовать методы интерфейса. Одна клавиша E для двери, ключа и шкафа."),
        DocumentationItem(title: "Свойство", signature: "public int Health { get; set; }", text: "Выглядит как поле, но get/set можно дополнить проверками, например Clamp в set."),
        DocumentationItem(title: "ref и out", signature: "bool TryParse(string text, out int result)", text: "out — метод обязан записать результат в переменную. ref — метод меняет существующую переменную."),
        DocumentationItem(title: "params", signature: "int Sum(params int[] values)", text: "params собирает любое число последних аргументов в массив: Sum(1, 2, 3) и Sum() оба допустимы."),
        DocumentationItem(title: "Именованные аргументы", signature: "Greet(level: 5)", text: "Аргумент можно передать по имени параметра и пропустить необязательные перед ним. Порядок именованных аргументов можно менять."),
        DocumentationItem(title: "Необязательные параметры", signature: "void Heal(int amount = 10)", text: "Параметр со значением по умолчанию можно не передавать при вызове. Необязательные параметры ставят после обязательных."),
        DocumentationItem(title: "?? и ?.", signature: "name ?? \"игрок\"", text: "?? подставляет запасное значение, если слева null. ?. безопасно обращается к члену, если объект не null."),
        DocumentationItem(title: "Тернарный оператор", signature: "alive ? \"жив\" : \"мёртв\"", text: "Короткий if/else для выбора одного из двух значений.")
    ]
    struct MemberInfo {
        let name: String
        let kind: String
        let signature: String
        let detail: String
        init(_ name: String, _ kind: String, _ signature: String, _ detail: String) {
            self.name = name; self.kind = kind; self.signature = signature; self.detail = detail
        }
    }

    static let memberInfos: [String: [MemberInfo]] = [
        "Console": [
            MemberInfo("WriteLine", "method", "void WriteLine(object value)", "Печатает значение и перевод строки"),
            MemberInfo("Write", "method", "void Write(object value)", "Печатает без перевода строки"),
            MemberInfo("ReadLine", "method", "string ReadLine()", "Читает строку ввода"),
            MemberInfo("ReadKey", "method", "ConsoleKeyInfo ReadKey()", "Ждёт одну клавишу"),
            MemberInfo("Clear", "method", "void Clear()", "Очищает консоль"),
            MemberInfo("ForegroundColor", "property", "ConsoleColor ForegroundColor { get; set; }", "Цвет текста консоли"),
            MemberInfo("BackgroundColor", "property", "ConsoleColor BackgroundColor { get; set; }", "Цвет фона консоли"),
            MemberInfo("ResetColor", "method", "void ResetColor()", "Сбрасывает цвета консоли")
        ],
        "Math": [
            MemberInfo("Abs", "method", "double Abs(double value)", "Модуль числа"),
            MemberInfo("Max", "method", "double Max(double a, double b)", "Большее из двух чисел"),
            MemberInfo("Min", "method", "double Min(double a, double b)", "Меньшее из двух чисел"),
            MemberInfo("Pow", "method", "double Pow(double x, double y)", "x в степени y"),
            MemberInfo("Sqrt", "method", "double Sqrt(double value)", "Квадратный корень"),
            MemberInfo("Round", "method", "double Round(double value)", "Округление до целого"),
            MemberInfo("Floor", "method", "double Floor(double value)", "Округление вниз"),
            MemberInfo("Ceiling", "method", "double Ceiling(double value)", "Округление вверх"),
            MemberInfo("Clamp", "method", "double Clamp(double value, double min, double max)", "Ограничивает значение диапазоном"),
            MemberInfo("Sign", "method", "int Sign(double value)", "Знак числа: -1, 0 или 1"),
            MemberInfo("Log", "method", "double Log(double value)", "Натуральный логарифм"),
            MemberInfo("Exp", "method", "double Exp(double value)", "e в степени value"),
            MemberInfo("Sin", "method", "double Sin(double angle)", "Синус угла в радианах"),
            MemberInfo("Cos", "method", "double Cos(double angle)", "Косинус угла в радианах"),
            MemberInfo("Tan", "method", "double Tan(double angle)", "Тангенс угла в радианах"),
            MemberInfo("PI", "field", "double PI", "Число пи"),
            MemberInfo("E", "field", "double E", "Число e")
        ],
        "Convert": [
            MemberInfo("ToInt32", "method", "int ToInt32(object value)", "Преобразует в int"),
            MemberInfo("ToDouble", "method", "double ToDouble(object value)", "Преобразует в double"),
            MemberInfo("ToString", "method", "string ToString(object value)", "Преобразует в строку"),
            MemberInfo("ToBoolean", "method", "bool ToBoolean(object value)", "Преобразует в bool"),
            MemberInfo("ToInt64", "method", "long ToInt64(object value)", "Преобразует в long"),
            MemberInfo("ToChar", "method", "char ToChar(object value)", "Преобразует в char")
        ],
        "char": [
            MemberInfo("IsDigit", "method", "bool IsDigit(char c)", "Цифра ли символ"),
            MemberInfo("IsLetter", "method", "bool IsLetter(char c)", "Буква ли символ"),
            MemberInfo("IsWhiteSpace", "method", "bool IsWhiteSpace(char c)", "Пробельный ли символ"),
            MemberInfo("ToUpper", "method", "char ToUpper(char c)", "Символ заглавным"),
            MemberInfo("ToLower", "method", "char ToLower(char c)", "Символ строчным")
        ],
        "String": [
            MemberInfo("Empty", "field", "string Empty", "Пустая строка"),
            MemberInfo("IsNullOrEmpty", "method", "bool IsNullOrEmpty(string value)", "Пустая строка или null?"),
            MemberInfo("IsNullOrWhiteSpace", "method", "bool IsNullOrWhiteSpace(string value)", "Пустая строка или пробелы?"),
            MemberInfo("Format", "method", "string Format(string format, object arg0)", "Форматирует строку с {0}"),
            MemberInfo("Join", "method", "string Join(string separator, IEnumerable values)", "Склеивает элементы разделителем"),
            MemberInfo("Concat", "method", "string Concat(object a, object b)", "Склеивает значения в строку")
        ],
        "DateTime": [
            MemberInfo("Now", "property", "DateTime Now { get; }", "Текущие дата и время"),
            MemberInfo("Today", "property", "DateTime Today { get; }", "Сегодняшняя дата"),
            MemberInfo("UtcNow", "property", "DateTime UtcNow { get; }", "Текущее время UTC"),
            MemberInfo("Year", "property", "int Year { get; }", "Год"),
            MemberInfo("Month", "property", "int Month { get; }", "Месяц"),
            MemberInfo("Day", "property", "int Day { get; }", "День месяца"),
            MemberInfo("Hour", "property", "int Hour { get; }", "Час"),
            MemberInfo("Minute", "property", "int Minute { get; }", "Минуты"),
            MemberInfo("Second", "property", "int Second { get; }", "Секунды"),
            MemberInfo("AddDays", "method", "DateTime AddDays(double days)", "Дата через N дней")
        ],
        "Environment": [
            MemberInfo("NewLine", "property", "string NewLine { get; }", "Перевод строки"),
            MemberInfo("MachineName", "property", "string MachineName { get; }", "Имя устройства"),
            MemberInfo("UserName", "property", "string UserName { get; }", "Имя пользователя"),
            MemberInfo("OSVersion", "property", "string OSVersion { get; }", "Версия системы"),
            MemberInfo("ProcessorCount", "property", "int ProcessorCount { get; }", "Число ядер процессора"),
            MemberInfo("CurrentDirectory", "property", "string CurrentDirectory { get; }", "Текущая папка")
        ],
        "Random": [
            MemberInfo("Next", "method", "int Next(int min, int max)", "Случайное целое от min до max, не включая max"),
            MemberInfo("NextDouble", "method", "double NextDouble()", "Случайное double от 0 до 1"),
            MemberInfo("Shared", "property", "Random Shared { get; }", "Общий генератор случайных чисел")
        ],
        "string": [
            MemberInfo("Empty", "field", "string Empty", "Пустая строка"),
            MemberInfo("Length", "property", "int Length { get; }", "Количество символов"),
            MemberInfo("Contains", "method", "bool Contains(string value)", "Есть ли подстрока"),
            MemberInfo("Replace", "method", "string Replace(string oldValue, string newValue)", "Заменяет подстроку"),
            MemberInfo("ToUpper", "method", "string ToUpper()", "Все буквы заглавные"),
            MemberInfo("ToLower", "method", "string ToLower()", "Все буквы строчные"),
            MemberInfo("Trim", "method", "string Trim()", "Убирает пробелы по краям"),
            MemberInfo("Substring", "method", "string Substring(int start, int length)", "Вырезает часть строки"),
            MemberInfo("Split", "method", "string[] Split(char separator)", "Делит строку на части"),
            MemberInfo("StartsWith", "method", "bool StartsWith(string value)", "Начинается ли с подстроки"),
            MemberInfo("EndsWith", "method", "bool EndsWith(string value)", "Заканчивается ли подстрокой"),
            MemberInfo("IndexOf", "method", "int IndexOf(string value)", "Позиция подстроки или -1"),
            MemberInfo("PadLeft", "method", "string PadLeft(int width)", "Дополняет слева пробелами"),
            MemberInfo("TrimStart", "method", "string TrimStart()", "Убирает пробелы слева"),
            MemberInfo("TrimEnd", "method", "string TrimEnd()", "Убирает пробелы справа"),
            MemberInfo("PadRight", "method", "string PadRight(int width)", "Дополняет справа пробелами")
        ],
        "List": [
            MemberInfo("Add", "method", "void Add(T item)", "Добавляет элемент в конец"),
            MemberInfo("AddRange", "method", "void AddRange(IEnumerable<T> items)", "Добавляет сразу несколько элементов"),
            MemberInfo("Remove", "method", "bool Remove(T item)", "Удаляет элемент, true если был"),
            MemberInfo("RemoveAt", "method", "void RemoveAt(int index)", "Удаляет по индексу"),
            MemberInfo("Insert", "method", "void Insert(int index, T item)", "Вставляет по индексу"),
            MemberInfo("Contains", "method", "bool Contains(T item)", "Есть ли элемент"),
            MemberInfo("Clear", "method", "void Clear()", "Очищает список"),
            MemberInfo("Count", "property", "int Count { get; }", "Количество элементов"),
            MemberInfo("IndexOf", "method", "int IndexOf(T item)", "Индекс элемента или -1"),
            MemberInfo("Sort", "method", "void Sort()", "Сортирует список"),
            MemberInfo("Reverse", "method", "void Reverse()", "Переворачивает список"),
            MemberInfo("Where", "method", "IEnumerable<T> Where(Func<T,bool> predicate)", "LINQ-фильтр по условию"),
            MemberInfo("Select", "method", "IEnumerable<TResult> Select(Func<T,TResult> selector)", "LINQ-преобразование элементов"),
            MemberInfo("Sum", "method", "double Sum()", "Сумма элементов"),
            MemberInfo("Any", "method", "bool Any()", "Есть ли хоть один элемент"),
            MemberInfo("First", "method", "T First()", "Первый элемент")
        ],
        "Dictionary": [
            MemberInfo("Add", "method", "void Add(TKey key, TValue value)", "Добавляет пару ключ-значение"),
            MemberInfo("Remove", "method", "bool Remove(TKey key)", "Удаляет по ключу"),
            MemberInfo("ContainsKey", "method", "bool ContainsKey(TKey key)", "Есть ли ключ"),
            MemberInfo("TryGetValue", "method", "bool TryGetValue(TKey key, out TValue value)", "Безопасно читает значение по ключу"),
            MemberInfo("ContainsValue", "method", "bool ContainsValue(TValue value)", "Есть ли значение"),
            MemberInfo("Clear", "method", "void Clear()", "Очищает словарь"),
            MemberInfo("Count", "property", "int Count { get; }", "Количество пар"),
            MemberInfo("Keys", "property", "IEnumerable<TKey> Keys { get; }", "Все ключи"),
            MemberInfo("Values", "property", "IEnumerable<TValue> Values { get; }", "Все значения")
        ],
        "HashSet": [
            MemberInfo("Add", "method", "bool Add(T item)", "Добавляет уникальное значение"),
            MemberInfo("Remove", "method", "bool Remove(T item)", "Удаляет значение"),
            MemberInfo("Contains", "method", "bool Contains(T item)", "Есть ли значение"),
            MemberInfo("Clear", "method", "void Clear()", "Очищает множество"),
            MemberInfo("Count", "property", "int Count { get; }", "Количество значений")
        ],
        "Queue": [
            MemberInfo("Enqueue", "method", "void Enqueue(T item)", "Добавляет в конец очереди"),
            MemberInfo("Dequeue", "method", "T Dequeue()", "Забирает первый элемент"),
            MemberInfo("Peek", "method", "T Peek()", "Смотрит первый элемент"),
            MemberInfo("Clear", "method", "void Clear()", "Очищает очередь"),
            MemberInfo("Count", "property", "int Count { get; }", "Количество элементов")
        ],
        "Stack": [
            MemberInfo("Push", "method", "void Push(T item)", "Кладёт на верх стека"),
            MemberInfo("Pop", "method", "T Pop()", "Забирает верхний элемент"),
            MemberInfo("Peek", "method", "T Peek()", "Смотрит верхний элемент"),
            MemberInfo("Clear", "method", "void Clear()", "Очищает стек"),
            MemberInfo("Count", "property", "int Count { get; }", "Количество элементов")
        ],
        "StringBuilder": [
            MemberInfo("Append", "method", "StringBuilder Append(object value)", "Добавляет текст"),
            MemberInfo("AppendLine", "method", "StringBuilder AppendLine(string value)", "Добавляет текст и перевод строки"),
            MemberInfo("ToString", "method", "string ToString()", "Готовая строка"),
            MemberInfo("Length", "property", "int Length { get; }", "Длина собранного текста"),
            MemberInfo("Clear", "method", "StringBuilder Clear()", "Очищает буфер")
        ],
        "int": [
            MemberInfo("Parse", "method", "int Parse(string text)", "Разбирает число из строки, падает на буквах"),
            MemberInfo("TryParse", "method", "bool TryParse(string text, out int result)", "Безопасный разбор числа"),
            MemberInfo("MaxValue", "field", "int MaxValue", "Самое большое значение int"),
            MemberInfo("MinValue", "field", "int MinValue", "Самое маленькое значение int"),
            MemberInfo("ToString", "method", "string ToString()", "Число в строку")
        ],
        "double": [
            MemberInfo("Parse", "method", "double Parse(string text)", "Разбирает дробное число"),
            MemberInfo("TryParse", "method", "bool TryParse(string text, out double result)", "Безопасный разбор дробного числа"),
            MemberInfo("MaxValue", "field", "double MaxValue", "Самое большое значение double"),
            MemberInfo("MinValue", "field", "double MinValue", "Самое маленькое значение double"),
            MemberInfo("NaN", "field", "double NaN", "Не число: результат 0.0/0.0"),
            MemberInfo("PositiveInfinity", "field", "double PositiveInfinity", "Плюс бесконечность"),
            MemberInfo("ToString", "method", "string ToString()", "Число в строку")
        ],
        "bool": [
            MemberInfo("Parse", "method", "bool Parse(string text)", "Разбирает True/False"),
            MemberInfo("TryParse", "method", "bool TryParse(string text, out bool result)", "Безопасный разбор bool"),
            MemberInfo("ToString", "method", "string ToString()", "True/False в строку")
        ],
        "Task": [
            MemberInfo("Delay", "method", "Task Delay(int milliseconds)", "Пауза для await"),
            MemberInfo("Run", "method", "Task Run(Action action)", "Запуск работы в фоне, полный вариант на сервере"),
            MemberInfo("CompletedTask", "property", "Task CompletedTask { get; }", "Уже завершённая задача")
        ],
        "Thread": [
            MemberInfo("Sleep", "method", "void Sleep(int milliseconds)", "Пауза потока в миллисекундах")
        ],
        "Guid": [
            MemberInfo("NewGuid", "method", "Guid NewGuid()", "Новый уникальный идентификатор"),
            MemberInfo("Empty", "field", "Guid Empty", "Пустой Guid")
        ],
        "System": [
            MemberInfo("Console", "class", "class Console", "Консоль: WriteLine, ReadLine"),
            MemberInfo("Math", "class", "class Math", "Математика: Max, Pow, Sqrt"),
            MemberInfo("Convert", "class", "class Convert", "Преобразования типов"),
            MemberInfo("String", "class", "class String", "Работа со строками"),
            MemberInfo("DateTime", "class", "class DateTime", "Дата и время"),
            MemberInfo("Random", "class", "class Random", "Случайные числа"),
            MemberInfo("Exception", "class", "class Exception", "Базовое исключение"),
            MemberInfo("Collections", "namespace", "namespace System.Collections", "Коллекции: List, Dictionary")
        ],
        "Vec3": [
            MemberInfo("x", "field", "double x", "Координата X"),
            MemberInfo("y", "field", "double y", "Координата Y"),
            MemberInfo("z", "field", "double z", "Координата Z"),
            MemberInfo("Length", "property", "double Length { get; }", "Длина вектора"),
            MemberInfo("Normalized", "method", "Vec3 Normalized()", "Вектор длиной 1 в ту же сторону"),
            MemberInfo("Distance", "method", "static double Distance(Vec3 a, Vec3 b)", "Расстояние между точками"),
            MemberInfo("Dot", "method", "static double Dot(Vec3 a, Vec3 b)", "Скалярное произведение"),
            MemberInfo("Cross", "method", "static Vec3 Cross(Vec3 a, Vec3 b)", "Векторное произведение")
        ],
        "Array": [
            MemberInfo("Length", "property", "int Length { get; }", "Количество элементов массива"),
            MemberInfo("Sort", "method", "void Sort(Array array)", "Сортирует массив"),
            MemberInfo("Reverse", "method", "void Reverse(Array array)", "Переворачивает массив"),
            MemberInfo("IndexOf", "method", "int IndexOf(Array array, object value)", "Индекс значения или -1")
        ]
    ]

    private struct Candidate {
        let display: String
        let insert: String
        let detail: String
        let kind: String
        var cursorOffset: Int? = nil
        var boost: Int = 0
    }

    private static func memberCandidate(_ member: MemberInfo, boost: Int = 0) -> Candidate {
        if member.kind == "method" {
            return Candidate(display: member.name, insert: member.name + "()", detail: member.signature + " — " + member.detail, kind: "method", cursorOffset: -1, boost: boost)
        }
        return Candidate(display: member.name, insert: member.name, detail: member.signature + " — " + member.detail, kind: member.kind, boost: boost)
    }

    private static func declaredVariables(in prefix: String) -> [(name: String, type: String)] {
        var result: [(String, String)] = []
        var seen = Set<String>()
        let patterns = [
            #"\b(var|int|double|float|bool|string|char|long|short|byte|decimal|uint|ulong|[A-Z][A-Za-z0-9_]*(?:<[^;{}()]+>)?(?:\[\])?)\s+([a-z_][A-Za-z0-9_]*)\s*(?==|;|,|\))"#,
            #"\(\s*(?:var|int|double|float|bool|string|char|[A-Z][A-Za-z0-9_]*(?:<[^()]+>)?)\s+([a-z_][A-Za-z0-9_]*)\s*(?=[,)])"#
        ]
        for (index, pattern) in patterns.enumerated() {
            guard let regex = try? NSRegularExpression(pattern: pattern) else { continue }
            for match in regex.matches(in: prefix, range: NSRange(prefix.startIndex..., in: prefix)) {
                if index == 0, match.numberOfRanges > 2,
                   let typeRange = Range(match.range(at: 1), in: prefix),
                   let nameRange = Range(match.range(at: 2), in: prefix) {
                    let name = String(prefix[nameRange])
                    if seen.insert(name).inserted { result.append((name, String(prefix[typeRange]))) }
                }
                if index == 1, match.numberOfRanges > 1,
                   let nameRange = Range(match.range(at: 1), in: prefix) {
                    let name = String(prefix[nameRange])
                    if seen.insert(name).inserted { result.append((name, "var")) }
                }
            }
        }
        return result
    }

    private static func methodSignature(_ method: LocalMethod) -> String {
        let params = method.parameters.enumerated().map { index, name in
            var part = ""
            if index < method.parameterKinds.count, !method.parameterKinds[index].isEmpty {
                part += method.parameterKinds[index] + " "
            }
            if index < method.parameterTypes.count, !method.parameterTypes[index].isEmpty {
                part += method.parameterTypes[index] + " "
            }
            part += name
            if index < method.parameterDefaults.count, !method.parameterDefaults[index].isEmpty {
                part += " = " + method.parameterDefaults[index]
            }
            return part
        }.joined(separator: ", ")
        return "\(method.name)(\(params))"
    }

    static func completions(files: [SourcePayload], currentPath: String, text: String, cursor: Int) -> [CompletionItem] {
        let ns = text as NSString
        let safeCursor = max(0, min(cursor, ns.length))
        let prefix = ns.substring(to: safeCursor)
        let cleanPrefix = stripStringsAndComments(prefix)
        var candidates: [Candidate] = []
        var typed = ""

        // Member access: Owner. or Owner.Ty — popup immediately, locally.
        let memberPattern = #"([A-Za-z_][A-Za-z0-9_]*(?:\s*\??\.\s*[A-Za-z_][A-Za-z0-9_]*)*)\s*\??\.\s*([A-Za-z_][A-Za-z0-9_]*)?$"#
        var isMemberAccess = false
        if let regex = try? NSRegularExpression(pattern: memberPattern),
           let match = regex.firstMatch(in: cleanPrefix, range: NSRange(cleanPrefix.startIndex..., in: cleanPrefix)),
           let chainRange = Range(match.range(at: 1), in: cleanPrefix) {
            isMemberAccess = true
            if match.numberOfRanges > 2, let typedRange = Range(match.range(at: 2), in: cleanPrefix) {
                typed = String(cleanPrefix[typedRange])
            }
            let chain = String(cleanPrefix[chainRange])
            let owner = chain.split(separator: ".").last.map { $0.trimmingCharacters(in: .whitespaces) } ?? ""
            let classes = parseClasses(files)
            var resolvedType: String? = nil
            let chainType: [String: String] = [
                "Where": "List", "Select": "List", "OrderBy": "List", "OrderByDescending": "List", "ToList": "List",
                "Trim": "string", "ToUpper": "string", "ToLower": "string", "Replace": "string", "Substring": "string",
                "ToString": "string", "ReadLine": "string", "Split": "Array"
            ]
            if let chained = chainType[owner] {
                resolvedType = chained
            } else if memberInfos[owner] != nil || classes[owner] != nil {
                resolvedType = owner
            } else if owner == "this" || owner == "base" {
                // Enclosing class = last class declared before the cursor.
                if let classRegex = try? NSRegularExpression(pattern: #"\bclass\s+([A-Za-z_][A-Za-z0-9_]*)"#),
                   let last = classRegex.matches(in: cleanPrefix, range: NSRange(cleanPrefix.startIndex..., in: cleanPrefix)).last,
                   let nameRange = Range(last.range(at: 1), in: cleanPrefix) {
                    resolvedType = String(cleanPrefix[nameRange])
                }
            } else {
                resolvedType = inferType(owner: owner, in: prefix)
            }
            if let type = resolvedType {
                let baseType = type.split(separator: "<").first.map(String.init) ?? type
                if type.hasSuffix("[]") {
                    candidates += (memberInfos["Array"] ?? []).map { memberCandidate($0) }
                } else if let known = memberInfos[baseType] {
                    candidates += known.map { memberCandidate($0) }
                }
                var currentType: String? = baseType
                var visited = Set<String>()
                while let current = currentType, !visited.contains(current), let localClass = classes[current] {
                    visited.insert(current)
                    for (fieldName, fieldType) in localClass.fields.sorted(by: { $0.key < $1.key }) {
                        candidates.append(Candidate(display: fieldName, insert: fieldName, detail: "\(fieldType) \(current).\(fieldName) — поле или свойство твоего класса", kind: "property"))
                    }
                    for method in localClass.methods.values.sorted(by: { $0.name < $1.name }) {
                        candidates.append(Candidate(display: method.name, insert: method.name + "()", detail: "\(current).\(methodSignature(method)) — метод твоего класса", kind: "method", cursorOffset: -1))
                    }
                    currentType = localClass.baseName
                }
            }
            if resolvedType != nil {
                candidates += ["ToString", "Equals", "GetHashCode", "GetType"].map {
                    Candidate(display: $0, insert: $0 + "()", detail: "object.\($0)() — есть у каждого объекта", kind: "method", cursorOffset: -1, boost: 5)
                }
            }
        } else {
            // Plain word completion. Nothing typed = no popup, like a real IDE.
            let wordPattern = #"([A-Za-z_][A-Za-z0-9_]*)$"#
            if let regex = try? NSRegularExpression(pattern: wordPattern),
               let match = regex.firstMatch(in: cleanPrefix, range: NSRange(cleanPrefix.startIndex..., in: cleanPrefix)),
               let wordRange = Range(match.range(at: 1), in: cleanPrefix) {
                typed = String(cleanPrefix[wordRange])
            }
            guard !typed.isEmpty else { return [] }
            let classes = parseClasses(files)
            for variable in declaredVariables(in: prefix) {
                candidates.append(Candidate(display: variable.name, insert: variable.name, detail: "\(variable.type) \(variable.name) — твоя переменная", kind: "variable", boost: -2))
            }
            for (className, localClass) in classes.sorted(by: { $0.key < $1.key }) {
                candidates.append(Candidate(display: className, insert: className, detail: "class \(className)" + (localClass.baseName.map { " : \($0)" } ?? "") + " — твой класс, без скобок", kind: "class"))
                for method in localClass.methods.values {
                    candidates.append(Candidate(display: method.name, insert: method.name + "()", detail: "\(className).\(methodSignature(method)) — метод твоего класса", kind: "method", cursorOffset: -1))
                }
            }
            let typeBoost: [String: Int] = ["Console": -6, "Math": -3, "Convert": -2, "String": -2, "List": -3, "Dictionary": -3, "Random": -2, "DateTime": -1, "Exception": 9]
            for typeName in ["Console", "Math", "Convert", "String", "DateTime", "Random", "List", "Dictionary", "HashSet", "Queue", "Stack", "StringBuilder", "Task", "Thread", "Environment", "Guid", "Exception"] {
                candidates.append(Candidate(display: typeName, insert: typeName, detail: "Тип \(typeName) — после него поставь точку", kind: "class", boost: typeBoost[typeName] ?? 0))
            }
            for keyword in keywords {
                let needsSpace = ["using", "namespace", "class", "struct", "interface", "enum", "return", "new", "throw", "case"].contains(keyword)
                candidates.append(Candidate(display: keyword, insert: keyword + (needsSpace ? " " : ""), detail: "Ключевое слово C#", kind: "keyword", boost: 3))
            }
            candidates += [
                Candidate(display: "Console.WriteLine", insert: "Console.WriteLine()", detail: "void WriteLine(object value) — печать с переводом строки", kind: "snippet", cursorOffset: -1, boost: -7),
                Candidate(display: "Console.ReadLine", insert: "Console.ReadLine()", detail: "string ReadLine() — чтение строки ввода", kind: "snippet", cursorOffset: -1),
                Candidate(display: "if", insert: "if () {\n    \n}", detail: "if (условие) { } — ветвление", kind: "snippet", cursorOffset: -11),
                Candidate(display: "while", insert: "while () {\n    \n}", detail: "while (условие) { } — цикл", kind: "snippet", cursorOffset: -11),
                Candidate(display: "for", insert: "for (int i = 0; i < 10; i++) {\n    \n}", detail: "for — цикл со счётчиком", kind: "snippet", cursorOffset: -6),
                Candidate(display: "foreach", insert: "foreach (var item in items) {\n    \n}", detail: "foreach — перебор коллекции", kind: "snippet", cursorOffset: -6),
                Candidate(display: "class", insert: "class ", detail: "class Имя { } — после имени класса скобки () не нужны", kind: "snippet", boost: -1),
                Candidate(display: "namespace", insert: "namespace ", detail: "namespace Имя { } — после имени скобки () не нужны", kind: "snippet", boost: -1),
                Candidate(display: "static void Main", insert: "static void Main()\n{\n    \n}", detail: "Точка входа программы", kind: "snippet", cursorOffset: -6),
                Candidate(display: "try/catch", insert: "try {\n    \n} catch (Exception ex) {\n    Console.WriteLine(ex.Message);\n}", detail: "Обработка исключений", kind: "snippet")
            ]
        }

        let lowered = typed.lowercased()
        func isCamelMatch(_ display: String, typed: String) -> Bool {
            let initials = display.filter { $0.isUppercase }
            return typed.count >= 2 && initials.lowercased().hasPrefix(typed.lowercased())
        }
        func score(_ candidate: Candidate) -> Int {
            let name = candidate.display.lowercased()
            var value = candidate.boost * 10
            if lowered.isEmpty { value += 0 }
            else if name == lowered { value -= 100 }
            else if name.hasPrefix(lowered) { value -= 50 }
            else if name.contains(lowered) { value -= 10 }
            else if isCamelMatch(candidate.display, typed: typed) { value -= 30 }
            else { value += 1000 }
            let frequency: [String: Int] = ["writeline": -34, "write": -24, "readline": -18, "console": -28, "console.writeline": -34, "add": -12, "count": -10, "containskey": -10, "trygetvalue": -8]
            if let frequent = frequency[name] { value += frequent }
            if name.hasSuffix("exception") && !lowered.contains("exception") && lowered.count < 4 { value += 90 }
            if candidate.display.count > 24 { value += 18 }
            switch candidate.kind {
            case "variable": value -= 6
            case "method": value -= 5
            case "property", "field": value -= 4
            case "class": value -= 3
            case "snippet": value -= 2
            case "keyword": value += 2
            default: break
            }
            return value
        }
        var seen = Set<String>()
        let ranked = candidates
            .filter { typed.isEmpty || $0.display.lowercased().contains(lowered) || isCamelMatch($0.display, typed: typed) }
            .sorted { left, right in
                let leftScore = score(left)
                let rightScore = score(right)
                if leftScore != rightScore { return leftScore < rightScore }
                if left.display.count != right.display.count { return left.display.count < right.display.count }
                return left.display < right.display
            }
            .filter { seen.insert($0.display + "|" + $0.detail).inserted }
        _ = isMemberAccess
        return ranked.prefix(50).map {
            CompletionItem(displayText: $0.display, insertText: $0.insert, detail: $0.detail, kind: $0.kind, cursorOffset: $0.cursorOffset)
        }
    }

    static func signatureHelp(files: [SourcePayload], text: String, cursor: Int) -> String? {
        let ns = text as NSString
        let safeCursor = max(0, min(cursor, ns.length))
        let prefix = stripStringsAndComments(ns.substring(to: safeCursor))
        let chars = Array(prefix)
        var depth = 0
        var openIndex: Int? = nil
        var index = chars.count - 1
        while index >= 0 {
            let char = chars[index]
            if char == ")" || char == "]" { depth += 1 }
            if char == "(" || char == "[" {
                if depth == 0 { openIndex = index; break }
                depth -= 1
            }
            index -= 1
        }
        guard let open = openIndex, chars[open] == "(" else { return nil }
        var nameEnd = open
        while nameEnd > 0 && chars[nameEnd - 1] == " " { nameEnd -= 1 }
        var nameStart = nameEnd
        while nameStart > 0 && (chars[nameStart - 1].isLetter || chars[nameStart - 1].isNumber || chars[nameStart - 1] == "_" || chars[nameStart - 1] == ".") {
            nameStart -= 1
        }
        let fullName = String(chars[nameStart..<nameEnd])
        guard !fullName.isEmpty else { return nil }
        let parts = fullName.split(separator: ".").map(String.init)
        let methodName = parts.last ?? fullName
        if ["if", "while", "for", "foreach", "switch", "catch", "using", "lock", "return"].contains(methodName) { return nil }
        var commas = 0
        var innerDepth = 0
        for char in chars[(open + 1)...] {
            if char == "(" || char == "[" || char == "{" { innerDepth += 1 }
            if char == ")" || char == "]" || char == "}" { innerDepth -= 1 }
            if char == "," && innerDepth == 0 { commas += 1 }
        }
        if parts.count >= 2, let members = memberInfos[parts[parts.count - 2]],
           let member = members.first(where: { $0.name == methodName }) {
            return "\(member.signature)  •  параметр \(commas + 1)  •  \(member.detail)"
        }
        let classes = parseClasses(files)
        for localClass in classes.values {
            if let method = localClass.methods[methodName] {
                let params = method.parameters.enumerated().map { index, name in
                    let kind = index < method.parameterKinds.count && !method.parameterKinds[index].isEmpty ? method.parameterKinds[index] + " " : ""
                    let type = index < method.parameterTypes.count ? method.parameterTypes[index] + " " : ""
                    let defaultValue = index < method.parameterDefaults.count && !method.parameterDefaults[index].isEmpty ? " = " + method.parameterDefaults[index] : ""
                    let marker = index == commas ? "▶ " : ""
                    return marker + kind + type + name + defaultValue
                }.joined(separator: ", ")
                return "\(localClass.name).\(methodName)(\(params.isEmpty ? "без параметров" : params))  •  параметр \(commas + 1)"
            }
        }
        if let doc = documentation.first(where: { $0.title == fullName || $0.title.hasSuffix("." + methodName) }) {
            return "\(doc.signature)  •  параметр \(commas + 1)  •  \(doc.text)"
        }
        return "\(methodName)(…)  •  параметр \(commas + 1)"
    }

    static func unsupportedLocalReason(files: [SourcePayload]) -> String? {
        let checks: [(String, String)] = [
            (#"(?m)^\s*#\s*(if|elif|else|endif)\b"#, "#if меняет смысл файла"),
            (#"\byield\s+(return|break)\b"#, "yield"),
            (#"\bunsafe\b|\bstackalloc\b"#, "unsafe и указатели"),
            (#"\block\s*\("#, "lock и потоки"),
            (#"\bTask\.Run\b|\bnew\s+Thread\b"#, "потоки"),
            (#"\bFile\.|\bDirectory\.|\bHttpClient\b|\bProcess\.Start\b"#, "файлы, сеть или процессы"),
            (#"\bdynamic\b|\bReflection\b|\bAssembly\.Load\b"#, "dynamic и рефлексия"),
            (#"\bdelegate\s+[A-Za-z_]"#, "delegate"),
            (#"\bevent\s+[A-Za-z_]"#, "event"),
            (#"\bswitch\s*\{"#, "switch-выражение"),
            (#"\(\s*(?:int|double|float|bool|string|char|long|var|[A-Z][A-Za-z0-9_]*)\s+[A-Za-z_][A-Za-z0-9_]*\s*,\s*(?:int|double|float|bool|string|char|long|var|[A-Z][A-Za-z0-9_]*)\s+[A-Za-z_]"#, "кортежи tuple"),
            (#"\bvar\s*\(\s*[A-Za-z_][A-Za-z0-9_]*\s*,"#, "деконструкция tuple"),
            (#"\bSpan<|\bMemory<"# , "Span и Memory")
        ]
        for file in files {
            let stripped = stripStringsAndComments(file.text)
            for (pattern, name) in checks {
                if stripped.range(of: pattern, options: .regularExpression) != nil {
                    return name
                }
            }
        }
        return nil
    }

    private static func editDistance(_ left: String, _ right: String) -> Int {
        let a = Array(left.lowercased())
        let b = Array(right.lowercased())
        if a.isEmpty { return b.count }
        if b.isEmpty { return a.count }
        var previous = Array(0...b.count)
        for i in 1...a.count {
            var current = [i]
            for j in 1...b.count {
                current.append(min(previous[j] + 1, current[j - 1] + 1, previous[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1)))
            }
            previous = current
        }
        return previous[b.count]
    }

    private static func closestName(_ name: String, in candidates: [String]) -> String? {
        candidates
            .map { ($0, editDistance(name, $0)) }
            .filter { $0.1 <= 2 || $0.0.hasPrefix(name) || name.hasPrefix($0.0) }
            .sorted { $0.1 < $1.1 }
            .first?.0
    }

    static func diagnostics(files: [SourcePayload]) -> [DiagnosticItem] {
        var result: [DiagnosticItem] = []
        if let reason = unsupportedLocalReason(files: files), let first = files.first {
            result.append(DiagnosticItem(path: first.path, line: 1, column: 1, severity: "Info", message: "Этот фрагмент на телефоне исполнить нельзя: \(reason).", code: "LOCAL011"))
        }
        do {
            let classes = parseClasses(files)
            for localClass in classes.values where localClass.kind != "interface" {
                var implemented = Set(localClass.methods.keys)
                var current = localClass.baseName
                var visited = Set<String>()
                while let base = current, !visited.contains(base), let baseClass = classes[base] {
                    visited.insert(base)
                    implemented.formUnion(baseClass.methods.keys)
                    current = baseClass.baseName
                }
                for interfaceName in localClass.interfaceNames {
                    guard let contract = classes[interfaceName], contract.kind == "interface" else { continue }
                    for required in contract.interfaceMethods where !implemented.contains(required) {
                        result.append(DiagnosticItem(path: files.first?.path ?? "Program.cs", line: 1, column: 1, severity: "Error", message: "\(localClass.kind) \(localClass.name) обещал интерфейс \(interfaceName), но не реализовал метод \(required).", code: "LOCAL013"))
                    }
                }
            }
        }
        for file in files {
            // LOCAL014: obvious literal type mismatch in a declaration.
            if let typeRegex = try? NSRegularExpression(pattern: #"\b(int|long|double|float|bool|string|char)\s+([A-Za-z_][A-Za-z0-9_]*)\s*=\s*("[^"]*"|'[^']*'|true|false|-?\d+(?:\.\d+)?)\s*;"#) {
                for match in typeRegex.matches(in: file.text, range: NSRange(file.text.startIndex..., in: file.text)) {
                    guard let typeRange = Range(match.range(at: 1), in: file.text),
                          let nameRange = Range(match.range(at: 2), in: file.text),
                          let valueRange = Range(match.range(at: 3), in: file.text) else { continue }
                    let declared = String(file.text[typeRange])
                    let literal = String(file.text[valueRange])
                    let literalType: String
                    if literal.hasPrefix("\"") { literalType = "string" }
                    else if literal.hasPrefix("'") { literalType = "char" }
                    else if literal == "true" || literal == "false" { literalType = "bool" }
                    else if literal.contains(".") { literalType = "double" }
                    else { literalType = "int" }
                    let compatible = declared == literalType
                        || (declared == "double" || declared == "float") && literalType == "int"
                        || declared == "long" && literalType == "int"
                    if !compatible {
                        let line = file.text[..<typeRange.lowerBound].components(separatedBy: "\n").count
                        result.append(DiagnosticItem(path: file.path, line: line, column: 1, severity: "Error", message: "Тип не совпадает: \(declared) \(file.text[nameRange]) нельзя присвоить \(literalType). Проверь тип слева или значение справа.", code: "LOCAL014"))
                    }
                }
            }
        }
        for file in files {
            let stripped = stripStringsAndComments(file.text)
            for pair in [("(", ")"), ("{", "}"), ("[", "]")] {
                let open = stripped.filter { String($0) == pair.0 }.count
                let close = stripped.filter { String($0) == pair.1 }.count
                if open != close {
                    result.append(DiagnosticItem(path: file.path, line: 1, column: 1, severity: "Error", message: "Несбалансированные скобки \(pair.0)\(pair.1): \(open) / \(close)", code: "LOCAL001"))
                }
            }
            let badDeclaration = try? NSRegularExpression(pattern: #"\b(namespace|class|struct|interface|enum|record)\s+([A-Za-z_][A-Za-z0-9_]*)\s*\("#)
            let methodDeclaration = try? NSRegularExpression(pattern: #"^(?:public|private|protected|internal|static|virtual|override|abstract|sealed|async|partial|\s)*(?:void|int|double|float|bool|string|char|long|var|Task|[A-Z][A-Za-z0-9_<>]*)\s+[A-Za-z_][A-Za-z0-9_]*\s*\([^)]*\)\s*\{?$"#)
            for (index, rawLine) in stripped.components(separatedBy: "\n").enumerated() {
                let lineNumber = index + 1
                let line = rawLine.trimmingCharacters(in: .whitespaces)
                if let regex = badDeclaration {
                    let matches = regex.matches(in: line, range: NSRange(line.startIndex..., in: line))
                    if !matches.isEmpty {
                        for match in matches {
                            guard let keywordRange = Range(match.range(at: 1), in: line),
                                  let nameRange = Range(match.range(at: 2), in: line) else { continue }
                            result.append(DiagnosticItem(path: file.path, line: lineNumber, column: max(1, line.distance(from: line.startIndex, to: nameRange.lowerBound) + 1), severity: "Error", message: "После \(line[keywordRange]) \(line[nameRange]) не нужны скобки (): правильно — \(line[keywordRange]) \(line[nameRange]) {", code: "LOCAL004"))
                        }
                        continue
                    }
                }
                // LOCAL003 compact: Console.Write("x") } on one line.
                if line.range(of: #"(Console\.\w+\s*\(.*\)|return\s+[^;{}]+|throw\s+[^;{}]+)\s*\}"#, options: .regularExpression) != nil {
                    result.append(DiagnosticItem(path: file.path, line: lineNumber, column: max(1, line.count), severity: "Error", message: "Не хватает точки с запятой ; в конце оператора", code: "LOCAL003"))
                    continue
                }
                // LOCAL006: assignment inside a condition is almost always
                // a mistyped comparison (x = 5 instead of x == 5).
                if let condition = try? NSRegularExpression(pattern: #"^\s*(?:if|while)\s*\((.*)\)"#),
                   let match = condition.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)),
                   let innerRange = Range(match.range(at: 1), in: line) {
                    let inner = String(line[innerRange])
                    let scrubbed = inner
                        .replacingOccurrences(of: "==", with: "  ")
                        .replacingOccurrences(of: "!=", with: "  ")
                        .replacingOccurrences(of: "<=", with: "  ")
                        .replacingOccurrences(of: ">=", with: "  ")
                        .replacingOccurrences(of: "=>", with: "  ")
                    if scrubbed.contains("=") && !scrubbed.contains("= new") {
                        result.append(DiagnosticItem(path: file.path, line: lineNumber, column: 1, severity: "Warning", message: "В условии присваивание = вместо сравнения ==. Ты хотел проверить или изменить значение?", code: "LOCAL006"))
                    }
                }
                // LOCAL008: an empty catch hides the real error.
                if line.range(of: #"catch\s*(\([^)]*\))?\s*\{\s*\}"#, options: .regularExpression) != nil {
                    result.append(DiagnosticItem(path: file.path, line: lineNumber, column: 1, severity: "Warning", message: "Пустой catch прячет ошибку. Хотя бы выведи ex.Message, чтобы знать причину.", code: "LOCAL008"))
                }
                // LOCAL009: semicolon right after if/while/for header makes
                // the following block run unconditionally.
                if line.range(of: #"^(if|while|for|foreach)\s*\(.*\)\s*;$"#, options: .regularExpression) != nil {
                    result.append(DiagnosticItem(path: file.path, line: lineNumber, column: max(1, line.count), severity: "Warning", message: "Точка с запятой сразу после условия: блок ниже выполнится всегда, условие ничего не решает.", code: "LOCAL009"))
                }
                // LOCAL010: division or modulo by a literal zero.
                if line.range(of: #"[\/%]\s*0(\.0+)?\s*([;),]|$)"#, options: .regularExpression) != nil {
                    result.append(DiagnosticItem(path: file.path, line: lineNumber, column: 1, severity: "Warning", message: "Деление на ноль: для целых чисел программа упадёт с DivideByZeroException, для double получится Infinity или NaN.", code: "LOCAL010"))
                }
                if line.isEmpty || line.hasPrefix("#") || line.hasPrefix("[") { continue }
                if line.hasSuffix(";") || line.hasSuffix("{") || line.hasSuffix("}") || line.hasSuffix(":")
                    || line.hasSuffix(",") || line.hasSuffix("(") || line.hasSuffix(".") || line.hasSuffix("?")
                    || line.hasSuffix("+") || line.hasSuffix("-") || line.hasSuffix("*") || line.hasSuffix("/")
                    || line.hasSuffix("=") || line.hasSuffix("&") || line.hasSuffix("|") { continue }
                if line.hasPrefix("namespace ") || line.hasPrefix("class ") || line.hasPrefix("public class")
                    || line.hasPrefix("static class") || line.hasPrefix("private class") || line.hasPrefix("internal class")
                    || line.hasPrefix("struct ") || line.hasPrefix("interface ") || line.hasPrefix("enum ")
                    || line.hasPrefix("record ") || line.hasPrefix("else") || line == "try" || line == "finally"
                    || line == "do" || line.hasPrefix("case ") || line.hasPrefix("default") { continue }
                if let regex = methodDeclaration,
                   regex.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)) != nil { continue }
                let control = ["if ", "if(", "while ", "while(", "for ", "for(", "foreach ", "foreach(", "switch ", "switch(", "catch ", "catch(", "using ", "using(", "lock ", "lock("]
                if control.contains(where: { line.hasPrefix($0) }) && !line.hasPrefix("using System") && !line.contains("= new") {
                    if line.hasPrefix("using ") && !line.contains("(") {
                        result.append(DiagnosticItem(path: file.path, line: lineNumber, column: line.count, severity: "Error", message: "Не хватает точки с запятой ; после using", code: "LOCAL003"))
                    }
                    continue
                }
                let looksLikeStatement = line.hasPrefix("Console.")
                    || line.hasPrefix("return ") || line == "return" || line == "break" || line == "continue"
                    || line.hasPrefix("throw ") || line.hasSuffix("++") || line.hasSuffix("--")
                    || (line.contains("=") && !line.contains("==") && !line.contains("<=") && !line.contains(">=") && !line.contains("!=") && !line.contains("=>"))
                    || (line.hasSuffix(")") && (line.contains(".") || line.first?.isLetter == true))
                    || line.hasPrefix("using ")
                if looksLikeStatement {
                    result.append(DiagnosticItem(path: file.path, line: lineNumber, column: max(1, line.count), severity: "Error", message: "Не хватает точки с запятой ; в конце оператора", code: "LOCAL003"))
                }
            }
            // LOCAL007: code after return/break/continue/throw in the same
            // block can never run.
            var deadAtDepth: Int? = nil
            var braceDepth = 0
            for (index, rawLine) in stripped.components(separatedBy: "\n").enumerated() {
                let line = rawLine.trimmingCharacters(in: .whitespaces)
                let opens = line.filter { $0 == "{" }.count
                let closes = line.filter { $0 == "}" }.count
                if let dead = deadAtDepth {
                    if braceDepth < dead || line.hasPrefix("}") {
                        deadAtDepth = nil
                    } else if !line.isEmpty && !line.hasPrefix("case ") && !line.hasPrefix("default")
                                && !line.hasPrefix("else") && !line.hasPrefix("catch") && !line.hasPrefix("finally") {
                        result.append(DiagnosticItem(path: file.path, line: index + 1, column: 1, severity: "Warning", message: "Этот код никогда не выполнится: выше уже есть return, break, continue или throw.", code: "LOCAL007"))
                        deadAtDepth = nil
                    }
                }
                if line.range(of: #"^(return\b.*|break|continue|throw\b.*);$"#, options: .regularExpression) != nil {
                    deadAtDepth = braceDepth + opens - closes
                }
                braceDepth += opens - closes
                if braceDepth < 0 { braceDepth = 0 }
            }
            if let regex = try? NSRegularExpression(pattern: #"\b(?:int|double|float|bool|string|char|long|var)\s+([a-z_][A-Za-z0-9_]*)\s*="#) {
                for match in regex.matches(in: stripped, range: NSRange(stripped.startIndex..., in: stripped)) {
                    guard let nameRange = Range(match.range(at: 1), in: stripped) else { continue }
                    let name = String(stripped[nameRange])
                    let wordRegex = try? NSRegularExpression(pattern: "\\b" + NSRegularExpression.escapedPattern(for: name) + "\\b")
                    let uses = wordRegex?.numberOfMatches(in: stripped, range: NSRange(stripped.startIndex..., in: stripped)) ?? 0
                    if uses <= 1 {
                        let line = stripped[..<nameRange.lowerBound].components(separatedBy: "\n").count
                        result.append(DiagnosticItem(path: file.path, line: line, column: 1, severity: "Warning", message: "Переменная \(name) объявлена, но не используется", code: "LOCAL005"))
                    }
                }
            }
            // LOCAL012: unknown capitalized root before a dot, e.g.
            // Consol.WriteLine — almost always a typo of a known type.
            do {
                var known: Set<String> = ["Console", "Math", "Convert", "String", "DateTime", "Random",
                    "Environment", "Exception", "List", "Dictionary", "HashSet", "Queue", "Stack",
                    "StringBuilder", "Task", "Thread", "Guid", "Array", "Char", "Vec3", "System", "int", "double", "long", "bool", "string", "char"]
                known.formUnion(parseClasses(files).keys)
                if let decl = try? NSRegularExpression(pattern: #"\b(?:var|int|double|float|bool|string|char|long|[A-Z][A-Za-z0-9_<>]*)\s+([A-Za-z_][A-Za-z0-9_]*)\b"#) {
                    for match in decl.matches(in: stripped, range: NSRange(stripped.startIndex..., in: stripped)) {
                        if let range = Range(match.range(at: 1), in: stripped) {
                            known.insert(String(stripped[range]))
                        }
                    }
                }
                if let ns = try? NSRegularExpression(pattern: #"\bnamespace\s+([A-Za-z_][A-Za-z0-9_.]*)"#) {
                    for match in ns.matches(in: stripped, range: NSRange(stripped.startIndex..., in: stripped)) {
                        if let range = Range(match.range(at: 1), in: stripped) {
                            for part in String(stripped[range]).split(separator: ".") { known.insert(String(part)) }
                        }
                    }
                }
                if let rootRegex = try? NSRegularExpression(pattern: #"(?<![A-Za-z0-9_.])([A-Z][A-Za-z0-9_]*)\s*\."#) {
                    var reported = Set<String>()
                    for match in rootRegex.matches(in: stripped, range: NSRange(stripped.startIndex..., in: stripped)) {
                        guard let range = Range(match.range(at: 1), in: stripped) else { continue }
                        let root = String(stripped[range])
                        if known.contains(root) || reported.contains(root) { continue }
                        reported.insert(root)
                        let suggestion = closestName(root, in: Array(known))
                        let line = stripped[..<range.lowerBound].components(separatedBy: "\n").count
                        let column = (stripped[..<range.lowerBound].components(separatedBy: "\n").last?.count ?? 0) + 1
                        result.append(DiagnosticItem(path: file.path, line: line, column: column, severity: "Error",
                            message: "Неизвестное имя \(root)." + (suggestion.map { " Может, ты хотел \($0)?" } ?? " Проверь написание или объявление."),
                            code: "LOCAL012"))
                    }
                }
                if let memberRegex = try? NSRegularExpression(pattern: #"\b(Console|Math|Convert)\s*\.\s*([A-Za-z_][A-Za-z0-9_]*)"#) {
                    for match in memberRegex.matches(in: stripped, range: NSRange(stripped.startIndex..., in: stripped)) {
                        guard let ownerRange = Range(match.range(at: 1), in: stripped),
                              let memberRange = Range(match.range(at: 2), in: stripped) else { continue }
                        let owner = String(stripped[ownerRange])
                        let member = String(stripped[memberRange])
                        let knownMembers = (memberInfos[owner] ?? []).map { $0.name }
                        if !knownMembers.contains(member) {
                            let suggestion = closestName(member, in: knownMembers)
                            let line = stripped[..<memberRange.lowerBound].components(separatedBy: "\n").count
                            let column = (stripped[..<memberRange.lowerBound].components(separatedBy: "\n").last?.count ?? 0) + 1
                            result.append(DiagnosticItem(path: file.path, line: line, column: column, severity: "Error",
                                message: "У \(owner) нет члена \(member)." + (suggestion.map { " Может, ты хотел \($0)?" } ?? ""),
                                code: "LOCAL012"))
                        }
                    }
                }
            }
            if !file.text.contains("Main") && (file.path == "Program.cs" || file.path.hasSuffix("/Program.cs")) {
                result.append(DiagnosticItem(path: file.path, line: 1, column: 1, severity: "Warning", message: "Не найден метод Main", code: "LOCAL002"))
            }
        }
        return result
    }

    static func definition(files: [SourcePayload], text: String, cursor: Int) -> [LocationItem] {
        let word = wordAt(text: text, cursor: cursor)
        guard !word.isEmpty else { return [] }
        var result: [LocationItem] = []
        for file in files {
            for (index, line) in file.text.components(separatedBy: "\n").enumerated() {
                if line.contains("class \(word)") || line.contains("struct \(word)") || line.contains(" \(word)(") || line.contains(" \(word) {") {
                    result.append(LocationItem(path: file.path, line: index + 1, column: 1))
                }
            }
        }
        return result
    }

    static func references(files: [SourcePayload], text: String, cursor: Int) -> [LocationItem] {
        let word = wordAt(text: text, cursor: cursor)
        guard !word.isEmpty else { return [] }
        var result: [LocationItem] = []
        for file in files {
            for (index, line) in file.text.components(separatedBy: "\n").enumerated() where line.contains(word) {
                result.append(LocationItem(path: file.path, line: index + 1, column: 1))
            }
        }
        return Array(result.prefix(200))
    }

    static func rename(files: [SourcePayload], oldName: String, newName: String) -> [SourcePayload] {
        guard !oldName.isEmpty, !newName.isEmpty,
              let regex = try? NSRegularExpression(pattern: "\\b" + NSRegularExpression.escapedPattern(for: oldName) + "\\b") else { return files }
        return files.map { file in
            // Match on blanked text so mentions inside strings/comments
            // are not renamed; offsets are preserved by the blanking.
            let stripped = stripStringsAndComments(file.text)
            let matches = regex.matches(in: stripped, range: NSRange(stripped.startIndex..., in: stripped))
            guard !matches.isEmpty else { return file }
            var result = file.text
            for match in matches.reversed() {
                guard let strippedRange = Range(match.range, in: stripped) else { continue }
                let startOffset = stripped.distance(from: stripped.startIndex, to: strippedRange.lowerBound)
                let length = stripped.distance(from: strippedRange.lowerBound, to: strippedRange.upperBound)
                let start = result.index(result.startIndex, offsetBy: startOffset)
                let end = result.index(start, offsetBy: length)
                result.replaceSubrange(start..<end, with: newName)
            }
            return SourcePayload(path: file.path, text: result)
        }
    }

    static func quickInfo(files: [SourcePayload], text: String, cursor: Int) -> String {
        let word = wordAt(text: text, cursor: cursor)
        if let doc = documentation.first(where: { $0.title == word || $0.title.hasSuffix("." + word) }) {
            return "\(doc.title)\n\(doc.signature)\n\n\(doc.text)"
        }
        let classes = parseClasses(files)
        if let localClass = classes[word] {
            let fields = localClass.fields.keys.sorted().joined(separator: ", ")
            let methods = localClass.methods.values.map { "\($0.name)(\($0.parameters.joined(separator: ", ")))" }.sorted().joined(separator: ", ")
            return "class \(word)" + (localClass.baseName.map { " : \($0)" } ?? "") + "\nПоля: \(fields.isEmpty ? "—" : fields)\nМетоды: \(methods.isEmpty ? "—" : methods)"
        }
        for localClass in classes.values {
            if let method = localClass.methods[word] {
                return "\(localClass.name).\(method.name)(\(method.parameters.joined(separator: ", ")))\nЛокальный метод проекта."
            }
            if let type = localClass.fields[word] {
                return "\(type) \(localClass.name).\(word)\nЛокальное поле или свойство проекта."
            }
        }
        return word.isEmpty ? "Поставь курсор на символ." : "\(word)\nЛокальная информация не найдена. Онлайн Roslyn даст полную справку."
    }

    static func search(files: [SourcePayload], query: String) -> [(path: String, line: Int, preview: String)] {
        guard !query.isEmpty else { return [] }
        var result: [(String, Int, String)] = []
        for file in files {
            for (index, line) in file.text.components(separatedBy: "\n").enumerated() where line.localizedCaseInsensitiveContains(query) {
                result.append((file.path, index + 1, line.trimmingCharacters(in: .whitespaces)))
                if result.count >= 100 { return result }
            }
        }
        return result
    }

    static func quickFix(text: String) -> String {
        var result = text
        if let regex = try? NSRegularExpression(pattern: #"\b(namespace|class|struct|interface|enum|record)(\s+)([A-Za-z_][A-Za-z0-9_]*)\s*\(\s*\)"#) {
            result = regex.stringByReplacingMatches(in: result, range: NSRange(result.startIndex..., in: result), withTemplate: "$1$2$3")
        }
        if (result.contains("List<") || result.contains("Dictionary<")) && !result.contains("using System.Collections.Generic") {
            result = "using System.Collections.Generic;\n" + result
        }
        if result.contains("Console.") && !result.contains("using System;") && !result.contains("using System\n") {
            result = "using System;\n" + result
        }
        let controlPrefixes = ["if ", "if(", "while ", "while(", "for ", "for(", "foreach ", "foreach(", "switch ", "switch(", "catch ", "catch(", "else", "using ", "using(", "lock ", "lock(", "//", "/*", "*", "return ", "case ", "default"]
        var lines = result.components(separatedBy: "\n").map { raw -> String in
            let line = raw.trimmingCharacters(in: .whitespaces)
            let isControl = controlPrefixes.contains { line.hasPrefix($0) }
            let looksLikeStatement = line.hasPrefix("Console.") || line.contains(" = ") || (line.hasSuffix(")") && line.contains("."))
            if looksLikeStatement && !isControl && !line.hasSuffix(";") && !line.hasSuffix("{") && !line.hasSuffix("}") && !line.hasSuffix(",") && !line.isEmpty {
                return raw + ";"
            }
            return raw
        }
        result = lines.joined(separator: "\n")
        let stripped = stripStringsAndComments(result)
        let open = stripped.filter { $0 == "{" }.count
        let close = stripped.filter { $0 == "}" }.count
        if open > close {
            result += "\n" + String(repeating: "}\n", count: open - close)
        }
        return result
    }

    static func selfTests() -> [(name: String, passed: Bool, output: String)] {
        let cases: [(String, String, String)] = [
            ("Арифметика", "using System; class P{static void Main(){Console.WriteLine(2+3*4);}}", "14"),
            ("Массив и foreach", "using System; class P{static void Main(){var a=new int[]{1,2,3}; int s=0; foreach(var x in a){s+=x;} Console.WriteLine(s);}}", "6"),
            ("List и LINQ", "using System; using System.Collections.Generic; class P{static void Main(){var a=new List<int>{1,2,3,4}; Console.WriteLine(a.Where(x=>x%2==0).Sum());}}", "6"),
            ("Dictionary", "using System; using System.Collections.Generic; class P{static void Main(){var d=new Dictionary<string,int>(); d[\"hp\"]=100; Console.WriteLine(d[\"hp\"]);}}", "100"),
            ("Класс и наследование", "using System; class A{public int Hp{get;set;} public void Heal(){Hp+=10;}} class B:A{} class P{static void Main(){var b=new B{Hp=50}; b.Heal(); Console.WriteLine(b.Hp);}}", "60"),
            ("Switch и ternary", "using System; class P{static void Main(){int x=2; switch(x){case 2: Console.WriteLine(x>1?\"да\":\"нет\"); break; default: Console.WriteLine(\"нет\"); break;}}}", "да"),
            ("Try/catch", "using System; class P{static void Main(){try{throw new Exception(\"boom\");}catch{Console.WriteLine(\"поймал\");}}}", "поймал"),
            ("Queue и Stack", "using System; using System.Collections.Generic; class P{static void Main(){var q=new Queue<int>(); q.Enqueue(1); q.Enqueue(2); var s=new Stack<int>(); s.Push(3); s.Push(4); Console.WriteLine(q.Dequeue()+s.Pop());}}", "5"),
            ("StringBuilder", "using System; using System.Text; class P{static void Main(){var b=new StringBuilder(); b.Append(\"hp\"); b.Append(\"=100\"); Console.WriteLine(b.ToString());}}", "hp=100"),
            ("TryParse", "using System; class P{static void Main(){if(int.TryParse(\"42\", out var n)) Console.WriteLine(n+1);}}", "43"),
            ("Dictionary initializer", "using System; using System.Collections.Generic; class P{static void Main(){var d=new Dictionary<string,int>{{\"hp\",100},{\"mp\",50}}; Console.WriteLine(d[\"hp\"]+d[\"mp\"]);}}", "150"),
            ("Length и Count", "using System; using System.Collections.Generic; class P{static void Main(){int[] a={1,2,3}; var l=new List<int>{1,2,3,4}; Console.WriteLine(a.Length+l.Count);}}", "7"),
            ("double и format", "using System; class P{static void Main(){double x=1.5; int format=0; format=5; Console.WriteLine(x+format);}}", "6.5"),
            ("Присваивание сравнения", "using System; class P{static void Main(){bool ok=false; int x=2; ok=x==2; Console.WriteLine(ok);}}", "True"),
            ("this поле", "using System; class Player{public int Health; public Player(int health){this.Health=health;}} class P{static void Main(){var p=new Player(100); Console.WriteLine(p.Health);}}", "100"),
            ("Инициализатор поля", "using System; class Player{public int Health=100; public void Hit(){Health-=30;}} class P{static void Main(){var p=new Player(); p.Hit(); Console.WriteLine(p.Health);}}", "70"),
            ("Enum значения", "using System; enum Color{Red=5,Green,Blue} class P{static void Main(){Console.WriteLine((int)Color.Green);}}", "6"),
            ("Комментарии", "using System; class P{static void Main(){// } скобка в комментарии\nConsole.WriteLine(1); /* ; */ Console.WriteLine(2);}}", "1\n2"),
            ("WriteLine формат", "using System; class P{static void Main(){Console.WriteLine(\"hp={0} mp={1}\", 100, 50);}}", "hp=100 mp=50"),
            ("Target-typed new", "using System; using System.Collections.Generic; class P{static void Main(){List<int> xs=new(); xs.Add(7); Console.WriteLine(xs[0]);}}", "7"),
            ("Math.Sign", "using System; class P{static void Main(){Console.WriteLine(Math.Sign(-5)+Math.Sign(3));}}", "0"),
            ("List Sort строки", "using System; using System.Collections.Generic; class P{static void Main(){var xs=new List<string>{\"b\",\"a\"}; xs.Sort(); Console.WriteLine(xs[0]);}}", "a"),
            ("bool.Parse", "using System; class P{static void Main(){Console.WriteLine(bool.Parse(\"True\"));}}", "True"),
            ("Байткод VM", "using System; class P{static void Main(){int x=6; Console.WriteLine((x+4)*3-5);}}", "25"),
            ("VM сравнение", "using System; class P{static void Main(){int x=5; Console.WriteLine(x>3 && x<10);}}", "True"),
            ("VM логика", "using System; class P{static void Main(){bool a=true; bool b=false; Console.WriteLine(a && !b);}}", "True"),
            ("VM остаток", "using System; class P{static void Main(){Console.WriteLine(17%5);}}", "2"),
            ("VM приоритет", "using System; class P{static void Main(){Console.WriteLine(2+3*4);}}", "14"),
            ("Строки", "using System; class P{static void Main(){string s=\" SharpLab \"; Console.WriteLine(s.Trim().ToUpper());}}", "SHARPLAB"),
            ("ex.Message", "using System; class P{static void Main(){try{throw new Exception(\"boom\");}catch(Exception ex){Console.WriteLine(ex.Message);}}}", "boom"),
            ("Dictionary TryGetValue", "using System; using System.Collections.Generic; class P{static void Main(){var prices=new Dictionary<string,int>{{\"меч\",50}}; if(prices.TryGetValue(\"меч\", out var price)) Console.WriteLine(price); if(!prices.TryGetValue(\"щит\", out var missing)) Console.WriteLine(\"нет\");}}", "50\nнет"),
            ("TrimStart и TrimEnd", "using System; class P{static void Main(){string s=\"  SharpLab  \"; Console.WriteLine(s.TrimStart().TrimEnd());}}", "SharpLab"),
            ("int.MaxValue", "using System; class P{static void Main(){Console.WriteLine(int.MaxValue); Console.WriteLine(int.MinValue);}}", "2147483647\n-2147483648"),
            ("char и Convert", "using System; class P{static void Main(){Console.WriteLine(char.IsDigit('7')); Console.WriteLine(char.ToUpper('a')); Console.WriteLine(Convert.ToInt64(\"42\") + 1);}}", "True\nA\n43"),
            ("double.NaN и Infinity", "using System; class P{static void Main(){Console.WriteLine(double.NaN); Console.WriteLine(double.PositiveInfinity); Console.WriteLine(double.MaxValue > 0);}}", "NaN\nInfinity\nTrue"),
            ("string.Empty", "using System; class P{static void Main(){string s=string.Empty; Console.WriteLine(s.Length);}}", "0"),
            ("Целочисленное деление", "using System; class P{static void Main(){Console.WriteLine(5/2); Console.WriteLine(-5/2); Console.WriteLine(5%2);}}", "2\n-2\n1"),
            ("null сравнение", "using System; class Player{} class P{static void Main(){var p=new Player(); Console.WriteLine(p==null); Console.WriteLine(p!=null);}}", "False\nTrue"),
            ("Короткое замыкание интерпретатор", "using System; class P{static bool Boom(){Console.WriteLine(\"boom\"); return true;} static void Main(){Console.WriteLine(false && Boom()); Console.WriteLine(true || Boom()); Console.WriteLine(true ? 1 : Boom() ? 2 : 3);}}", "False\nTrue\n1"),
            ("Throw через метод", "using System; class P{static void Boom(){throw new Exception(\"x\");} static void Main(){try{Boom();}catch{Console.WriteLine(\"поймал\");}}}", "поймал"),
            ("Math.Round банковское", "using System; class P{static void Main(){Console.WriteLine(Math.Round(2.5)); Console.WriteLine(Math.Round(3.5)); Console.WriteLine(Convert.ToInt32(2.5));}}", "2\n4\n2"),
            ("Parse падает", "using System; class P{static void Main(){try{int.Parse(\"abc\");}catch{Console.WriteLine(\"FormatException\");}}}", "FormatException"),
            ("Vec3 учебный", "using System; class P{static void Main(){var a=new Vec3(3,4,0); var b=new Vec3(0,0,0); Console.WriteLine(a.Length); Console.WriteLine(Vec3.Distance(a,b)); var n=a.Normalized(); Console.WriteLine(n.x);}}", "5\n5\n0.6"),
            ("Math Exp Log", "using System; class P{static void Main(){Console.WriteLine(Math.Round(Math.Log(Math.Exp(2))));}}", "2"),
            ("Перегрузки по числу аргументов", "using System; class P{static int Plus(int a){return a+1;} static int Plus(int a,int b){return a+b;} static void Main(){Console.WriteLine(Plus(5)); Console.WriteLine(Plus(2,3));}}", "6\n5"),
            ("Перегрузки по типу", "using System; class P{static string Show(int x){return \"int\";} static string Show(string x){return \"string\";} static void Main(){Console.WriteLine(Show(5)); Console.WriteLine(Show(\"hi\"));}}", "int\nstring"),
            ("ref параметры", "using System; class P{static void Swap(ref int a, ref int b){int t=a; a=b; b=t;} static void Main(){int x=3; int y=7; Swap(ref x, ref y); Console.WriteLine(x); Console.WriteLine(y);}}", "7\n3"),
            ("out параметр", "using System; class P{static bool Half(int value, out int result){result=value/2; return value%2==0;} static void Main(){if(Half(10, out var half)) Console.WriteLine(half); Console.WriteLine(Half(7, out var odd)); Console.WriteLine(odd);}}", "5\nFalse\n3"),
            ("List параметр aliasing", "using System; using System.Collections.Generic; class P{static void AddLoot(List<string> items){items.Add(\"ключ\");} static void Main(){var loot=new List<string>{\"меч\"}; AddLoot(loot); Console.WriteLine(loot.Count); Console.WriteLine(loot[1]);}}", "2\nключ"),
            ("Dictionary параметр aliasing", "using System; using System.Collections.Generic; class P{static void SetPrice(Dictionary<string,int> prices){prices[\"меч\"]=50;} static void Main(){var prices=new Dictionary<string,int>(); SetPrice(prices); Console.WriteLine(prices[\"меч\"]);}}", "50"),
            ("params аргументы", "using System; class P{static int Sum(params int[] values){int s=0; foreach(var v in values){s+=v;} return s;} static void Main(){Console.WriteLine(Sum(1,2,3,4)); Console.WriteLine(Sum()); Console.WriteLine(Sum(new int[]{5,6}));}}", "10\n0\n11"),
            ("Необязательные параметры", "using System; class P{static string Greet(string name=\"Гасан\", int level=1){return name+\" \"+level;} static void Main(){Console.WriteLine(Greet()); Console.WriteLine(Greet(\"Шопи\")); Console.WriteLine(Greet(\"Шопи\",5));}}", "Гасан 1\nШопи 1\nШопи 5"),
            ("params строки", "using System; class P{static string JoinNames(string prefix, params string[] names){return prefix+names.Length;} static void Main(){Console.WriteLine(JoinNames(\"игроков: \",\"А\",\"Б\",\"В\"));}}", "игроков: 3"),
            ("DivideByZeroException", "using System; class P{static void Main(){try{int x=0; Console.WriteLine(10/x);}catch{Console.WriteLine(\"div\");}}}", "div"),
            ("double деление и остаток", "using System; class P{static void Main(){Console.WriteLine(5.0/0); Console.WriteLine(5.5%2);}}", "Infinity\n1.5"),
            ("Index и Key исключения", "using System; using System.Collections.Generic; class P{static void Main(){var xs=new List<int>{1}; try{Console.WriteLine(xs[10]);}catch{Console.WriteLine(\"index\");} var d=new Dictionary<string,int>(); try{Console.WriteLine(d[\"нет\"]);}catch{Console.WriteLine(\"key\");}}}", "index\nkey"),
            ("Stack Peek и HashSet", "using System; using System.Collections.Generic; class P{static void Main(){var s=new Stack<int>(); s.Push(1); s.Push(2); Console.WriteLine(s.Peek()); var set=new HashSet<int>(); Console.WriteLine(set.Add(7)); Console.WriteLine(set.Add(7)); Console.WriteLine(set.Count);}}", "2\nTrue\nFalse\n1"),
            ("Dictionary Add и Remove", "using System; using System.Collections.Generic; class P{static void Main(){var d=new Dictionary<string,int>(); d.Add(\"hp\",100); try{d.Add(\"hp\",50);}catch{Console.WriteLine(\"dup\");} Console.WriteLine(d.Remove(\"mp\")); Console.WriteLine(d[\"hp\"]);}}", "dup\nFalse\n100"),
            ("Math.Round цифры и bool.Parse", "using System; class P{static void Main(){Console.WriteLine(Math.Round(1.2345,2)); try{bool.Parse(\"abc\");}catch{Console.WriteLine(\"format\");} Console.Clear(); Console.WriteLine(\"ok\");}}", "1.23\nformat\nok"),
            ("Свойство с проверкой", "using System; class Player{private int health=50; public int Health{get=>health; set=>health=(int)Math.Clamp(value,0,100);}} class P{static void Main(){var p=new Player(); p.Health=999; Console.WriteLine(p.Health); p.Health=-50; Console.WriteLine(p.Health); p.Health+=30; Console.WriteLine(p.Health);}}", "100\n0\n30"),
            ("Свойство блок get set", "using System; class Player{private int health; public int Health{get{return health;} set{health=value<0?0:value;}}} class P{static void Main(){var p=new Player{Health=-5}; Console.WriteLine(p.Health); p.Health=42; Console.WriteLine(p.Health);}}", "0\n42"),
            ("Auto-property initializer", "using System; class Player{public int Health{get;set;}=100;} class P{static void Main(){var p=new Player(); Console.WriteLine(p.Health);}}", "100"),
            ("Expression-bodied метод и свойство", "using System; class Player{private int health=21; public int Health=>health; public int DoubleHealth()=>Health*2;} class P{static int Triple(int x)=>x*3; static void Main(){var p=new Player(); Console.WriteLine(p.DoubleHealth()); Console.WriteLine(Triple(7));}}", "42\n21"),
            ("Именованные аргументы", "using System; class P{static string Greet(string name=\"Гасан\", int level=1){return name+\" \"+level;} static int Move(int x,int y){return x*10+y;} static void Main(){Console.WriteLine(Greet(level:5)); Console.WriteLine(Move(y:2,x:1));}}", "Гасан 5\n12"),
            ("Именованный конструктор", "using System; class Player{public int Health; public Player(int health=100){Health=health;}} class P{static void Main(){var p=new Player(health:42); Console.WriteLine(p.Health);}}", "42"),
            ("Префикс и постфикс", "using System; class P{static void Main(){int x=5; Console.WriteLine(x++); Console.WriteLine(x); Console.WriteLine(++x); Console.WriteLine(x--); Console.WriteLine(--x);}}", "5\n6\n7\n7\n5"),
            ("Побитовые и сдвиги", "using System; class P{static void Main(){Console.WriteLine((1<<3)|2); Console.WriteLine(12&10); Console.WriteLine(12^10); Console.WriteLine(~0); Console.WriteLine(64>>2);}}", "10\n8\n6\n-1\n16"),
            ("?. и ??=", "using System; class Player{public int Health=100;} class P{static void Main(){Player p=null; Console.WriteLine(p?.Health ?? -1); p ??= new Player(); Console.WriteLine(p?.Health); string name=null; name ??= \"Гасан\"; Console.WriteLine(name);}}", "-1\n100\nГасан"),
            ("Array Sort Reverse IndexOf", "using System; class P{static void Main(){int[] a={3,1,2}; Array.Sort(a); Console.WriteLine(string.Join(\",\", a)); Array.Reverse(a); Console.WriteLine(a[0]); Console.WriteLine(Array.IndexOf(a, 2));}}", "1,2,3\n3\n1"),
            ("Catch по типу", "using System; class P{static void Main(){try{int x=1/0;}catch(FormatException){Console.WriteLine(\"формат\");}catch(DivideByZeroException ex){Console.WriteLine(\"деление: \"+ex.Message);}catch(Exception){Console.WriteLine(\"общая\");}}}", "деление: деление целого числа на ноль"),
            ("Rethrow сохраняет тип", "using System; class P{static void Boom(){try{int.Parse(\"abc\");}catch{throw;}} static void Main(){try{Boom();}catch(FormatException){Console.WriteLine(\"поймал формат\");}}}", "поймал формат"),
            ("LINQ цепочка", "using System; using System.Collections.Generic; using System.Linq; class P{static void Main(){var a=new List<int>{5,1,4,2,3}; var b=a.Where(x=>x>2).OrderBy(x=>x).ToList(); Console.WriteLine(string.Join(\",\", b)); Console.WriteLine(a.Skip(1).Take(2).Sum()); Console.WriteLine(a.FirstOrDefault(x=>x>10));}}", "3,4,5\n5\n"),
            ("Циклы без скобок", "using System; class P{static void Main(){int i=0; while(i<3) i++; Console.WriteLine(i); int s=0; for(int j=0;j<4;j++) s+=j; Console.WriteLine(s); foreach(var x in new int[]{1,2}) s+=x; Console.WriteLine(s);}}", "3\n6\n9"),
            ("Foreach словарь пара", "using System; using System.Collections.Generic; class P{static void Main(){var d=new Dictionary<string,int>{{\"a\",1},{\"b\",2}}; foreach(var pair in d){Console.WriteLine(pair.Key+\"=\"+pair.Value);}}}", "a=1\nb=2"),
            ("Литералы чисел", "using System; class P{static void Main(){Console.WriteLine(0x10); Console.WriteLine(0b1010); Console.WriteLine(1_000_000); Console.WriteLine(1.5e3); Console.WriteLine(100L+1); Console.WriteLine(2.5m*2);}}", "16\n10\n1000000\n1500\n101\n5"),
            ("Формат интерполяции", "using System; class P{static void Main(){double x=3.14159; Console.WriteLine($\"{x:F2}\"); Console.WriteLine($\"{0.5:P0}\"); Console.WriteLine($\"[{{}}]\"); Console.WriteLine(@\"C:\\temp\");}}", "3.14\n50%\n[{}]\nC:\\temp"),
            ("Static поле общее", "using System; class Counter{public static int Total=0; public Counter(){Total++;}} class P{static void Main(){var a=new Counter(); var b=new Counter(); Console.WriteLine(Counter.Total);}}", "2"),
            ("Struct копия по значению", "using System; struct Point{public int X; public Point(int x){X=x;}} class P{static void Move(Point p){p.X=99;} static void Main(){var a=new Point(1); var b=a; b.X=2; Move(a); Console.WriteLine(a.X); Console.WriteLine(b.X); Point c; c.X=3; Console.WriteLine(c.X);}}", "1\n2\n3"),
            ("Interface и is/as", "using System; interface IInteractable{void Interact();} class Door:IInteractable{public void Interact(){Console.WriteLine(\"дверь\");}} class P{static void Main(){object x=new Door(); Console.WriteLine(x is IInteractable); if(x is Door door) door.Interact(); var y=x as Door; Console.WriteLine(y != null); Console.WriteLine(x is not null);}}", "True\nдверь\nTrue\nTrue"),
            ("Base метод и конструктор", "using System; class Entity{public int Hp; public Entity(int hp){Hp=hp;} public virtual string Name(){return \"entity\";}} class Player:Entity{public Player():base(100){} public override string Name(){return base.Name()+\":player\";}} class P{static void Main(){var p=new Player(); Console.WriteLine(p.Hp); Console.WriteLine(p.Name());}}", "100\nentity:player"),
            ("Ranges и index from end", "using System; class P{static void Main(){int[] a={1,2,3,4,5}; Console.WriteLine(a[^1]); a[^1]=50; Console.WriteLine(a[4]); Console.WriteLine(string.Join(\",\", a[1..4])); Console.WriteLine(string.Join(\",\", a[..2])); Console.WriteLine(string.Join(\",\", a[3..])); string text=\"SharpLab\"; Console.WriteLine(text[^1]); Console.WriteLine(text[0..5]);}}", "5\n50\n2,3,4\n1,2\n4,50\nb\nSharp"),
            ("Видео: namespace и Write", "using System;\nnamespace Learn\n{\n    class Program\n    {\n        static void Main()\n        {\n            Console.Write(\"Привет!\");\n        }\n    }\n}", "Привет!")
        ]
        var results = cases.map { name, code, expected in
            let result = run(files: [SourcePayload(path: "Program.cs", text: code)], stdin: "")
            let output = result.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
            return (name, output == expected, output)
        }
        let noSemicolon = "using System;\nnamespace Learn { class Program { static void Main() { Console.Write(\"Привет!\") } } }"
        let noSemicolonDiagnostics = diagnostics(files: [SourcePayload(path: "Program.cs", text: noSemicolon)])
        let noSemicolonRun = run(files: [SourcePayload(path: "Program.cs", text: noSemicolon)], stdin: "")
        results.append(("Без ; — диагностика", noSemicolonDiagnostics.contains { $0.code == "LOCAL003" } && noSemicolonRun.exitCode != 0, noSemicolonDiagnostics.first?.message ?? "нет диагностики"))
        let badParens = "namespace Learn() { class Program() { static void Main() { } } }"
        let badParensDiagnostics = diagnostics(files: [SourcePayload(path: "Program.cs", text: badParens)])
        results.append(("namespace/class без ()", badParensDiagnostics.filter { $0.code == "LOCAL004" }.count == 2, "\(badParensDiagnostics.count) диагностик"))
        let consoleCode = "using System; class P{static void Main(){Console.}}"
        let consoleCursor = (consoleCode as NSString).range(of: "Console.").location + 8
        let consoleCompletions = completions(files: [SourcePayload(path: "Program.cs", text: consoleCode)], currentPath: "Program.cs", text: consoleCode, cursor: consoleCursor)
        let writeLine = consoleCompletions.first { $0.displayText == "WriteLine" }
        results.append(("Console. подсказки", consoleCompletions.contains { $0.displayText == "Write" } && writeLine?.insertText == "WriteLine()" && writeLine?.kind == "method", consoleCompletions.prefix(4).map { $0.displayText }.joined(separator: ", ")))
        let classCode = "class Player { public int Health { get; set; } public void Heal(int amount) { Health += amount; } } class P{static void Main(){var player = new Player(); player.}}"
        let playerCursor = (classCode as NSString).range(of: "player.", options: .backwards).location + 7
        let playerCompletions = completions(files: [SourcePayload(path: "Program.cs", text: classCode)], currentPath: "Program.cs", text: classCode, cursor: playerCursor)
        results.append(("Объект: поля и методы", playerCompletions.contains { $0.displayText == "Health" && $0.insertText == "Health" } && playerCompletions.contains { $0.displayText == "Heal" && $0.insertText == "Heal()" }, playerCompletions.prefix(4).map { $0.displayText }.joined(separator: ", ")))
        let signatureCode = "using System; class P{static void Main(){Console.WriteLine(}}"
        let signatureCursor = (signatureCode as NSString).range(of: "WriteLine(").location + 10
        let signature = signatureHelp(files: [SourcePayload(path: "Program.cs", text: signatureCode)], text: signatureCode, cursor: signatureCursor) ?? ""
        results.append(("Signature help", signature.contains("WriteLine"), signature))
        let tricky = "using System;\nclass P {\n    static void Main() {\n        bool alive = true;\n        if (alive = true) { }\n        /* Console.WriteLine(1) без ; и скобка } */\n        string s = \"namespace Learn()\";\n        Console.WriteLine(s);\n        try { throw new Exception(\"x\"); } catch { }\n        return;\n        Console.WriteLine(\"никогда\");\n    }\n}"
        let trickyDiagnostics = diagnostics(files: [SourcePayload(path: "Program.cs", text: tricky)])
        let trickyCodes = Set(trickyDiagnostics.compactMap { $0.code })
        results.append(("Диагностики LOCAL006-008", trickyCodes.contains("LOCAL006") && trickyCodes.contains("LOCAL007") && trickyCodes.contains("LOCAL008") && !trickyCodes.contains("LOCAL003") && !trickyCodes.contains("LOCAL004") && !trickyCodes.contains("LOCAL001"), trickyCodes.sorted().joined(separator: ", ")))
        let commentOnly = "using System; class P{static void Main(){// Console.Write(\"Привет!\") без точки с запятой\nConsole.WriteLine(\"ок\");}}"
        let commentDiagnostics = diagnostics(files: [SourcePayload(path: "Program.cs", text: commentOnly)])
        let semicolonIf = "using System;\nclass P {\n    static void Main() {\n        int health = 0;\n        if (health <= 0);\n        {\n            Console.WriteLine(\"конец\");\n        }\n        int x = 10 / 0;\n        Console.WriteLine(x);\n    }\n}"
        let semicolonDiagnostics = diagnostics(files: [SourcePayload(path: "Program.cs", text: semicolonIf)])
        let semicolonCodes = Set(semicolonDiagnostics.compactMap { $0.code })
        results.append(("Environment локально", run(files: [SourcePayload(path: "Program.cs", text: "using System; class P{static void Main(){Console.WriteLine(Environment.MachineName + Environment.NewLine + (Environment.ProcessorCount > 0));}}")], stdin: "").stdout.contains("iPhone"), "MachineName/NewLine/ProcessorCount"))
        results.append(("Диагностики LOCAL009-010", semicolonCodes.contains("LOCAL009") && semicolonCodes.contains("LOCAL010"), semicolonCodes.sorted().joined(separator: ", ")))
        results.append(("Комментарий не ошибка", !commentDiagnostics.contains { $0.severity == "Error" }, "\(commentDiagnostics.count) диагностик"))
        let renamed = rename(files: [SourcePayload(path: "Program.cs", text: "class Player { } // Player в комментарии\nclass P { static void Main() { var p = new Player(); Console.WriteLine(\"Player\"); } }")], oldName: "Player", newName: "Hero").first?.text ?? ""
        let fixed = quickFix(text: "using System;\nclass P\n{\n    static void Main()\n    {\n        int x = 1;\n        if (x.ToString().Contains(\"1\"))\n        {\n            Console.WriteLine(x)\n        }\n    }\n}")
        results.append(("QuickFix не ставит ; после if", fixed.contains("if (x.ToString().Contains(\"1\"))\n") && !fixed.contains("Contains(\"1\"));") && fixed.contains("Console.WriteLine(x);"), fixed))
        results.append(("Rename не трогает строки", renamed.contains("class Hero") && renamed.contains("new Hero()") && renamed.contains("\"Player\"") && renamed.contains("// Player"), renamed))
        let missingInterface = diagnostics(files: [SourcePayload(path: "Program.cs", text: "interface IInteractable{void Interact();} class Door:IInteractable{} class P{static void Main(){}}")])
        results.append(("Interface LOCAL013", missingInterface.contains { $0.code == "LOCAL013" }, missingInterface.map { $0.message }.joined(separator: "; ")))
        let tupleRun = run(files: [SourcePayload(path: "Program.cs", text: "using System; class P{static void Main(){(int x, string y) pair=(1,\"a\"); Console.WriteLine(pair.x);}}")], stdin: "")
        results.append(("Tuple честно unsupported", tupleRun.exitCode != 0 && tupleRun.stderr.contains("tuple"), tupleRun.stderr))
        let typeMismatch = diagnostics(files: [SourcePayload(path: "Program.cs", text: "class P{static void Main(){int hp=\"сто\"; double ok=5;}}")])
        results.append(("Тип LOCAL014", typeMismatch.filter { $0.code == "LOCAL014" }.count == 1, typeMismatch.map { $0.message }.joined(separator: "; ")))
        let shortCircuit = run(files: [SourcePayload(path: "Program.cs", text: "using System; class P{static void Main(){int x=0; Console.WriteLine(x != 0 && 10 / x > 1); Console.WriteLine(x == 0 || 10 / x > 1);}}")], stdin: "")
        results.append(("VM короткое замыкание", shortCircuit.stdout == "False\nTrue\n" && shortCircuit.exitCode == 0, shortCircuit.stdout))
        let unsupported = run(files: [SourcePayload(path: "Program.cs", text: "using System; class P{static void Main(){#if DEBUG\nConsole.WriteLine(1);\n#endif\n}}")], stdin: "")
        results.append(("Неподдерживаемое не запускается локально", unsupported.exitCode != 0 && unsupported.stdout.isEmpty && unsupported.diagnostics.contains { $0.code == "LOCAL011" }, unsupported.stderr))
        let unknownDiagnostics = diagnostics(files: [SourcePayload(path: "Program.cs", text: "using System; class P{static void Main(){Consol.WriteLine(1);}}")])
        results.append(("Неизвестное имя LOCAL012", unknownDiagnostics.contains { $0.code == "LOCAL012" && $0.message.contains("Console") }, unknownDiagnostics.map { $0.message }.joined(separator: "; ")))
        return results
    }

    private static var stopRequested = false
    private static let stopLock = NSLock()
    static func requestStop() {
        stopLock.lock(); stopRequested = true; stopLock.unlock()
    }
    static var isStopRequested: Bool {
        stopLock.lock(); defer { stopLock.unlock() }; return stopRequested
    }
    private static func resetStop() {
        stopLock.lock(); stopRequested = false; stopLock.unlock()
    }

    static func run(files: [SourcePayload], stdin: String, onOutput: ((String) -> Void)? = nil) -> RunResult {
        resetStop()
        let localDiagnostics = diagnostics(files: files)
        let blocking = localDiagnostics.filter { $0.severity == "Error" && ["LOCAL001", "LOCAL003", "LOCAL004", "LOCAL010", "LOCAL012", "LOCAL013", "LOCAL014"].contains($0.code ?? "") }
        if !blocking.isEmpty {
            let message = blocking.map { "\($0.path):\($0.line) — \($0.message)" }.joined(separator: "\n")
            return RunResult(stdout: "", stderr: "Локальная компиляция остановлена, исправь ошибки:\n" + message, exitCode: 1, milliseconds: 0, diagnostics: localDiagnostics)
        }
        if let reason = unsupportedLocalReason(files: files) {
            return RunResult(stdout: "", stderr: "Не запущено: этот фрагмент на телефоне исполнить нельзя (\(reason)).", exitCode: 1, milliseconds: 0, diagnostics: localDiagnostics)
        }
        let started = Date()
        let interpreter = LocalInterpreter(files: files, stdin: stdin)
        interpreter.onOutput = onOutput
        let output = interpreter.runMain()
        let milliseconds = Int(Date().timeIntervalSince(started) * 1000)
        return RunResult(stdout: output.stdout, stderr: output.stderr, exitCode: output.exitCode, milliseconds: milliseconds, diagnostics: diagnostics(files: files))
    }

    static func symbols(files: [SourcePayload]) -> [String] {
        var result: [String] = []
        let patterns = [
            #"\b(?:class|struct|interface|enum)\s+([A-Za-z_][A-Za-z0-9_]*)"#,
            #"\b(?:public|private|protected|internal|static|\s)+\s*(?:void|int|double|float|bool|string|char|var|[A-Z][A-Za-z0-9_<>]*)\s+([A-Za-z_][A-Za-z0-9_]*)\s*\("#,
            #"\b(?:int|double|float|bool|string|char|var)\s+([A-Za-z_][A-Za-z0-9_]*)\b"#
        ]
        for file in files {
            for pattern in patterns {
                guard let regex = try? NSRegularExpression(pattern: pattern) else { continue }
                let range = NSRange(file.text.startIndex..., in: file.text)
                for match in regex.matches(in: file.text, range: range) where match.numberOfRanges > 1 {
                    if let range = Range(match.range(at: 1), in: file.text) {
                        result.append(String(file.text[range]))
                    }
                }
            }
        }
        return result
    }

    private static var classCacheKey = ""
    private static var classCacheValue: [String: LocalClass] = [:]
    private static let classCacheLock = NSLock()

    static func parseClasses(_ files: [SourcePayload]) -> [String: LocalClass] {
        let key = files.map { $0.path + "\0" + $0.text }.joined(separator: "\0")
        classCacheLock.lock()
        if key == classCacheKey {
            let cached = classCacheValue
            classCacheLock.unlock()
            return cached
        }
        classCacheLock.unlock()
        let parsed = parseClassesUncached(files)
        classCacheLock.lock()
        classCacheKey = key
        classCacheValue = parsed
        classCacheLock.unlock()
        return parsed
    }

    private static func parseClassesUncached(_ files: [SourcePayload]) -> [String: LocalClass] {
        var classes: [String: LocalClass] = [:]
        for file in files {
            guard let regex = try? NSRegularExpression(pattern: #"\benum\s+([A-Za-z_][A-Za-z0-9_]*)\s*\{([^}]*)\}"#) else { continue }
            for match in regex.matches(in: file.text, range: NSRange(file.text.startIndex..., in: file.text)) {
                guard let nameRange = Range(match.range(at: 1), in: file.text),
                      let bodyRange = Range(match.range(at: 2), in: file.text) else { continue }
                var enumClass = LocalClass(name: String(file.text[nameRange]))
                var nextValue = 0
                for member in String(file.text[bodyRange]).split(separator: ",") {
                    let parts = member.split(separator: "=")
                    let name = parts.first?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                    if name.isEmpty { continue }
                    if parts.count > 1, let explicit = Int(parts[1].trimmingCharacters(in: .whitespacesAndNewlines)) {
                        nextValue = explicit
                    }
                    enumClass.fields[name] = "int"
                    enumClass.fieldInitializers[name] = String(nextValue)
                    nextValue += 1
                }
                classes[enumClass.name] = enumClass
            }
        }
        var declaredKinds: [String: String] = [:]
        for file in files {
            if let kindRegex = try? NSRegularExpression(pattern: #"\b(class|struct|interface)\s+([A-Za-z_][A-Za-z0-9_]*)"#) {
                for match in kindRegex.matches(in: file.text, range: NSRange(file.text.startIndex..., in: file.text)) {
                    if let kindRange = Range(match.range(at: 1), in: file.text),
                       let nameRange = Range(match.range(at: 2), in: file.text) {
                        declaredKinds[String(file.text[nameRange])] = String(file.text[kindRange])
                    }
                }
            }
        }
        for file in files {
            let text = file.text
            guard let regex = try? NSRegularExpression(pattern: #"\b(class|struct|interface)\s+([A-Za-z_][A-Za-z0-9_]*)(?:\s*:\s*([A-Za-z_][A-Za-z0-9_]*(?:\s*,\s*[A-Za-z_][A-Za-z0-9_]*)*))?"#) else { continue }
            let range = NSRange(text.startIndex..., in: text)
            for match in regex.matches(in: text, range: range) {
                guard let kindRange = Range(match.range(at: 1), in: text),
                      let nameRange = Range(match.range(at: 2), in: text),
                      let brace = text[Range(match.range, in: text)!.upperBound...].firstIndex(of: "{"),
                      let body = balancedBody(in: text, openingBrace: brace) else { continue }
                let name = String(text[nameRange])
                var localClass = LocalClass(name: name)
                localClass.kind = String(text[kindRange])
                if match.numberOfRanges > 3, let baseRange = Range(match.range(at: 3), in: text) {
                    let bases = String(text[baseRange]).split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
                    for base in bases {
                        if declaredKinds[base] == "interface" || localClass.kind == "interface" {
                            localClass.interfaceNames.append(base)
                        } else if localClass.baseName == nil {
                            localClass.baseName = base
                        } else {
                            localClass.interfaceNames.append(base)
                        }
                    }
                }
                if localClass.kind == "interface" {
                    if let signatureRegex = try? NSRegularExpression(pattern: #"(?:^|[;{}])\s*(?:public\s+)?[A-Za-z_][A-Za-z0-9_<>\[\]]*\s+([A-Za-z_][A-Za-z0-9_]*)\s*\([^)]*\)\s*;"#) {
                        for signature in signatureRegex.matches(in: body, range: NSRange(body.startIndex..., in: body)) {
                            if let methodRange = Range(signature.range(at: 1), in: body) {
                                localClass.interfaceMethods.append(String(body[methodRange]))
                            }
                        }
                    }
                }
                localClass.fields = parseFields(body)
                localClass.fieldInitializers = parseFieldInitializers(body)
                for method in parseMethods(body, className: name) {
                    if localClass.methods[method.name] == nil {
                        localClass.methods[method.name] = method
                    }
                    localClass.overloads[method.name, default: []].append(method)
                }
                localClass.staticFields = parseStaticFields(body)
                localClass.properties = parseProperties(body)
                for (name, property) in localClass.properties where localClass.fields[name] == nil {
                    localClass.fields[name] = property.type
                }
                classes[name] = localClass
            }
        }
        return classes
    }

    static func parseMethods(_ text: String, className: String?) -> [LocalMethod] {
        var result: [LocalMethod] = []
        guard let regex = try? NSRegularExpression(pattern: #"\b([A-Za-z_][A-Za-z0-9_]*)\s*\(([^()]*)\)(?:\s*:\s*(?:base|this)\s*\(([^()]*)\))?\s*\{"#) else { return result }
        let range = NSRange(text.startIndex..., in: text)
        let blocked: Set<String> = ["if", "while", "for", "foreach", "switch", "catch", "using", "lock", "base", "this"]
        for match in regex.matches(in: text, range: range) {
            guard let nameRange = Range(match.range(at: 1), in: text),
                  let paramsRange = Range(match.range(at: 2), in: text),
                  let fullRange = Range(match.range, in: text) else { continue }
            let name = String(text[nameRange])
            if blocked.contains(name) { continue }
            let brace = text.index(before: fullRange.upperBound)
            guard let body = balancedBody(in: text, openingBrace: brace) else { continue }
            let rawParams = splitTopLevelParameters(String(text[paramsRange]))
            let declarations = rawParams.map { part -> String in
                String(part.split(separator: "=", maxSplits: 1).first ?? "")
                    .trimmingCharacters(in: .whitespaces)
            }
            let params = declarations.map { part in
                part.split(separator: " ").last.map(String.init) ?? ""
            }.filter { !$0.isEmpty }
            let paramTypes = declarations.map { part -> String in
                let pieces = part.split(separator: " ").map(String.init)
                let cleaned = pieces.filter { !["ref", "out", "in", "params"].contains($0) }
                return cleaned.count > 1 ? cleaned[cleaned.count - 2] : "var"
            }
            let paramKinds = declarations.map { part -> String in
                let pieces = part.split(separator: " ").map(String.init)
                return pieces.first(where: { ["ref", "out", "in", "params"].contains($0) }) ?? ""
            }
            let paramDefaults = rawParams.map { part -> String in
                let pieces = part.split(separator: "=", maxSplits: 1)
                return pieces.count > 1 ? String(pieces[1]).trimmingCharacters(in: .whitespaces) : ""
            }
            var method = LocalMethod(name: name, className: className, parameters: params, parameterTypes: paramTypes, parameterKinds: paramKinds, parameterDefaults: paramDefaults, body: body)
            if match.numberOfRanges > 3, let baseRange = Range(match.range(at: 3), in: text) {
                method.baseInitializer = String(text[baseRange])
            }
            result.append(method)
        }
        // Expression-bodied methods: int Double(int x) => x * 2;
        if let exprRegex = try? NSRegularExpression(pattern: #"(?:public|private|protected|internal|static|virtual|override|\s)+[A-Za-z_][A-Za-z0-9_<>\[\]]*\s+([A-Za-z_][A-Za-z0-9_]*)\s*\(([^()]*)\)\s*=>\s*([^;]+);"#) {
            for match in exprRegex.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
                guard let nameRange = Range(match.range(at: 1), in: text),
                      let paramsRange = Range(match.range(at: 2), in: text),
                      let exprRange = Range(match.range(at: 3), in: text) else { continue }
                let name = String(text[nameRange])
                if blocked.contains(name) || result.contains(where: { $0.name == name }) { continue }
                let rawParams = splitTopLevelParameters(String(text[paramsRange]))
                let declarations = rawParams.map { String($0.split(separator: "=", maxSplits: 1).first ?? "").trimmingCharacters(in: .whitespaces) }
                let params = declarations.map { $0.split(separator: " ").last.map(String.init) ?? "" }.filter { !$0.isEmpty }
                let types = declarations.map { part -> String in
                    let pieces = part.split(separator: " ").map(String.init).filter { !["ref", "out", "in", "params"].contains($0) }
                    return pieces.count > 1 ? pieces[pieces.count - 2] : "var"
                }
                let kinds = declarations.map { part -> String in
                    part.split(separator: " ").map(String.init).first(where: { ["ref", "out", "in", "params"].contains($0) }) ?? ""
                }
                let defaults = rawParams.map { part -> String in
                    let pieces = part.split(separator: "=", maxSplits: 1)
                    return pieces.count > 1 ? String(pieces[1]).trimmingCharacters(in: .whitespaces) : ""
                }
                result.append(LocalMethod(name: name, className: className, parameters: params, parameterTypes: types, parameterKinds: kinds, parameterDefaults: defaults, body: "return " + String(text[exprRange]).trimmingCharacters(in: .whitespaces) + ";"))
            }
        }
        return result
    }

    private static func parseProperties(_ body: String) -> [String: LocalProperty] {
        var result: [String: LocalProperty] = [:]
        // Custom accessors and auto-properties: Type Name { ... }
        if let regex = try? NSRegularExpression(pattern: #"(?:public|private|protected|internal)?\s*(int|double|float|bool|string|char|long)\s+([A-Za-z_][A-Za-z0-9_]*)\s*\{"#) {
            for match in regex.matches(in: body, range: NSRange(body.startIndex..., in: body)) {
                guard let typeRange = Range(match.range(at: 1), in: body),
                      let nameRange = Range(match.range(at: 2), in: body),
                      let fullRange = Range(match.range, in: body) else { continue }
                let brace = body.index(before: fullRange.upperBound)
                guard let inner = balancedBody(in: body, openingBrace: brace) else { continue }
                if !inner.contains("get") && !inner.contains("set") { continue }
                var property = LocalProperty(type: String(body[typeRange]))
                if let getExpr = inner.range(of: #"get\s*=>\s*([^;]+);"#, options: .regularExpression) {
                    let text = String(inner[getExpr])
                    property.getter = "return " + text.replacingOccurrences(of: #"^get\s*=>\s*"#, with: "", options: .regularExpression)
                } else if let getRange = inner.range(of: #"get\s*\{"#, options: .regularExpression),
                          let getBody = balancedBody(in: inner, openingBrace: inner.index(before: getRange.upperBound)) {
                    property.getter = getBody
                }
                if let setExpr = inner.range(of: #"set\s*=>\s*([^;]+);"#, options: .regularExpression) {
                    let text = String(inner[setExpr])
                    property.setter = text.replacingOccurrences(of: #"^set\s*=>\s*"#, with: "", options: .regularExpression)
                } else if let setRange = inner.range(of: #"set\s*\{"#, options: .regularExpression),
                          let setBody = balancedBody(in: inner, openingBrace: inner.index(before: setRange.upperBound)) {
                    property.setter = setBody
                }
                result[String(body[nameRange])] = property
            }
        }
        // Expression-bodied read-only property: public int Health => health;
        if let regex = try? NSRegularExpression(pattern: #"(?:public|private|protected|internal)\s+(int|double|float|bool|string|char|long)\s+([A-Za-z_][A-Za-z0-9_]*)\s*=>\s*([^;]+);"#) {
            for match in regex.matches(in: body, range: NSRange(body.startIndex..., in: body)) {
                guard let typeRange = Range(match.range(at: 1), in: body),
                      let nameRange = Range(match.range(at: 2), in: body),
                      let exprRange = Range(match.range(at: 3), in: body) else { continue }
                result[String(body[nameRange])] = LocalProperty(type: String(body[typeRange]), getter: "return " + String(body[exprRange]).trimmingCharacters(in: .whitespaces) + ";")
            }
        }
        return result
    }

    private static func splitTopLevelParameters(_ text: String) -> [String] {
        var result: [String] = []
        var current = ""
        var depth = 0
        var inString = false
        var escaped = false
        for char in text {
            if escaped {
                current.append(char)
                escaped = false
                continue
            }
            if char == "\\" && inString {
                current.append(char)
                escaped = true
                continue
            }
            if char == "\"" { inString.toggle() }
            if !inString {
                if char == "<" || char == "(" || char == "[" || char == "{" { depth += 1 }
                if char == ">" || char == ")" || char == "]" || char == "}" { depth = max(0, depth - 1) }
                if char == "," && depth == 0 {
                    let part = current.trimmingCharacters(in: .whitespaces)
                    if !part.isEmpty { result.append(part) }
                    current = ""
                    continue
                }
            }
            current.append(char)
        }
        let part = current.trimmingCharacters(in: .whitespaces)
        if !part.isEmpty { result.append(part) }
        return result
    }

    static func balancedBody(in text: String, openingBrace: String.Index) -> String? {
        var depth = 0
        var index = openingBrace
        var inString = false
        var escaped = false
        while index < text.endIndex {
            let char = text[index]
            if escaped {
                escaped = false
            } else if char == "\\" && inString {
                escaped = true
            } else if char == "\"" {
                inString.toggle()
            } else if !inString && char == "{" {
                depth += 1
            } else if !inString && char == "}" {
                depth -= 1
                if depth == 0 {
                    let start = text.index(after: openingBrace)
                    return String(text[start..<index])
                }
            }
            index = text.index(after: index)
        }
        return nil
    }

    private static func parseFields(_ body: String) -> [String: String] {
        var fields: [String: String] = [:]
        guard let regex = try? NSRegularExpression(pattern: #"\b(?:public|private|protected|internal)?\s*(int|double|float|bool|string|char)\s+([A-Za-z_][A-Za-z0-9_]*)\s*(?:\{[^}]*\}|;|=)"#) else { return fields }
        let range = NSRange(body.startIndex..., in: body)
        for match in regex.matches(in: body, range: range) {
            if let typeRange = Range(match.range(at: 1), in: body),
               let nameRange = Range(match.range(at: 2), in: body) {
                fields[String(body[nameRange])] = String(body[typeRange])
            }
        }
        return fields
    }

    private static func parseStaticFields(_ body: String) -> [String: String] {
        var fields: [String: String] = [:]
        guard let regex = try? NSRegularExpression(pattern: #"\bstatic\s+(?:readonly\s+)?(int|double|float|bool|string|char|long)\s+([A-Za-z_][A-Za-z0-9_]*)"#) else { return fields }
        for match in regex.matches(in: body, range: NSRange(body.startIndex..., in: body)) {
            if let typeRange = Range(match.range(at: 1), in: body),
               let nameRange = Range(match.range(at: 2), in: body) {
                fields[String(body[nameRange])] = String(body[typeRange])
            }
        }
        return fields
    }

    private static func parseFieldInitializers(_ body: String) -> [String: String] {
        var result: [String: String] = [:]
        guard let regex = try? NSRegularExpression(pattern: #"\b(?:public|private|protected|internal)\s+(?:static\s+|readonly\s+)?(int|double|float|bool|string|char)\s+([A-Za-z_][A-Za-z0-9_]*)\s*(?:\{[^}]*\})?\s*=\s*([^;]+);"#) else { return result }
        for match in regex.matches(in: body, range: NSRange(body.startIndex..., in: body)) {
            if let nameRange = Range(match.range(at: 2), in: body),
               let valueRange = Range(match.range(at: 3), in: body) {
                result[String(body[nameRange])] = String(body[valueRange]).trimmingCharacters(in: .whitespaces)
            }
        }
        return result
    }

    private static func inferType(owner: String, in prefix: String) -> String? {
        let escaped = NSRegularExpression.escapedPattern(for: owner)
        let patterns = [
            "var\\s+" + escaped + "\\s*=\\s*new\\s+([A-Za-z_][A-Za-z0-9_]*(?:<[^;]+>)?)",
            "var\\s+" + escaped + "\\s*=\\s*Console\\.ReadLine",
            "var\\s+" + escaped + "\\s*=\\s*\"",
            "([A-Za-z_][A-Za-z0-9_]*(?:<[^;{}()]+>)?(?:\\[\\])?)\\s+" + escaped + "\\s*(?==|;|,|\\))",
            "string\\s+" + escaped + "\\b"
        ]
        for (index, pattern) in patterns.enumerated() {
            guard let regex = try? NSRegularExpression(pattern: pattern),
                  let match = regex.firstMatch(in: prefix, range: NSRange(prefix.startIndex..., in: prefix)) else { continue }
            if index == 1 || index == 2 || index == 4 { return "string" }
            if match.numberOfRanges > 1, let range = Range(match.range(at: 1), in: prefix) {
                let type = String(prefix[range])
                if type != "var" { return type }
            }
        }
        return nil
    }

    private static func wordAt(text: String, cursor: Int) -> String {
        let ns = text as NSString
        let safe = max(0, min(cursor, ns.length))
        var start = safe
        var end = safe
        while start > 0 {
            let char = ns.substring(with: NSRange(location: start - 1, length: 1))
            if char.range(of: "[A-Za-z0-9_]", options: .regularExpression) == nil { break }
            start -= 1
        }
        while end < ns.length {
            let char = ns.substring(with: NSRange(location: end, length: 1))
            if char.range(of: "[A-Za-z0-9_]", options: .regularExpression) == nil { break }
            end += 1
        }
        return ns.substring(with: NSRange(location: start, length: end - start))
    }

    // Blank out strings, char literals and comments while preserving every
    // offset and newline, so diagnostics/completions never react to code
    // that is only mentioned inside a string or a comment.
    private static func stripStringsAndComments(_ text: String) -> String {
        let chars = Array(text)
        var result: [Character] = []
        result.reserveCapacity(chars.count)
        var index = 0
        func blank(_ char: Character) -> Character { char == "\n" ? "\n" : " " }
        while index < chars.count {
            let char = chars[index]
            let next: Character? = index + 1 < chars.count ? chars[index + 1] : nil
            if char == "/" && next == "/" {
                while index < chars.count && chars[index] != "\n" {
                    result.append(" ")
                    index += 1
                }
            } else if char == "/" && next == "*" {
                result.append(" ")
                result.append(" ")
                index += 2
                while index < chars.count {
                    if chars[index] == "*" && index + 1 < chars.count && chars[index + 1] == "/" {
                        result.append(" ")
                        result.append(" ")
                        index += 2
                        break
                    }
                    result.append(blank(chars[index]))
                    index += 1
                }
            } else if char == "\"" || char == "'" {
                let quote = char
                // Interpolated strings keep their {expressions} visible to
                // analysis; only the literal text is blanked.
                let interpolated = quote == "\"" && result.last == "$"
                result.append(" ")
                index += 1
                var braceDepth = 0
                while index < chars.count {
                    let current = chars[index]
                    if current == "\\" && braceDepth == 0 {
                        result.append(" ")
                        if index + 1 < chars.count { result.append(blank(chars[index + 1])); index += 1 }
                        index += 1
                        continue
                    }
                    if interpolated && current == "{" && braceDepth == 0 {
                        // {{ is an escaped brace in interpolated strings.
                        if index + 1 < chars.count && chars[index + 1] == "{" {
                            result.append(" ")
                            result.append(" ")
                            index += 2
                            continue
                        }
                        braceDepth = 1
                        result.append(" ")
                        index += 1
                        continue
                    }
                    if interpolated && braceDepth > 0 {
                        if current == "{" { braceDepth += 1 }
                        if current == "}" {
                            braceDepth -= 1
                            result.append(braceDepth == 0 ? " " : current)
                            index += 1
                            continue
                        }
                        result.append(current)
                        index += 1
                        continue
                    }
                    result.append(blank(current))
                    index += 1
                    if current == quote || current == "\n" { break }
                }
            } else {
                result.append(char)
                index += 1
            }
        }
        return String(result)
    }
}

final class LocalInterpreter {
    private let files: [SourcePayload]
    private var inputLines: [String]
    private var output = ""
    var onOutput: ((String) -> Void)?
    private var error = ""
    private var steps = 0
    private var callDepth = 0
    private var pendingThrown: String?
    private var sleepBudgetMs = 2000
    private let startedAt = Date()
    private let classes: [String: LocalClass]
    private let methods: [String: [LocalMethod]]
    private var staticStorage: [String: [String: LocalValue]] = [:]
    private var collectionAliases: [String: Set<String>] = [:]
    private var collectionKinds: [String: String] = [:]
    private var propertyDepth = 0
    fileprivate func throwLocal(_ message: String) { if pendingThrown == nil { pendingThrown = message } }

    init(files: [SourcePayload], stdin: String) {
        let files = files.map { SourcePayload(path: $0.path, text: LocalInterpreter.stripComments($0.text)) }
        self.files = files
        self.inputLines = stdin.components(separatedBy: "\n")
        self.classes = LocalCSharp.parseClasses(files)
        var allMethods: [String: [LocalMethod]] = [:]
        for file in files {
            for method in LocalCSharp.parseMethods(file.text, className: nil) {
                allMethods[method.name, default: []].append(method)
            }
        }
        self.methods = allMethods
    }

    static func stripComments(_ text: String) -> String {
        var result = ""
        let chars = Array(text)
        var index = 0
        var inString = false
        var escaped = false
        while index < chars.count {
            let char = chars[index]
            if escaped { result.append(char); escaped = false; index += 1; continue }
            if char == "\\" && inString { result.append(char); escaped = true; index += 1; continue }
            if char == "\"" { inString.toggle(); result.append(char); index += 1; continue }
            if !inString && char == "/" && index + 1 < chars.count && chars[index + 1] == "/" {
                while index < chars.count && chars[index] != "\n" { index += 1 }
                continue
            }
            if !inString && char == "/" && index + 1 < chars.count && chars[index + 1] == "*" {
                index += 2
                while index + 1 < chars.count && !(chars[index] == "*" && chars[index + 1] == "/") {
                    if chars[index] == "\n" { result.append("\n") }
                    index += 1
                }
                index += 2
                continue
            }
            result.append(char)
            index += 1
        }
        return result
    }

    func runMain() -> (stdout: String, stderr: String, exitCode: Int) {
        guard let main = methods["Main"]?.first(where: { $0.parameters.isEmpty }) ?? methods["Main"]?.first else {
            // Top-level statements fallback: run the first file without using/class wrappers.
            if let first = files.first {
                var env: [String: LocalValue] = [:]
                let flow = execute(body: first.text, env: &env, thisObject: nil)
                if case .thrown(let message) = flow, error.isEmpty { error = message }
                return (output, error, error.isEmpty ? 0 : 1)
            }
            return ("", "Не найден метод Main", 1)
        }
        var env: [String: LocalValue] = [:]
        let flow = execute(body: main.body, env: &env, thisObject: nil)
        if case .thrown(let message) = flow, error.isEmpty { error = message }
        return (output, error, error.isEmpty ? 0 : 1)
    }

    private enum Flow { case normal, breakLoop, continueLoop, returned(LocalValue), thrown(String) }

    private func execute(body: String, env: inout [String: LocalValue], thisObject: LocalObject?) -> Flow {
        var parser = StatementParser(text: body)
        while let statement = parser.next() {
            steps += 1
            if LocalCSharp.isStopRequested {
                error = "Остановлено пользователем"
                return .returned(.null)
            }
            if steps > 200_000 {
                error = "Локальный запуск остановлен: слишком много шагов"
                return .returned(.null)
            }
            if steps % 1000 == 0 && Date().timeIntervalSince(startedAt) > 5 {
                error = "Локальный запуск остановлен: дольше 5 секунд"
                return .returned(.null)
            }
            let flow = execute(statement: statement, env: &env, thisObject: thisObject)
            if let pendingThrown {
                self.pendingThrown = nil
                return .thrown(pendingThrown)
            }
            if case .normal = flow { continue }
            return flow
        }
        return .normal
    }

    private func hasKeyword(_ text: String, _ keyword: String) -> Bool {
        guard text.hasPrefix(keyword) else { return false }
        let rest = text.dropFirst(keyword.count)
        guard let first = rest.first else { return true }
        return !(first.isLetter || first.isNumber || first == "_")
    }

    private func execute(statement: String, env: inout [String: LocalValue], thisObject: LocalObject?) -> Flow {
        let trimmed = statement.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty || trimmed.hasPrefix("using ") || trimmed.hasPrefix("namespace ") { return .normal }
        if trimmed == "break" { return .breakLoop }
        if trimmed == "continue" { return .continueLoop }
        if hasKeyword(trimmed, "return") {
            let expr = String(trimmed.dropFirst(6)).trimmingCharacters(in: .whitespaces)
            return .returned(expr.isEmpty ? .null : evaluate(expr, env: &env, thisObject: thisObject))
        }
        if trimmed.hasPrefix("await ") {
            _ = evaluate(String(trimmed.dropFirst(6)), env: &env, thisObject: thisObject)
            return .normal
        }
        if hasKeyword(trimmed, "throw") {
            let expr = String(trimmed.dropFirst(5)).trimmingCharacters(in: .whitespaces)
            return .thrown(expr.isEmpty ? (env["__currentException"]?.text ?? "Exception") : evaluate(expr, env: &env, thisObject: thisObject).text)
        }
        if hasKeyword(trimmed, "foreach") {
            return executeForeach(trimmed, env: &env, thisObject: thisObject)
        }
        if hasKeyword(trimmed, "switch") {
            return executeSwitch(trimmed, env: &env, thisObject: thisObject)
        }
        if hasKeyword(trimmed, "try") {
            return executeTry(trimmed, env: &env, thisObject: thisObject)
        }
        if hasKeyword(trimmed, "if") {
            return executeIf(trimmed, env: &env, thisObject: thisObject)
        }
        if hasKeyword(trimmed, "do") {
            guard let block = blockBody(trimmed) else { return .normal }
            let afterBlock = trimmed.components(separatedBy: "while").last ?? ""
            let condition = parenthesized("while" + afterBlock) ?? "false"
            while true {
                let flow = execute(body: block, env: &env, thisObject: thisObject)
                if case .breakLoop = flow { break }
                if case .returned = flow { return flow }
                if case .thrown = flow { return flow }
                steps += 1
                if LocalCSharp.isStopRequested || steps > 200_000 || !evaluate(condition, env: &env, thisObject: thisObject).truthy { break }
            }
            return .normal
        }
        if hasKeyword(trimmed, "while") {
            guard let condition = parenthesized(trimmed) else { return .normal }
            let block = blockBody(trimmed) ?? statementAfterParenthesized(trimmed)
            while evaluate(condition, env: &env, thisObject: thisObject).truthy {
                steps += 1
                if LocalCSharp.isStopRequested { error = "Остановлено пользователем"; break }
                if steps > 200_000 { error = "Локальный запуск остановлен: слишком много шагов"; break }
                let flow = execute(body: block, env: &env, thisObject: thisObject)
                if case .breakLoop = flow { break }
                if case .returned = flow { return flow }
                if case .thrown = flow { return flow }
            }
            return .normal
        }
        if hasKeyword(trimmed, "for") {
            return executeFor(trimmed, env: &env, thisObject: thisObject)
        }
        if trimmed.hasPrefix("Console.WriteLine") || trimmed.hasPrefix("Console.Write") {
            let isLine = trimmed.hasPrefix("Console.WriteLine")
            let expr = parenthesized(trimmed) ?? ""
            let args = splitTopLevel(expr, separator: ",")
            var value = ""
            if args.count > 1 {
                value = evaluate(args[0], env: &env, thisObject: thisObject).text
                for (index, arg) in args.dropFirst().enumerated() {
                    value = value.replacingOccurrences(of: "{\(index)}", with: evaluate(arg, env: &env, thisObject: thisObject).text)
                }
            } else {
                value = expr.isEmpty ? "" : evaluate(expr, env: &env, thisObject: thisObject).text
            }
            if pendingThrown == nil && output.count < 64_000 {
                let chunk = String((value + (isLine ? "\n" : "")).prefix(64_000 - output.count))
                output += chunk
                onOutput?(chunk)
            }
            return .normal
        }
        if let declaration = parseDeclaration(trimmed) {
            if let raw = declaration.value?.trimmingCharacters(in: .whitespaces),
               raw.hasPrefix("new()") || raw.hasPrefix("new ()") || raw.hasPrefix("new {") || raw.hasPrefix("new{") {
                let suffix = String(raw.dropFirst(3)).trimmingCharacters(in: .whitespaces)
                let rewritten = "new " + declaration.type + (suffix.hasPrefix("(") ? suffix : "()" + suffix)
                env[declaration.name] = copiedIfStruct(evaluate(rewritten, env: &env, thisObject: thisObject))
            } else {
                env[declaration.name] = declaration.value.map { copiedIfStruct(evaluate($0, env: &env, thisObject: thisObject)) } ?? defaultValue(declaration.type)
            }
            unlinkCollectionAlias(declaration.name)
            for kind in ["HashSet", "Stack", "Queue", "List"] where declaration.type.hasPrefix(kind) || (declaration.value?.contains("new " + kind) ?? false) {
                collectionKinds[declaration.name] = kind
            }
            if let rawValue = declaration.value {
                registerCollectionAlias(declaration.name, expression: rawValue, env: env)
            }
            return .normal
        }
        if trimmed.hasPrefix("Array.Sort(") || trimmed.hasPrefix("Array.Reverse("),
           let open = trimmed.firstIndex(of: "("), trimmed.hasSuffix(")") {
            let target = String(trimmed[trimmed.index(after: open)..<trimmed.index(before: trimmed.endIndex)]).trimmingCharacters(in: .whitespaces)
            if case .array(let values) = env[target] ?? .null {
                env[target] = .array(trimmed.hasPrefix("Array.Sort(")
                    ? values.sorted { left, right in
                        if case .string = left, case .string = right { return left.text < right.text }
                        return left.number < right.number
                      }
                    : Array(values.reversed()))
            }
            return .normal
        }
        if let assignment = parseAssignment(trimmed) {
            let value = evaluate(assignment.expression, env: &env, thisObject: thisObject)
            let bareTarget = assignment.target.trimmingCharacters(in: .whitespaces)
            let isBareTarget = bareTarget.range(of: #"^[A-Za-z_][A-Za-z0-9_]*$"#, options: .regularExpression) != nil
            if isBareTarget { unlinkCollectionAlias(bareTarget) }
            assign(target: assignment.target, value: value, env: &env, thisObject: thisObject)
            if isBareTarget {
                registerCollectionAlias(bareTarget, expression: assignment.expression, env: env)
            }
            return .normal
        }
        _ = evaluate(trimmed, env: &env, thisObject: thisObject)
        return .normal
    }


    private func executeForeach(_ statement: String, env: inout [String: LocalValue], thisObject: LocalObject?) -> Flow {
        guard let header = parenthesized(statement) else { return .normal }
        let block = blockBody(statement) ?? statementAfterParenthesized(statement)
        let parts = header.components(separatedBy: " in ")
        guard parts.count == 2 else { return .normal }
        let variable = parts[0].split(separator: " ").last.map(String.init) ?? "item"
        let collection = evaluate(parts[1], env: &env, thisObject: thisObject)
        var items: [LocalValue] = []
        switch collection {
        case .array(let values): items = values
        case .dictionary(let values):
            items = values.keys.sorted().map { key in
                let pair = LocalObject(className: "KeyValuePair")
                pair.fields["Key"] = .string(key)
                pair.fields["Value"] = values[key] ?? .null
                return .object(pair)
            }
        case .string(let value): items = value.map { .string(String($0)) }
        default: break
        }
        for item in items {
            env[variable] = copiedIfStruct(item)
            steps += 1
            if LocalCSharp.isStopRequested { error = "Остановлено пользователем"; break }
                if steps > 200_000 { error = "Локальный запуск остановлен: слишком много шагов"; break }
            let flow = execute(body: block, env: &env, thisObject: thisObject)
            if case .breakLoop = flow { break }
            if case .returned = flow { return flow }
            if case .thrown = flow { return flow }
        }
        return .normal
    }

    private func executeSwitch(_ statement: String, env: inout [String: LocalValue], thisObject: LocalObject?) -> Flow {
        guard let header = parenthesized(statement), let block = blockBody(statement) else { return .normal }
        let value = evaluate(header, env: &env, thisObject: thisObject).text
        var selected: String?
        var fallback: String?
        let pattern = #"(case\s+([^:]+)|default)\s*:"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return .normal }
        let matches = regex.matches(in: block, range: NSRange(block.startIndex..., in: block))
        for (index, match) in matches.enumerated() {
            guard let full = Range(match.range, in: block) else { continue }
            let end = index + 1 < matches.count ? Range(matches[index + 1].range, in: block)!.lowerBound : block.endIndex
            let body = String(block[full.upperBound..<end])
            if match.numberOfRanges > 2, let caseRange = Range(match.range(at: 2), in: block) {
                var caseEnv = env
                if evaluate(String(block[caseRange]), env: &caseEnv, thisObject: thisObject).text == value {
                    selected = body
                }
            } else {
                fallback = body
            }
        }
        guard let body = selected ?? fallback else { return .normal }
        let flow = execute(body: body, env: &env, thisObject: thisObject)
        if case .breakLoop = flow { return .normal }
        return flow
    }

    private func executeTry(_ statement: String, env: inout [String: LocalValue], thisObject: LocalObject?) -> Flow {
        guard let tryBlock = blockBody(statement) else { return .normal }
        var flow = execute(body: tryBlock, env: &env, thisObject: thisObject)
        if case .thrown(let message) = flow {
            let thrownType = message.split(separator: ":").first.map(String.init) ?? "Exception"
            let hierarchy: [String: [String]] = [
                "DivideByZeroException": ["ArithmeticException", "SystemException", "Exception"],
                "OverflowException": ["ArithmeticException", "SystemException", "Exception"],
                "ArgumentNullException": ["ArgumentException", "SystemException", "Exception"],
                "ArgumentOutOfRangeException": ["ArgumentException", "SystemException", "Exception"],
                "ArgumentException": ["SystemException", "Exception"],
                "FormatException": ["SystemException", "Exception"],
                "IndexOutOfRangeException": ["SystemException", "Exception"],
                "KeyNotFoundException": ["SystemException", "Exception"],
                "InvalidOperationException": ["SystemException", "Exception"],
                "NullReferenceException": ["SystemException", "Exception"]
            ]
            func matches(_ catchType: String?) -> Bool {
                guard let catchType, !catchType.isEmpty else { return true }
                if catchType == thrownType || catchType == "Exception" { return true }
                if hierarchy[thrownType]?.contains(catchType) == true { return true }
                var current: String? = thrownType
                var visited = Set<String>()
                while let name = current, !visited.contains(name) {
                    visited.insert(name)
                    current = classes[name]?.baseName
                    if current == catchType { return true }
                }
                return false
            }
            var handled = false
            var searchFrom = statement.startIndex
            while let catchRange = statement.range(of: "catch", range: searchFrom..<statement.endIndex) {
                let catchPart = String(statement[catchRange.lowerBound...])
                searchFrom = catchRange.upperBound
                guard let catchBlock = blockBody(catchPart) else { continue }
                var catchType: String? = nil
                var catchName: String? = nil
                var whenCondition: String? = nil
                if let open = catchPart.firstIndex(of: "("),
                   let brace = catchPart.firstIndex(of: "{"),
                   open < brace,
                   let close = catchPart[open..<brace].lastIndex(of: ")") {
                    let inside = String(catchPart[catchPart.index(after: open)..<close]).trimmingCharacters(in: .whitespaces)
                    let words = inside.split(separator: " ").map(String.init)
                    if words.count >= 1 { catchType = words[0] }
                    if words.count >= 2 { catchName = words[1] }
                    let afterClose = String(catchPart[catchPart.index(after: close)..<brace]).trimmingCharacters(in: .whitespaces)
                    if afterClose.hasPrefix("when") {
                        whenCondition = parenthesized(afterClose)
                    }
                }
                guard matches(catchType) else { continue }
                env["ex"] = .string(message)
                env["e"] = .string(message)
                env["__currentException"] = .string(message)
                if let catchName { env[catchName] = .string(message) }
                if let whenCondition, !evaluate(whenCondition, env: &env, thisObject: thisObject).truthy { continue }
                flow = execute(body: catchBlock, env: &env, thisObject: thisObject)
                handled = true
                break
            }
            if !handled { error = message }
        }
        if let finallyRange = statement.range(of: "finally") {
            let finallyPart = String(statement[finallyRange.lowerBound...])
            if let finallyBlock = blockBody(finallyPart) {
                let finallyFlow = execute(body: finallyBlock, env: &env, thisObject: thisObject)
                if case .thrown = finallyFlow { flow = finallyFlow }
                if case .returned = finallyFlow { flow = finallyFlow }
            }
        }
        return flow
    }

    private func executeIf(_ statement: String, env: inout [String: LocalValue], thisObject: LocalObject?) -> Flow {
        guard let condition = parenthesized(statement) else { return .normal }
        let afterCondition = statementAfterParenthesized(statement)
        if evaluate(condition, env: &env, thisObject: thisObject).truthy {
            if let block = blockBody(afterCondition) {
                return execute(body: block, env: &env, thisObject: thisObject)
            }
            return execute(statement: afterCondition, env: &env, thisObject: thisObject)
        }
        if let elseRange = afterCondition.range(of: "else") {
            let elsePart = String(afterCondition[elseRange.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
            if elsePart.hasPrefix("if") {
                return executeIf(elsePart, env: &env, thisObject: thisObject)
            }
            if let block = blockBody(elsePart) {
                return execute(body: block, env: &env, thisObject: thisObject)
            }
            return execute(statement: elsePart, env: &env, thisObject: thisObject)
        }
        return .normal
    }

    private func executeFor(_ statement: String, env: inout [String: LocalValue], thisObject: LocalObject?) -> Flow {
        guard let header = parenthesized(statement) else { return .normal }
        let block = blockBody(statement) ?? statementAfterParenthesized(statement)
        let parts = splitTopLevel(header, separator: ";")
        guard parts.count == 3 else { return .normal }
        if !parts[0].trimmingCharacters(in: .whitespaces).isEmpty {
            _ = execute(statement: parts[0], env: &env, thisObject: thisObject)
        }
        while parts[1].trimmingCharacters(in: .whitespaces).isEmpty || evaluate(parts[1], env: &env, thisObject: thisObject).truthy {
            steps += 1
            if LocalCSharp.isStopRequested { error = "Остановлено пользователем"; break }
                if steps > 200_000 { error = "Локальный запуск остановлен: слишком много шагов"; break }
            let flow = execute(body: block, env: &env, thisObject: thisObject)
            if case .breakLoop = flow { break }
            if case .returned = flow { return flow }
            if case .thrown = flow { return flow }
            if !parts[2].trimmingCharacters(in: .whitespaces).isEmpty {
                _ = execute(statement: parts[2], env: &env, thisObject: thisObject)
            }
        }
        return .normal
    }

    private func evaluate(_ expression: String, env: inout [String: LocalValue], thisObject: LocalObject?) -> LocalValue {
        // Bytecode VM fast path for simple numeric/bool expressions.
        // Automatic mode choice: supported subset runs locally in the VM,
        // everything else falls through to the interpreter or server Roslyn.
        let trimmedExpression = expression.trimmingCharacters(in: .whitespaces)
        if trimmedExpression == "true" || trimmedExpression == "false" {
            return .bool(trimmedExpression == "true")
        }
        if !expression.contains("\""), !expression.contains("."), !expression.contains("?"),
           !expression.contains("/"), !expression.contains("%"),
           !expression.contains("++"), !expression.contains("--"),
           !expression.contains("<<"), !expression.contains(">>"),
           !expression.contains("^"), !expression.contains("~"),
           let program = BytecodeCompiler.compile(expression) {
            var variables: [String: Double] = [:]
            var complete = true
            for instruction in program.instructions {
                if case .loadVar(let name) = instruction {
                    if let value = env[name] {
                        switch value {
                        case .int, .double: break
                        default: complete = false
                        }
                        if abs(value.number) > 2_147_483_647 { complete = false }
                        variables[name] = value.number
                    } else if let field = thisObject?.fields[name] {
                        switch field {
                        case .int, .double: break
                        default: complete = false
                        }
                        if abs(field.number) > 2_147_483_647 { complete = false }
                        variables[name] = field.number
                    } else {
                        complete = false
                    }
                }
            }
            if complete, let result = BytecodeVM.run(program, variables: variables) {
                let isBool = expression.contains("==") || expression.contains("!=")
                    || expression.contains("<") || expression.contains(">")
                    || expression.contains("&&") || expression.contains("||")
                    || expression.trimmingCharacters(in: .whitespaces).hasPrefix("!")
                if isBool { return .bool(result != 0) }
                if result == result.rounded() && abs(result) < 9_007_199_254_740_992 {
                    return .int(Int(result))
                }
                return .double(result)
            }
        }
        // dictionary.TryGetValue(key, out var value)
        if expression.contains("TryGetValue") {
            let pattern = #"^\s*(!)?\s*([A-Za-z_][A-Za-z0-9_]*)\.TryGetValue\(\s*(.+?),\s*out\s+(?:var\s+|[A-Za-z_][A-Za-z0-9_<>]*\s+)?([A-Za-z_][A-Za-z0-9_]*)\s*\)\s*$"#
            if let regex = try? NSRegularExpression(pattern: pattern),
               let match = regex.firstMatch(in: expression, range: NSRange(expression.startIndex..., in: expression)),
               let dictRange = Range(match.range(at: 2), in: expression),
               let keyRange = Range(match.range(at: 3), in: expression),
               let nameRange = Range(match.range(at: 4), in: expression) {
                let negated = match.range(at: 1).location != NSNotFound
                let dictName = String(expression[dictRange])
                let key = evaluate(String(expression[keyRange]), env: &env, thisObject: thisObject).text
                let varName = String(expression[nameRange])
                if case .dictionary(let values) = env[dictName] ?? .null, let found = values[key] {
                    env[varName] = found
                    return .bool(!negated)
                }
                env[varName] = .null
                return .bool(negated)
            }
        }
        // int.TryParse(text, out var n) / double.TryParse(text, out n)
        if expression.contains("TryParse") {
            let pattern = #"^\s*(!)?\s*(int|double)\.TryParse\(\s*(.+?),\s*out\s+(?:var\s+|int\s+|double\s+)?([A-Za-z_][A-Za-z0-9_]*)\s*\)\s*$"#
            if let regex = try? NSRegularExpression(pattern: pattern),
               let match = regex.firstMatch(in: expression, range: NSRange(expression.startIndex..., in: expression)),
               let typeRange = Range(match.range(at: 2), in: expression),
               let exprRange = Range(match.range(at: 3), in: expression),
               let nameRange = Range(match.range(at: 4), in: expression) {
                let negated = match.range(at: 1).location != NSNotFound
                let text = evaluate(String(expression[exprRange]), env: &env, thisObject: thisObject).text
                let varName = String(expression[nameRange])
                if expression[typeRange] == "int" {
                    if let value = Int(text.trimmingCharacters(in: .whitespaces)) {
                        env[varName] = .int(value); return .bool(!negated)
                    }
                    env[varName] = .int(0); return .bool(negated)
                } else {
                    if let value = Double(text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")) {
                        env[varName] = .double(value); return .bool(!negated)
                    }
                    env[varName] = .double(0); return .bool(negated)
                }
            }
        }
        var parser = ExpressionParser(text: expression, interpreter: self, env: env, thisObject: thisObject)
        let value = parser.parseExpression()
        env = parser.env
        return value
    }

    fileprivate func callFunction(name: String, arguments: [LocalValue], thisObject: LocalObject?, refTargets: [(Int, String)] = [], namedArguments: [(Int, String)] = []) -> LocalValue {
        if name == "Guid.NewGuid" {
            return .string(UUID().uuidString.lowercased())
        }
        if name == "Array.IndexOf" {
            guard case .array(let values) = arguments.first ?? .null else { return .int(-1) }
            let wanted = arguments.count > 1 ? arguments[1].text : ""
            return .int(values.firstIndex { $0.text == wanted } ?? -1)
        }
        if name == "Random.Shared.Next" || name == "Shared.Next" {
            if arguments.count >= 2 {
                let low = safeClampedInt(arguments[0].number)
                let high = safeClampedInt(arguments[1].number)
                return .int(high > low ? Int.random(in: low..<high) : low)
            }
            let high = max(1, safeClampedInt(arguments.first?.number ?? 1))
            return .int(Int.random(in: 0..<high))
        }
        if name == "Task.Delay" || name == "Thread.Sleep" {
            let milliseconds = min(sleepBudgetMs, max(0, safeClampedInt(arguments.first?.number ?? 0)))
            sleepBudgetMs -= milliseconds
            if milliseconds > 0 { Thread.sleep(forTimeInterval: Double(milliseconds) / 1000) }
            return .null
        }
        if name == "Console.Clear" || name == "Console.ResetColor" {
            output = ""
            return .null
        }
        if name == "Console.ReadKey" {
            if inputLines.isEmpty { return .string("") }
            let line = inputLines[0]
            let char = line.first.map(String.init) ?? ""
            inputLines[0] = String(line.dropFirst())
            if inputLines[0].isEmpty { inputLines.removeFirst() }
            return .string(char)
        }
        if name == "Console.ReadLine" {
            if inputLines.isEmpty { return .string("") }
            return .string(inputLines.removeFirst())
        }
        if name.hasPrefix("Vec3.") {
            func vec(_ value: LocalValue?) -> (Double, Double, Double) {
                if case .object(let object) = value ?? .null {
                    return (object.fields["x"]?.number ?? 0, object.fields["y"]?.number ?? 0, object.fields["z"]?.number ?? 0)
                }
                return (0, 0, 0)
            }
            let a = vec(arguments.first)
            let b = vec(arguments.dropFirst().first)
            switch String(name.dropFirst(5)) {
            case "Distance":
                return .double(sqrt(pow(a.0-b.0, 2) + pow(a.1-b.1, 2) + pow(a.2-b.2, 2)))
            case "Dot":
                return .double(a.0*b.0 + a.1*b.1 + a.2*b.2)
            case "Cross":
                let object = LocalObject(className: "Vec3")
                object.fields["x"] = .double(a.1*b.2 - a.2*b.1)
                object.fields["y"] = .double(a.2*b.0 - a.0*b.2)
                object.fields["z"] = .double(a.0*b.1 - a.1*b.0)
                return .object(object)
            default: return .null
            }
        }
        if name.hasSuffix(".Normalized") {
            let owner = String(name.split(separator: ".").first ?? "")
            if let stored = currentEnvValue(owner), case .object(let source) = stored, source.className == "Vec3" {
                let x = source.fields["x"]?.number ?? 0
                let y = source.fields["y"]?.number ?? 0
                let z = source.fields["z"]?.number ?? 0
                let length = sqrt(x*x + y*y + z*z)
                let object = LocalObject(className: "Vec3")
                object.fields["x"] = .double(length == 0 ? 0 : x / length)
                object.fields["y"] = .double(length == 0 ? 0 : y / length)
                object.fields["z"] = .double(length == 0 ? 0 : z / length)
                return .object(object)
            }
        }
        if name.hasPrefix("Math.") {
            let values = arguments.map { $0.number }
            switch String(name.dropFirst(5)) {
            case "Abs": return .double(abs(values.first ?? 0))
            case "Max": return .double(values.max() ?? 0)
            case "Min": return .double(values.min() ?? 0)
            case "Pow": return .double(pow(values.first ?? 0, values.dropFirst().first ?? 0))
            case "Sqrt": return .double(sqrt(values.first ?? 0))
            case "Round":
                let digits = values.count > 1 ? min(15, max(0, safeClampedInt(values[1]))) : 0
                let factor = pow(10.0, Double(digits))
                return .double(((values.first ?? 0) * factor).rounded(.toNearestOrEven) / factor)
            case "Floor": return .double(floor(values.first ?? 0))
            case "Ceiling": return .double(ceil(values.first ?? 0))
            case "Sign": return .int((values.first ?? 0) > 0 ? 1 : ((values.first ?? 0) < 0 ? -1 : 0))
            case "Truncate": return .double((values.first ?? 0).rounded(.towardZero))
            case "Clamp": return .double(min(max(values.first ?? 0, values.dropFirst().first ?? 0), values.dropFirst(2).first ?? 0))
            case "Log": return .double(log(values.first ?? 0))
            case "Exp": return .double(exp(values.first ?? 0))
            case "Sin": return .double(sin(values.first ?? 0))
            case "Cos": return .double(cos(values.first ?? 0))
            case "Tan": return .double(tan(values.first ?? 0))
            default: return .null
            }
        }
        if name == "int.Parse" || name == "long.Parse" {
            let text = (arguments.first?.text ?? "").trimmingCharacters(in: .whitespaces)
            if let value = Int(text) { return .int(value) }
            pendingThrown = "FormatException: \(text)"
            return .int(0)
        }
        if name == "Convert.ToInt32" || name == "Convert.ToInt64" {
            if case .string(let text) = arguments.first ?? .null {
                if let value = Int(text.trimmingCharacters(in: .whitespaces)) { return .int(value) }
                pendingThrown = "FormatException: \(text)"
                return .int(0)
            }
            let number = (arguments.first?.number ?? 0).rounded(.toNearestOrEven)
            if number.isNaN { return .int(0) }
            return .int(Int(min(max(number, Double(Int.min)), Double(Int.max))))
        }
        if name == "Convert.ToChar" {
            if let text = arguments.first?.text, !text.isEmpty, Double(text) == nil {
                return .string(String(text.first!))
            }
            let code = Int(min(max(arguments.first?.number ?? 0, 0), 0x10FFFF))
            return .string(UnicodeScalar(code).map { String(Character($0)) } ?? "")
        }
        if name.hasPrefix("char.") || name.hasPrefix("Char.") {
            let text = arguments.first?.text ?? ""
            let char = text.first
            switch String(name.split(separator: ".").last ?? "") {
            case "IsDigit": return .bool(char?.isNumber ?? false)
            case "IsLetter": return .bool(char?.isLetter ?? false)
            case "IsWhiteSpace": return .bool(char?.isWhitespace ?? false)
            case "IsUpper": return .bool(char?.isUppercase ?? false)
            case "IsLower": return .bool(char?.isLowercase ?? false)
            case "ToUpper": return .string(text.uppercased())
            case "ToLower": return .string(text.lowercased())
            default: return .null
            }
        }
        if name == "double.Parse" {
            let text = (arguments.first?.text ?? "").trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
            if let value = Double(text) { return .double(value) }
            pendingThrown = "FormatException: \(text)"
            return .double(0)
        }
        if name == "Convert.ToDouble" {
            return .double(arguments.first?.number ?? 0)
        }
        if name == "bool.Parse" {
            let text = (arguments.first?.text ?? "").trimmingCharacters(in: .whitespaces).lowercased()
            if text == "true" { return .bool(true) }
            if text == "false" { return .bool(false) }
            pendingThrown = "FormatException: \(arguments.first?.text ?? "")"
            return .bool(false)
        }
        if name == "Convert.ToBoolean" {
            return .bool(arguments.first?.truthy ?? false)
        }
        if name == "Convert.ToString" {
            return .string(arguments.first?.text ?? "")
        }


        if name.hasPrefix("String.") || name.hasPrefix("string.") {
            switch String(name.split(separator: ".").last ?? "") {
            case "IsNullOrEmpty": return .bool((arguments.first?.text ?? "").isEmpty)
            case "IsNullOrWhiteSpace": return .bool((arguments.first?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            case "Join":
                if arguments.count > 1, case .array(let values) = arguments[1] {
                    return .string(values.map { $0.text }.joined(separator: arguments[0].text))
                }
                return .string(arguments.dropFirst().map { $0.text }.joined(separator: arguments.first?.text ?? ""))
            case "Concat": return .string(arguments.map { $0.text }.joined())
            case "Format":
                var result = arguments.first?.text ?? ""
                for (index, argument) in arguments.dropFirst().enumerated() {
                    result = result.replacingOccurrences(of: "{\(index)}", with: argument.text)
                }
                return .string(result)
            default: return .null
            }
        }
        if name.contains(".") {
            let parts = name.split(separator: ".").map(String.init)
            if parts.count == 2, let stored = currentEnvValue(parts[0]) {
                let member = parts[1]
                switch stored {
                case .string(let text):
                    switch member {
                    case "Contains": return .bool(text.contains(arguments.first?.text ?? ""))
                    case "StartsWith": return .bool(text.hasPrefix(arguments.first?.text ?? ""))
                    case "EndsWith": return .bool(text.hasSuffix(arguments.first?.text ?? ""))
                    case "Replace": return .string(text.replacingOccurrences(of: arguments.first?.text ?? "", with: arguments.dropFirst().first?.text ?? ""))
                    case "ToUpper": return .string(text.uppercased())
                    case "ToLower": return .string(text.lowercased())
                    case "Trim": return .string(text.trimmingCharacters(in: .whitespacesAndNewlines))
                    case "TrimStart": return .string(String(text.drop(while: { $0.isWhitespace })))
                    case "TrimEnd": return .string(String(text.reversed().drop(while: { $0.isWhitespace }).reversed()))
                    case "IndexOf": return .int(text.range(of: arguments.first?.text ?? "")?.lowerBound.utf16Offset(in: text) ?? -1)
                    case "Substring":
                        let start = max(0, min(text.count, safeClampedInt(arguments.first?.number ?? 0)))
                        let length = arguments.count > 1 ? max(0, min(text.count - start, safeClampedInt(arguments[1].number))) : text.count - start
                        let startIndex = text.index(text.startIndex, offsetBy: start)
                        let endIndex = text.index(startIndex, offsetBy: length)
                        return .string(String(text[startIndex..<endIndex]))
                    case "Equals":
                        return .bool(text == (arguments.first?.text ?? ""))
                    case "CompareTo":
                        let other = arguments.first?.text ?? ""
                        return .int(text < other ? -1 : (text > other ? 1 : 0))
                    case "PadLeft":
                        let width = min(10000, max(0, safeClampedInt(arguments.first?.number ?? 0)))
                        let pad = arguments.count > 1 ? (arguments[1].text.first ?? " ") : " "
                        return .string(text.count >= width ? text : String(repeating: String(pad), count: width - text.count) + text)
                    case "PadRight":
                        let width = min(10000, max(0, safeClampedInt(arguments.first?.number ?? 0)))
                        let pad = arguments.count > 1 ? (arguments[1].text.first ?? " ") : " "
                        return .string(text.count >= width ? text : text + String(repeating: String(pad), count: width - text.count))
                    case "Remove":
                        let start = max(0, min(text.count, safeClampedInt(arguments.first?.number ?? 0)))
                        let count = arguments.count > 1 ? max(0, min(text.count - start, safeClampedInt(arguments[1].number))) : text.count - start
                        var chars = Array(text); chars.removeSubrange(start..<(start + count))
                        return .string(String(chars))
                    case "Insert":
                        let start = max(0, min(text.count, safeClampedInt(arguments.first?.number ?? 0)))
                        var chars = Array(text); chars.insert(contentsOf: Array(arguments.count > 1 ? arguments[1].text : ""), at: start)
                        return .string(String(chars))
                    case "LastIndexOf":
                        let needle = arguments.first?.text ?? ""
                        if let range = text.range(of: needle, options: .backwards) {
                            return .int(text.distance(from: text.startIndex, to: range.lowerBound))
                        }
                        return .int(-1)
                    case "Append":
                        lastEnvUpdate = (parts[0], .string(text + (arguments.first?.text ?? ""))); return .string(text + (arguments.first?.text ?? ""))
                    case "AppendLine":
                        lastEnvUpdate = (parts[0], .string(text + (arguments.first?.text ?? "") + "\n")); return .string(text)
                    case "ToString":
                        return .string(text)
                    case "Split":
                        let separator = arguments.first?.text.first ?? " "
                        return .array(text.split(separator: separator).map { .string(String($0)) })
                    default: break
                    }
                case .array(var values):
                    switch member {
                    case "Add":
                        if let value = arguments.first {
                            if collectionKinds[parts[0]] == "HashSet" {
                                if values.contains(where: { $0.text == value.text }) { return .bool(false) }
                                values.append(value)
                                lastEnvUpdate = (parts[0], .array(values)); return .bool(true)
                            }
                            values.append(value)
                        }
                        lastEnvUpdate = (parts[0], .array(values)); return .null
                    case "AddRange":
                        if case .array(let extra) = arguments.first ?? .null { values += extra }
                        lastEnvUpdate = (parts[0], .array(values)); return .null
                    case "Remove":
                        if let index = values.firstIndex(where: { $0.text == arguments.first?.text }) {
                            values.remove(at: index)
                            lastEnvUpdate = (parts[0], .array(values)); return .bool(true)
                        }
                        return .bool(false)
                    case "RemoveAt":
                        let index = safeClampedInt(arguments.first?.number ?? -1)
                        if values.indices.contains(index) { values.remove(at: index) }
                        lastEnvUpdate = (parts[0], .array(values)); return .null
                    case "Insert":
                        let index = max(0, min(values.count, safeClampedInt(arguments.first?.number ?? 0)))
                        if arguments.count > 1 { values.insert(arguments[1], at: index) }
                        lastEnvUpdate = (parts[0], .array(values)); return .null
                    case "Reverse":
                        values.reverse()
                        lastEnvUpdate = (parts[0], .array(values)); return .null
                    case "Contains": return .bool(values.contains { $0.text == arguments.first?.text })
                    case "IndexOf": return .int(values.firstIndex { $0.text == arguments.first?.text } ?? -1)
                    case "Clear":
                        lastEnvUpdate = (parts[0], .array([])); return .null
                    case "Sort":
                        if values.contains(where: { if case .string = $0 { return true }; return false }) {
                            values.sort { $0.text < $1.text }
                        } else {
                            values.sort { $0.number < $1.number }
                        }
                        lastEnvUpdate = (parts[0], .array(values)); return .null
                    case "Enqueue", "Push":
                        if let value = arguments.first { values.append(value) }
                        lastEnvUpdate = (parts[0], .array(values)); return .null
                    case "Dequeue":
                        if values.isEmpty { pendingThrown = "InvalidOperationException: очередь пуста"; return .null }
                        let value = values.removeFirst()
                        lastEnvUpdate = (parts[0], .array(values)); return value
                    case "Pop":
                        if values.isEmpty { pendingThrown = "InvalidOperationException: стек пуст"; return .null }
                        let value = values.removeLast()
                        lastEnvUpdate = (parts[0], .array(values)); return value
                    case "Peek":
                        if values.isEmpty { pendingThrown = "InvalidOperationException: коллекция пуста"; return .null }
                        return collectionKinds[parts[0]] == "Stack" ? (values.last ?? .null) : (values.first ?? .null)
                    default: break
                    }
                case .dictionary(var values):
                    switch member {
                    case "Add":
                        if arguments.count > 1 {
                            if values[arguments[0].text] != nil {
                                pendingThrown = "ArgumentException: ключ уже существует"
                                return .null
                            }
                            values[arguments[0].text] = arguments[1]
                        }
                        lastEnvUpdate = (parts[0], .dictionary(values)); return .null
                    case "Remove":
                        let existed = values.removeValue(forKey: arguments.first?.text ?? "") != nil
                        lastEnvUpdate = (parts[0], .dictionary(values)); return .bool(existed)
                    case "ContainsKey": return .bool(values[arguments.first?.text ?? ""] != nil)
                    case "ContainsValue": return .bool(values.values.contains { $0.text == arguments.first?.text })
                    case "Clear":
                        lastEnvUpdate = (parts[0], .dictionary([:])); return .null
                    default: break
                    }
                case .object(let object) where object.className == "Random":
                    switch member {
                    case "Next":
                        if arguments.count >= 2 {
                            let low = safeClampedInt(arguments[0].number)
                            let high = safeClampedInt(arguments[1].number)
                            if high <= low { return .int(low) }
                            return .int(Int.random(in: low..<high))
                        }
                        if arguments.count == 1 { return .int(Int.random(in: 0..<max(1, safeClampedInt(arguments[0].number)))) }
                        return .int(Int.random(in: 0..<Int.max))
                    case "NextDouble": return .double(Double.random(in: 0..<1))
                    default: break
                    }
                default: break
                }
            }
        }
        let shortName = name.split(separator: ".").last.map(String.init) ?? name
        var method: LocalMethod?
        var receiver = thisObject
        if name.hasPrefix("base."), let thisObject {
            var currentType = classes[thisObject.className]?.baseName
            var visited = Set<String>()
            while method == nil, let type = currentType, !visited.contains(type), let localClass = classes[type] {
                visited.insert(type)
                method = pickOverload(localClass.overloads[shortName] ?? [], arguments: arguments, namedArguments: namedArguments)
                currentType = localClass.baseName
            }
        } else if name.contains(".") {
            let owner = String(name.split(separator: ".").first ?? "")
            if method == nil, let candidates = classes[owner]?.overloads[shortName] {
                method = pickOverload(candidates, arguments: arguments, namedArguments: namedArguments)
            }
            if let object = currentEnvValue(owner), case .object(let localObject) = object {
                receiver = localObject
                var currentType: String? = localObject.className
                var visited = Set<String>()
                while method == nil, let type = currentType, !visited.contains(type), let localClass = classes[type] {
                    visited.insert(type)
                    method = pickOverload(localClass.overloads[shortName] ?? [], arguments: arguments, namedArguments: namedArguments)
                    currentType = localClass.baseName
                }
            }
        }
        if method == nil { method = pickOverload(methods[shortName] ?? [], arguments: arguments, namedArguments: namedArguments) }
        guard let method else {
            pendingThrown = "Неизвестный метод \(name). Проверь написание: Console.WriteLine, Math.Max пишутся именно так."
            return .null
        }
        var localEnv = bindParameters(method, arguments: arguments, receiver: receiver, namedArguments: namedArguments)
        if callDepth >= 256 {
            pendingThrown = "Слишком глубокая рекурсия (256 вызовов)"
            return .null
        }
        callDepth += 1
        let flow = execute(body: method.body, env: &localEnv, thisObject: receiver)
        callDepth -= 1
        // ref/out writeback: caller variables receive final parameter values.
        for (argumentIndex, variable) in refTargets {
            let index = namedArguments.first(where: { $0.0 == argumentIndex }).flatMap { method.parameters.firstIndex(of: $0.1) } ?? argumentIndex
            guard index < method.parameters.count else { continue }
            let kind = index < method.parameterKinds.count ? method.parameterKinds[index] : ""
            if kind == "ref" || kind == "out" {
                lastEnvUpdates.append((variable, localEnv[method.parameters[index]] ?? .null))
            } else if variable.hasPrefix("\u{1}") {
                // List/Dictionary/array parameters are references in C#:
                // mutations inside the method are visible to the caller.
                // Reassignment of the parameter itself is not.
                let parameter = method.parameters[index]
                let final = localEnv[parameter] ?? .null
                let reassigned = method.body.range(of: "\\b" + parameter + "\\s*=[^=]", options: .regularExpression) != nil
                switch final {
                case .array, .dictionary:
                    if !reassigned {
                        lastEnvUpdates.append((String(variable.dropFirst()), final))
                    }
                default:
                    break
                }
            }
        }
        if case .returned(let value) = flow { return value }
        if case .thrown(let message) = flow { pendingThrown = message }
        return .null
    }

    private func bindParameters(_ method: LocalMethod, arguments: [LocalValue], receiver: LocalObject?, namedArguments: [(Int, String)] = []) -> [String: LocalValue] {
        var env: [String: LocalValue] = [:]
        var bound: [LocalValue?] = Array(repeating: nil, count: method.parameters.count)
        let namedIndices = Set(namedArguments.map { $0.0 })
        for (argumentIndex, name) in namedArguments {
            if let parameterIndex = method.parameters.firstIndex(of: name), argumentIndex < arguments.count {
                bound[parameterIndex] = arguments[argumentIndex]
            } else {
                throwLocal("Неизвестный именованный аргумент \(name) у метода \(method.name)")
            }
        }
        var extras: [LocalValue] = []
        for (argumentIndex, argument) in arguments.enumerated() where !namedIndices.contains(argumentIndex) {
            if let parameterIndex = method.parameters.indices.first(where: {
                bound[$0] == nil && ($0 >= method.parameterKinds.count || method.parameterKinds[$0] != "params")
            }) {
                bound[parameterIndex] = argument
            } else {
                extras.append(argument)
            }
        }
        for (index, parameter) in method.parameters.enumerated() {
            let kind = index < method.parameterKinds.count ? method.parameterKinds[index] : ""
            if kind == "params" {
                if let named = bound[index] {
                    if case .array = named { env[parameter] = named } else { env[parameter] = .array([named] + extras) }
                } else if extras.count == 1, case .array = extras[0] {
                    env[parameter] = extras[0]
                } else {
                    env[parameter] = .array(extras)
                }
            } else if let value = bound[index] {
                env[parameter] = copiedIfStruct(value)
            } else if index < method.parameterDefaults.count, !method.parameterDefaults[index].isEmpty {
                env[parameter] = evaluate(method.parameterDefaults[index], env: &env, thisObject: receiver)
            } else {
                env[parameter] = .null
            }
        }
        return env
    }

    private func pickOverload(_ candidates: [LocalMethod], arguments: [LocalValue], namedArguments: [(Int, String)] = []) -> LocalMethod? {
        guard !candidates.isEmpty else { return nil }
        func isViable(_ method: LocalMethod) -> Bool {
            let hasParams = method.parameterKinds.last == "params"
            let required = method.parameters.indices.filter { index in
                let kind = index < method.parameterKinds.count ? method.parameterKinds[index] : ""
                let hasDefault = index < method.parameterDefaults.count && !method.parameterDefaults[index].isEmpty
                return kind != "params" && !hasDefault
            }.count
            let namedNames = Set(namedArguments.map { $0.1 })
            if !namedNames.isSubset(of: Set(method.parameters)) { return false }
            let positionalCount = arguments.count - namedArguments.count
            let satisfiedRequired = method.parameters.indices.filter { index in
                let kind = index < method.parameterKinds.count ? method.parameterKinds[index] : ""
                let hasDefault = index < method.parameterDefaults.count && !method.parameterDefaults[index].isEmpty
                return kind == "params" || hasDefault || namedNames.contains(method.parameters[index])
            }.count
            return positionalCount + satisfiedRequired >= method.parameters.count
                && arguments.count >= required
                && (hasParams || arguments.count <= method.parameters.count)
        }
        let viable = candidates.filter(isViable)
        let pool = viable.isEmpty ? candidates : viable
        func typeScore(_ method: LocalMethod) -> Int {
            var score = 0
            // Prefer an exact fixed-arity overload over params/optional forms.
            if method.parameters.count == arguments.count && method.parameterKinds.last != "params" { score += 3 }
            if method.parameterKinds.last == "params" { score -= 1 }
            score -= max(0, method.parameters.count - arguments.count)
            for (index, argument) in arguments.enumerated() {
                let typeIndex = min(index, max(0, method.parameterTypes.count - 1))
                guard method.parameterTypes.indices.contains(typeIndex) else { continue }
                var type = method.parameterTypes[typeIndex]
                let kind = typeIndex < method.parameterKinds.count ? method.parameterKinds[typeIndex] : ""
                if kind == "params" && type.hasSuffix("[]") { type = String(type.dropLast(2)) }
                switch (type, argument) {
                case ("int", .int), ("long", .int), ("double", .double), ("float", .double),
                     ("string", .string), ("bool", .bool), ("char", .string):
                    score += 2
                case ("double", .int), ("float", .int), ("long", .double):
                    score += 1
                case ("var", _), ("object", _):
                    score += 0
                default:
                    if type.hasSuffix("[]"), case .array = argument { score += 2 } else { score -= 2 }
                }
            }
            return score
        }
        return pool.max { typeScore($0) < typeScore($1) }
    }

    private var envStack: [[String: LocalValue]] = []
    fileprivate func currentEnvValue(_ name: String) -> LocalValue? {
        envStack.last?[name]
    }
    fileprivate func pushEnv(_ env: [String: LocalValue]) { envStack.append(env) }
    fileprivate func popEnv() { _ = envStack.popLast() }

    fileprivate var lastEnvUpdate: (String, LocalValue)?
    fileprivate var lastEnvUpdates: [(String, LocalValue)] = []
    fileprivate func registerCollectionAlias(_ name: String, expression: String, env: [String: LocalValue]) {
        let source = expression.trimmingCharacters(in: .whitespaces)
        guard source.range(of: #"^[A-Za-z_][A-Za-z0-9_]*$"#, options: .regularExpression) != nil,
              let stored = env[source] else { return }
        switch stored {
        case .array, .dictionary: break
        default: return
        }
        var group = collectionAliases[source] ?? [source]
        group.formUnion(collectionAliases[name] ?? [])
        group.insert(name)
        for member in group { collectionAliases[member] = group }
    }
    fileprivate func unlinkCollectionAlias(_ name: String) {
        guard let group = collectionAliases[name] else { return }
        var rest = group; rest.remove(name)
        collectionAliases[name] = nil
        for member in rest { collectionAliases[member] = rest }
    }
    fileprivate func syncCollectionAliases(_ name: String, value: LocalValue, env: inout [String: LocalValue]) {
        for member in collectionAliases[name] ?? [] where member != name {
            if env[member] != nil { env[member] = value }
        }
    }

    fileprivate func hasClass(_ name: String) -> Bool { classes[name] != nil }
    fileprivate func valueIsType(_ value: LocalValue, _ type: String) -> Bool {
        switch type {
        case "object": return { if case .null = value { return false }; return true }()
        case "int", "long", "short", "byte": if case .int = value { return true }; return false
        case "double", "float", "decimal": if case .double = value { return true }; if case .int = value { return true }; return false
        case "bool": if case .bool = value { return true }; return false
        case "string", "char": if case .string = value { return true }; return false
        case "null": if case .null = value { return true }; return false
        default: break
        }
        guard case .object(let object) = value else { return false }
        var current: String? = object.className
        var visited = Set<String>()
        while let name = current, !visited.contains(name) {
            if name == type { return true }
            visited.insert(name)
            guard let localClass = classes[name] else { break }
            if localClass.interfaceNames.contains(type) { return true }
            current = localClass.baseName
        }
        return false
    }
    fileprivate func copiedIfStruct(_ value: LocalValue) -> LocalValue {
        if case .object(let object) = value, classes[object.className]?.kind == "struct" {
            return .object(object.copied())
        }
        return value
    }
    fileprivate func baseClassName(of object: LocalObject?) -> String? {
        guard let object else { return nil }
        return classes[object.className]?.baseName
    }
    fileprivate func staticValue(_ className: String, _ field: String) -> LocalValue? {
        guard let localClass = classes[className], localClass.staticFields[field] != nil else { return nil }
        if let stored = staticStorage[className]?[field] { return stored }
        var value = defaultValue(localClass.staticFields[field] ?? "int")
        if let initializer = localClass.fieldInitializers[field] {
            var env: [String: LocalValue] = [:]
            value = evaluate(initializer, env: &env, thisObject: nil)
        }
        staticStorage[className, default: [:]][field] = value
        return value
    }
    fileprivate func setStaticValue(_ className: String, _ field: String, _ value: LocalValue) -> Bool {
        guard classes[className]?.staticFields[field] != nil else { return false }
        staticStorage[className, default: [:]][field] = value
        return true
    }
    fileprivate func classFieldDefault(_ className: String, _ field: String) -> LocalValue? {
        guard let localClass = classes[className], let type = localClass.fields[field] else { return nil }
        if let initializer = localClass.fieldInitializers[field] {
            var env: [String: LocalValue] = [:]
            return evaluate(initializer, env: &env, thisObject: nil)
        }
        return defaultValue(type)
    }
    fileprivate func makeObject(className: String, arguments: [LocalValue] = [], namedArguments: [(Int, String)] = []) -> LocalValue {
        if className == "Random" { return .object(LocalObject(className: "Random")) }
        if className == "Vec3" && classes["Vec3"] == nil {
            let object = LocalObject(className: "Vec3")
            object.fields["x"] = .double(arguments.first?.number ?? 0)
            object.fields["y"] = .double(arguments.dropFirst().first?.number ?? 0)
            object.fields["z"] = .double(arguments.dropFirst(2).first?.number ?? 0)
            return .object(object)
        }
        if className == "Exception" || className.hasSuffix("Exception") {
            let object = LocalObject(className: className)
            object.fields["Message"] = .string(arguments.first?.text ?? "")
            return .object(object)
        }
        let object = LocalObject(className: className)
        var chain: [LocalClass] = []
        var current: String? = className
        var visited = Set<String>()
        while let name = current, !visited.contains(name), let localClass = classes[name] {
            visited.insert(name)
            chain.append(localClass)
            current = localClass.baseName
        }
        for localClass in chain.reversed() {
            for (field, type) in localClass.fields {
                object.fields[field] = defaultValue(type)
            }
            for (field, initializer) in localClass.fieldInitializers {
                var initEnv: [String: LocalValue] = [:]
                object.fields[field] = evaluate(initializer, env: &initEnv, thisObject: object)
            }
        }
        runConstructor(className: className, object: object, arguments: arguments, namedArguments: namedArguments, depth: 0)
        return .object(object)
    }

    private func runConstructor(className: String, object: LocalObject, arguments: [LocalValue], namedArguments: [(Int, String)] = [], depth: Int) {
        guard depth < 32 else { return }
        guard let constructor = pickOverload(classes[className]?.overloads[className] ?? [], arguments: arguments, namedArguments: namedArguments) else {
            if let base = classes[className]?.baseName {
                runConstructor(className: base, object: object, arguments: [], depth: depth + 1)
            }
            return
        }
        var localEnv = bindParameters(constructor, arguments: arguments, receiver: object, namedArguments: namedArguments)
        if let baseInitializer = constructor.baseInitializer {
            let baseArguments = baseInitializer.trimmingCharacters(in: .whitespaces).isEmpty
                ? []
                : splitTopLevel(baseInitializer, separator: ",").map { evaluate($0, env: &localEnv, thisObject: object) }
            if let base = classes[className]?.baseName {
                runConstructor(className: base, object: object, arguments: baseArguments, depth: depth + 1)
            } else {
                // : this(...) chains to another constructor of the same class.
                runConstructor(className: className, object: object, arguments: baseArguments, depth: depth + 1)
            }
        } else if let base = classes[className]?.baseName {
            runConstructor(className: base, object: object, arguments: [], depth: depth + 1)
        }
        _ = execute(body: constructor.body, env: &localEnv, thisObject: object)
    }

    fileprivate func propertyValue(_ object: LocalObject, _ name: String) -> LocalValue? {
        var current: String? = object.className
        var visited = Set<String>()
        while let type = current, !visited.contains(type), let localClass = classes[type] {
            visited.insert(type)
            if let property = localClass.properties[name], let getter = property.getter {
                if propertyDepth >= 32 { throwLocal("Свойство \(name) вызывает само себя"); return .null }
                propertyDepth += 1
                var env: [String: LocalValue] = [:]
                let flow = execute(body: getter, env: &env, thisObject: object)
                propertyDepth -= 1
                if case .returned(let value) = flow { return value }
                if case .thrown(let message) = flow { throwLocal(message) }
                return object.fields[name]
            }
            current = localClass.baseName
        }
        return nil
    }

    fileprivate func assignProperty(_ object: LocalObject, _ name: String, _ value: LocalValue) -> Bool {
        var current: String? = object.className
        var visited = Set<String>()
        while let type = current, !visited.contains(type), let localClass = classes[type] {
            visited.insert(type)
            if let property = localClass.properties[name], let setter = property.setter {
                if propertyDepth >= 32 { throwLocal("Свойство \(name) вызывает само себя"); return true }
                propertyDepth += 1
                var env: [String: LocalValue] = ["value": value]
                let flow = execute(body: setter, env: &env, thisObject: object)
                propertyDepth -= 1
                if case .thrown(let message) = flow { throwLocal(message) }
                return true
            }
            current = localClass.baseName
        }
        return false
    }

    private func assign(target: String, value: LocalValue, env: inout [String: LocalValue], thisObject: LocalObject?) {
        let clean = target.trimmingCharacters(in: .whitespaces)
        if let open = clean.firstIndex(of: "["), clean.hasSuffix("]") {
            let name = String(clean[..<open]).trimmingCharacters(in: .whitespaces)
            let keyExpr = String(clean[clean.index(after: open)..<clean.index(before: clean.endIndex)])
            var keyEnv = env
            let cleanKeyExpr = keyExpr.trimmingCharacters(in: .whitespaces)
            let key = evaluate(cleanKeyExpr.hasPrefix("^") ? String(cleanKeyExpr.dropFirst()) : keyExpr, env: &keyEnv, thisObject: thisObject)
            if let stored = env[name] {
                switch stored {
                case .array(var values):
                    let index = keyExpr.trimmingCharacters(in: .whitespaces).hasPrefix("^") ? values.count - safeClampedInt(key.number) : safeClampedInt(key.number)
                    if values.indices.contains(index) { values[index] = value; env[name] = .array(values); syncCollectionAliases(name, value: .array(values), env: &env) }
                    return
                case .dictionary(var values):
                    values[key.text] = value; env[name] = .dictionary(values); syncCollectionAliases(name, value: .dictionary(values), env: &env); return
                default: break
                }
            }
        }
        if clean.hasPrefix("base."), let thisObject {
            let name = String(clean.dropFirst(5))
            if assignProperty(thisObject, name, value) { return }
            thisObject.fields[name] = value
            return
        }
        if clean.hasPrefix("this."), let thisObject {
            let name = String(clean.dropFirst(5))
            if assignProperty(thisObject, name, value) { return }
            thisObject.fields[name] = value
            return
        }
        if clean.contains(".") {
            let parts = clean.split(separator: ".").map(String.init)
            if parts.count == 2, setStaticValue(parts[0], parts[1], value) {
                return
            }
            if parts.count == 2, let stored = env[parts[0]], case .object(let object) = stored {
                if assignProperty(object, parts[1], value) { return }
                object.fields[parts[1]] = value
                return
            }
        }
        if let thisObject, classes[thisObject.className]?.staticFields[clean] != nil, env[clean] == nil {
            _ = setStaticValue(thisObject.className, clean, value)
            return
        }
        if let thisObject, env[clean] == nil, assignProperty(thisObject, clean, value) {
            return
        }
        if let thisObject, thisObject.fields[clean] != nil, env[clean] == nil {
            thisObject.fields[clean] = value
            return
        }
        env[clean] = copiedIfStruct(value)
    }

    private func defaultValue(_ type: String) -> LocalValue {
        if type.hasSuffix("[]") || type.hasPrefix("List<") { return .array([]) }
        if type.hasPrefix("Dictionary<") { return .dictionary([:]) }
        if type == "object" { return .null }
        if classes[type] != nil { return makeObject(className: type) }
        switch type {
        case "double", "float": return .double(0)
        case "bool": return .bool(false)
        case "string", "char": return .string("")
        default: return .int(0)
        }
    }

    private func parseDeclaration(_ statement: String) -> (type: String, name: String, value: String?)? {
        let pattern = #"^(?:const\s+)?(int\[\]|double\[\]|string\[\]|bool\[\]|char\[\]|long\[\]|int|double|float|bool|string|char|long|short|byte|decimal|uint|ulong|object|var|List<[^>]+>|Dictionary<[^>]+>|HashSet<[^>]+>|Queue<[^>]+>|Stack<[^>]+>|[A-Z][A-Za-z0-9_<>]*)\s+([A-Za-z_][A-Za-z0-9_]*)\s*(?:=\s*(.+))?$"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.dotMatchesLineSeparators]),
              let match = regex.firstMatch(in: statement, range: NSRange(statement.startIndex..., in: statement)),
              let typeRange = Range(match.range(at: 1), in: statement),
              let nameRange = Range(match.range(at: 2), in: statement) else { return nil }
        var value: String?
        if match.numberOfRanges > 3, let valueRange = Range(match.range(at: 3), in: statement) {
            value = String(statement[valueRange])
        }
        return (String(statement[typeRange]), String(statement[nameRange]), value)
    }

    private func parseAssignment(_ statement: String) -> (target: String, expression: String)? {
        for op in ["??=", "+=", "-=", "*=", "/=", "%="] where statement.contains(op) {
            let parts = statement.components(separatedBy: op)
            guard parts.count == 2 else { continue }
            let target = parts[0].trimmingCharacters(in: .whitespaces)
            return op == "??=" ? (target, "(\(target)) ?? (\(parts[1]))") : (target, "\(target) \(op.dropLast()) (\(parts[1]))")
        }
        if statement.hasSuffix("++") {
            let target = String(statement.dropLast(2)).trimmingCharacters(in: .whitespaces)
            return (target, "\(target) + 1")
        }
        if statement.hasSuffix("--") {
            let target = String(statement.dropLast(2)).trimmingCharacters(in: .whitespaces)
            return (target, "\(target) - 1")
        }
        // First top-level single '=' (not ==, >=, <=, !=)
        let chars = Array(statement)
        var depth = 0
        var inString = false
        var escaped = false
        for index in chars.indices {
            let char = chars[index]
            if escaped { escaped = false; continue }
            if char == "\\" && inString { escaped = true; continue }
            if char == "\"" { inString.toggle(); continue }
            if inString { continue }
            if char == "(" || char == "[" || char == "{" { depth += 1 }
            if char == ")" || char == "]" || char == "}" { depth -= 1 }
            if char == "=" && depth == 0 {
                let prev: Character? = index > 0 ? chars[index - 1] : nil
                let next: Character? = index + 1 < chars.count ? chars[index + 1] : nil
                if next == "=" || prev == "=" || prev == ">" || prev == "<" || prev == "!" { continue }
                let target = String(chars[..<index]).trimmingCharacters(in: .whitespaces)
                let expression = String(chars[(index + 1)...])
                guard !target.isEmpty, !target.contains(" ") || target.contains(".") || target.contains("[") else { return nil }
                return (target, expression)
            }
        }
        return nil
    }

    private func parenthesized(_ text: String) -> String? {
        guard let open = text.firstIndex(of: "(") else { return nil }
        var depth = 0
        var index = open
        var inString = false
        var escaped = false
        while index < text.endIndex {
            let char = text[index]
            if escaped { escaped = false }
            else if char == "\\" && inString { escaped = true }
            else if char == "\"" { inString.toggle() }
            else if !inString && char == "(" { depth += 1 }
            else if !inString && char == ")" {
                depth -= 1
                if depth == 0 {
                    return String(text[text.index(after: open)..<index])
                }
            }
            index = text.index(after: index)
        }
        return nil
    }

    private func statementAfterParenthesized(_ text: String) -> String {
        guard let open = text.firstIndex(of: "(") else { return text }
        var depth = 0
        var index = open
        while index < text.endIndex {
            if text[index] == "(" { depth += 1 }
            if text[index] == ")" {
                depth -= 1
                if depth == 0 {
                    return String(text[text.index(after: index)...]).trimmingCharacters(in: .whitespacesAndNewlines)
                }
            }
            index = text.index(after: index)
        }
        return ""
    }

    private func blockBody(_ text: String) -> String? {
        guard let brace = text.firstIndex(of: "{") else { return nil }
        return LocalCSharp.balancedBody(in: text, openingBrace: brace)
    }

    private func splitTopLevel(_ text: String, separator: Character) -> [String] {
        var parts: [String] = []
        var current = ""
        var depth = 0
        var inString = false
        var escaped = false
        for char in text {
            if escaped {
                current.append(char); escaped = false; continue
            }
            if char == "\\" && inString {
                current.append(char); escaped = true; continue
            }
            if char == "\"" { inString.toggle() }
            if !inString {
                if char == "(" || char == "{" || char == "[" { depth += 1 }
                if char == ")" || char == "}" || char == "]" { depth -= 1 }
                if char == separator && depth == 0 {
                    parts.append(current); current = ""; continue
                }
            }
            current.append(char)
        }
        parts.append(current)
        return parts
    }
}

private struct StatementParser {
    private let text: String
    private var index: String.Index

    init(text: String) {
        self.text = text
        self.index = text.startIndex
    }

    mutating func next() -> String? {
        while index < text.endIndex && text[index].isWhitespace {
            index = text.index(after: index)
        }
        guard index < text.endIndex else { return nil }
        let start = index
        var braceDepth = 0
        var parenDepth = 0
        var inString = false
        var escaped = false
        var sawBrace = false

        while index < text.endIndex {
            let char = text[index]
            if escaped {
                escaped = false
            } else if char == "\\" && inString {
                escaped = true
            } else if char == "\"" {
                inString.toggle()
            } else if !inString {
                if char == "(" { parenDepth += 1 }
                if char == ")" { parenDepth -= 1 }
                if char == "{" { braceDepth += 1; sawBrace = true }
                if char == "}" {
                    braceDepth -= 1
                    if sawBrace && braceDepth == 0 {
                        index = text.index(after: index)
                        let rest = String(text[index...]).trimmingCharacters(in: .whitespacesAndNewlines)
                        if rest.hasPrefix("else") || rest.hasPrefix("catch") || rest.hasPrefix("finally") {
                            continue
                        }
                        return String(text[start..<index])
                    }
                }
                if char == ";" && braceDepth == 0 && parenDepth == 0 {
                    let statement = String(text[start..<index])
                    index = text.index(after: index)
                    return statement
                }
            }
            index = text.index(after: index)
        }
        let rest = String(text[start...]).trimmingCharacters(in: .whitespacesAndNewlines)
        return rest.isEmpty ? nil : rest
    }
}

private struct ExpressionParser {
    private let chars: [Character]
    private var position = 0
    private let interpreter: LocalInterpreter
    var env: [String: LocalValue]
    private let thisObject: LocalObject?
    private var lastTarget: String?

    init(text: String, interpreter: LocalInterpreter, env: [String: LocalValue], thisObject: LocalObject?) {
        self.chars = Array(text)
        self.interpreter = interpreter
        self.env = env
        self.thisObject = thisObject
    }

    mutating func parseExpression() -> LocalValue {
        var condition = parseOr()
        while position < chars.count && (chars[position] == "." || (chars[position] == "?" && position + 1 < chars.count && chars[position + 1] == ".")) {
            let nullConditional = chars[position] == "?"
            position += nullConditional ? 2 : 1
            let member = parseName()
            // LINQ chain on a computed collection: Where(...).ToList(),
            // OrderBy(...).FirstOrDefault(), Skip/Take/Distinct and friends.
            if case .array(let values) = condition,
               ["Where", "Select", "OrderBy", "OrderByDescending", "Any", "All", "First", "FirstOrDefault",
                "Last", "LastOrDefault", "Count", "Sum", "Average", "Min", "Max", "ToList", "ToArray",
                "Skip", "Take", "Distinct", "Reverse"].contains(member),
               position < chars.count, chars[position] == "(" {
                position += 1
                var depth = 1
                var raw = ""
                while position < chars.count && depth > 0 {
                    let c = chars[position]
                    if c == "(" { depth += 1 }
                    if c == ")" { depth -= 1; if depth == 0 { position += 1; break } }
                    raw.append(c); position += 1
                }
                let trimmedRaw = raw.trimmingCharacters(in: .whitespaces)
                func evalLambda(_ item: LocalValue) -> LocalValue {
                    let parts = raw.components(separatedBy: "=>")
                    guard parts.count == 2 else { return .null }
                    let parameter = parts[0].trimmingCharacters(in: .whitespacesAndNewlines)
                        .split(separator: " ").last.map(String.init) ?? "x"
                    var lambdaEnv = env
                    lambdaEnv[parameter] = item
                    var sub = ExpressionParser(text: parts[1], interpreter: interpreter, env: lambdaEnv, thisObject: thisObject)
                    return sub.parseExpression()
                }
                let hasLambda = raw.contains("=>")
                switch member {
                case "ToList", "ToArray": condition = .array(values)
                case "Reverse": condition = .array(Array(values.reversed()))
                case "Distinct":
                    var seen = Set<String>()
                    condition = .array(values.filter { seen.insert($0.text).inserted })
                case "Skip": condition = .array(Array(values.dropFirst(max(0, Int(trimmedRaw) ?? 0))))
                case "Take": condition = .array(Array(values.prefix(max(0, Int(trimmedRaw) ?? 0))))
                case "Where": condition = .array(values.filter { evalLambda($0).truthy })
                case "Select": condition = .array(values.map { evalLambda($0) })
                case "OrderBy":
                    condition = .array(values.sorted { left, right in
                        let a = hasLambda ? evalLambda(left) : left
                        let b = hasLambda ? evalLambda(right) : right
                        if case .string = a, case .string = b { return a.text < b.text }
                        return a.number < b.number
                    })
                case "OrderByDescending":
                    condition = .array(values.sorted { left, right in
                        let a = hasLambda ? evalLambda(left) : left
                        let b = hasLambda ? evalLambda(right) : right
                        if case .string = a, case .string = b { return a.text > b.text }
                        return a.number > b.number
                    })
                case "Any": condition = .bool(hasLambda ? values.contains { evalLambda($0).truthy } : !values.isEmpty)
                case "All": condition = .bool(values.allSatisfy { evalLambda($0).truthy })
                case "First", "FirstOrDefault":
                    condition = hasLambda ? (values.first { evalLambda($0).truthy } ?? .null) : (values.first ?? .null)
                case "Last", "LastOrDefault":
                    condition = hasLambda ? (values.last { evalLambda($0).truthy } ?? .null) : (values.last ?? .null)
                case "Count": condition = .int(hasLambda ? values.filter { evalLambda($0).truthy }.count : values.count)
                case "Sum": condition = .double(values.reduce(0) { $0 + (hasLambda ? evalLambda($1).number : $1.number) })
                case "Average": condition = .double(values.isEmpty ? 0 : values.reduce(0) { $0 + $1.number } / Double(values.count))
                case "Min": condition = .double(values.map { $0.number }.min() ?? 0)
                case "Max": condition = .double(values.map { $0.number }.max() ?? 0)
                default: break
                }
                continue
            }
            var arguments: [LocalValue] = []
            let hasCall = match("(")
            if hasCall { arguments = parseArguments() }
            if nullConditional, case .null = condition {
                condition = .null
                continue
            }
            if hasCall, case .object(let object) = condition {
                interpreter.pushEnv(env)
                condition = interpreter.callFunction(name: object.className + "." + member, arguments: arguments, thisObject: object)
                interpreter.popEnv()
                continue
            }
            if case .object(let object) = condition {
                condition = interpreter.propertyValue(object, member) ?? object.fields[member] ?? .null
                continue
            }
            switch condition {
            case .array(let values):
                switch member {
                case "Sum": condition = .double(values.reduce(0) { $0 + $1.number })
                case "Count", "Length": condition = .int(values.count)
                case "First": condition = values.first ?? .null
                case "Average": condition = .double(values.isEmpty ? 0 : values.reduce(0) { $0 + $1.number } / Double(values.count))
                case "Min": condition = .double(values.map { $0.number }.min() ?? 0)
                case "Max": condition = .double(values.map { $0.number }.max() ?? 0)
                case "Contains": condition = .bool(values.contains { $0.text == arguments.first?.text })
                default: break
                }
            case .string(let text):
                switch member {
                case "Message":
                    if let colon = text.firstIndex(of: ":"), text[..<colon].hasSuffix("Exception") {
                        condition = .string(String(text[text.index(after: colon)...]).trimmingCharacters(in: .whitespaces))
                    } else { condition = .string(text) }
                case "Length": condition = .int(text.count)
                case "ToUpper": condition = .string(text.uppercased())
                case "ToLower": condition = .string(text.lowercased())
                case "Trim": condition = .string(text.trimmingCharacters(in: .whitespacesAndNewlines))
                case "Contains": condition = .bool(text.contains(arguments.first?.text ?? ""))
                default: break
                }
            default:
                break
            }
        }
        if match("??") {
            let isNull: Bool
            if case .null = condition { isNull = true }
            else if case .string(let value) = condition, value.isEmpty { isNull = true }
            else { isNull = false }
            if isNull { return parseExpression() }
            skipExpression(stopAtColon: false)
            return condition
        }
        if match("?") {
            if condition.truthy {
                let whenTrue = parseExpression()
                _ = match(":")
                skipExpression(stopAtColon: false)
                return whenTrue
            }
            skipExpression(stopAtColon: true)
            _ = match(":")
            return parseExpression()
        }
        return condition
    }

    // Skips an unevaluated branch: balances brackets and strings, stops
    // before a top-level ||, &&, comma, closing bracket or colon.
    private mutating func skipExpression(stopAtColon: Bool) {
        var depth = 0
        var inString = false
        var escaped = false
        while position < chars.count {
            let char = chars[position]
            if inString {
                if escaped { escaped = false }
                else if char == "\\" { escaped = true }
                else if char == "\"" { inString = false }
                position += 1
                continue
            }
            if char == "\"" { inString = true; position += 1; continue }
            if depth == 0 {
                if stopAtColon && char == ":" { return }
                if char == "," || char == ")" || char == "]" || char == "}" || char == ";" { return }
                if char == "|" && position + 1 < chars.count && chars[position + 1] == "|" { return }
                if char == "&" && position + 1 < chars.count && chars[position + 1] == "&" { return }
            }
            if char == "(" || char == "[" || char == "{" { depth += 1 }
            if char == ")" || char == "]" || char == "}" { depth -= 1 }
            position += 1
        }
    }

    private mutating func parseOr() -> LocalValue {
        var left = parseAnd()
        while match("||") {
            if left.truthy {
                skipExpression(stopAtColon: false)
                left = .bool(true)
            } else {
                left = .bool(parseAnd().truthy)
            }
        }
        return left
    }

    private mutating func parseAnd() -> LocalValue {
        var left = parseBitOr()
        while match("&&") {
            if !left.truthy {
                skipExpression(stopAtColon: false)
                left = .bool(false)
            } else {
                left = .bool(parseBitOr().truthy)
            }
        }
        return left
    }

    private mutating func parseBitOr() -> LocalValue {
        var left = parseBitXor()
        while true {
            skipSpaces()
            guard position < chars.count, chars[position] == "|",
                  !(position + 1 < chars.count && chars[position + 1] == "|") else { break }
            position += 1
            let right = parseBitXor()
            left = .int(safeInt(left) | safeInt(right))
        }
        return left
    }

    private mutating func parseBitXor() -> LocalValue {
        var left = parseBitAnd()
        while match("^") {
            left = .int(safeInt(left) ^ safeInt(parseBitAnd()))
        }
        return left
    }

    private mutating func parseBitAnd() -> LocalValue {
        var left = parseComparison()
        while true {
            skipSpaces()
            guard position < chars.count, chars[position] == "&",
                  !(position + 1 < chars.count && chars[position + 1] == "&") else { break }
            position += 1
            let right = parseComparison()
            left = .int(safeInt(left) & safeInt(right))
        }
        return left
    }

    private mutating func parseShift() -> LocalValue {
        var left = parseAdd()
        while true {
            if match("<<") {
                let count = safeInt(parseAdd()) & 31
                left = .int(safeInt(left) << count)
            } else if match(">>") {
                let count = safeInt(parseAdd()) & 31
                left = .int(safeInt(left) >> count)
            } else { break }
        }
        return left
    }

    private mutating func parseComparison() -> LocalValue {
        var left = parseShift()
        while true {
            if match("==") { left = .bool(equal(left, parseShift())) }
            else if match("!=") { left = .bool(!equal(left, parseShift())) }
            else if match(">=") { left = .bool(left.number >= parseShift().number) }
            else if match("<=") { left = .bool(left.number <= parseShift().number) }
            else if match(">") { left = .bool(left.number > parseShift().number) }
            else if match("<") { left = .bool(left.number < parseShift().number) }
            else if matchWord("is") {
                skipSpaces()
                var negated = match("!")
                if matchWord("not") { negated = true }
                let type = parseName()
                var matchesType = interpreter.valueIsType(left, type)
                if negated { matchesType = !matchesType }
                // Pattern variable: x is Player player
                let saved = position
                skipSpaces()
                if position < chars.count && (chars[position].isLetter || chars[position] == "_") {
                    let variable = parseName()
                    if !variable.contains(".") && !["true", "false", "null"].contains(variable) {
                        if matchesType && !negated { env[variable] = left }
                    } else {
                        position = saved
                    }
                }
                left = .bool(matchesType)
            }
            else if matchWord("as") {
                let type = parseName()
                left = interpreter.valueIsType(left, type) ? left : .null
            }
            else { break }
        }
        return left
    }

    private func safeInt(_ value: LocalValue) -> Int {
        if case .int(let number) = value { return number }
        let number = value.number
        if number.isNaN { return 0 }
        if number >= Double(Int.max) { return Int.max }
        if number <= Double(Int.min) { return Int.min }
        return Int(number)
    }

    private mutating func parseAdd() -> LocalValue {
        var left = parseMultiply()
        while true {
            if match("+") {
                let right = parseMultiply()
                if case .string = left {
                    left = .string(String((left.text + right.text).prefix(1_000_000)))
                } else if case .string = right {
                    left = .string(String((left.text + right.text).prefix(1_000_000)))
                } else if isDouble(left) || isDouble(right) {
                    left = .double(left.number + right.number)
                } else {
                    left = .int(safeInt(left) &+ safeInt(right))
                }
            } else if match("-") {
                let right = parseMultiply()
                left = isDouble(left) || isDouble(right) ? .double(left.number - right.number) : .int(safeInt(left) &- safeInt(right))
            } else { break }
        }
        return left
    }

    private mutating func parseMultiply() -> LocalValue {
        var left = parseUnary()
        while true {
            if match("*") {
                let right = parseUnary()
                left = isDouble(left) || isDouble(right) ? .double(left.number * right.number) : .int(safeInt(left) &* safeInt(right))
            } else if match("/") {
                let right = parseUnary()
                if isDouble(left) || isDouble(right) {
                    left = .double(left.number / right.number)
                } else if safeInt(right) == 0 {
                    interpreter.throwLocal("DivideByZeroException: деление целого числа на ноль")
                    left = .int(0)
                } else {
                    left = .int(safeInt(left) == Int.min && safeInt(right) == -1 ? Int.min : safeInt(left) / safeInt(right))
                }
            } else if match("%") {
                let right = parseUnary()
                if isDouble(left) || isDouble(right) {
                    left = .double(left.number.truncatingRemainder(dividingBy: right.number))
                } else if safeInt(right) == 0 {
                    interpreter.throwLocal("DivideByZeroException: остаток от деления на ноль")
                    left = .int(0)
                } else {
                    left = .int(safeInt(right) == -1 ? 0 : safeInt(left) % safeInt(right))
                }
            } else { break }
        }
        return left
    }

    private mutating func readTarget(_ target: String) -> LocalValue {
        let parts = target.split(separator: ".").map(String.init)
        if parts.count == 2 {
            if parts[0] == "this", let thisObject {
                return interpreter.propertyValue(thisObject, parts[1]) ?? thisObject.fields[parts[1]] ?? .null
            }
            if let stored = env[parts[0]], case .object(let object) = stored {
                return interpreter.propertyValue(object, parts[1]) ?? object.fields[parts[1]] ?? .null
            }
        }
        if let value = env[target] { return value }
        if let thisObject {
            return interpreter.propertyValue(thisObject, target) ?? thisObject.fields[target] ?? .null
        }
        return .null
    }

    private mutating func writeTarget(_ target: String, _ value: LocalValue) {
        let parts = target.split(separator: ".").map(String.init)
        if parts.count == 2 {
            if parts[0] == "this", let thisObject {
                if !interpreter.assignProperty(thisObject, parts[1], value) { thisObject.fields[parts[1]] = value }
                return
            }
            if let stored = env[parts[0]], case .object(let object) = stored {
                if !interpreter.assignProperty(object, parts[1], value) { object.fields[parts[1]] = value }
                return
            }
        }
        if env[target] == nil, let thisObject, interpreter.assignProperty(thisObject, target, value) { return }
        if env[target] == nil, let thisObject, thisObject.fields[target] != nil {
            thisObject.fields[target] = value
            return
        }
        env[target] = value
    }

    private mutating func parseUnary() -> LocalValue {
        if match("++") || match("--") {
            // match() consumed one of them; determine by looking back.
            let delta = position >= 2 && chars[position - 2] == "+" ? 1 : -1
            skipSpaces()
            let target = parseName()
            let old = readTarget(target)
            let newValue: LocalValue = isDouble(old) ? .double(old.number + Double(delta)) : .int(safeInt(old) &+ delta)
            writeTarget(target, newValue)
            return newValue
        }
        if match("~") { return .int(~safeInt(parseUnary())) }
        if match("!") { return .bool(!parseUnary().truthy) }
        if match("-") {
            let value = parseUnary()
            return isDouble(value) ? .double(-value.number) : .int(0 &- safeInt(value))
        }
        if match("+") { return parseUnary() }
        lastTarget = nil
        let value = parsePrimary()
        skipSpaces()
        if let target = lastTarget, match("++") || match("--") {
            let delta = position >= 2 && chars[position - 2] == "+" ? 1 : -1
            let newValue: LocalValue = isDouble(value) ? .double(value.number + Double(delta)) : .int(safeInt(value) &+ delta)
            writeTarget(target, newValue)
            return value
        }
        return value
    }

    private mutating func parsePrimary() -> LocalValue {
        skipSpaces()
        guard position < chars.count else { return .null }
        let char = chars[position]
        if char == "(" {
            let saved = position
            position += 1
            skipSpaces()
            let possibleType = parseName()
            if ["int", "double", "float", "string", "bool", "long"].contains(possibleType), match(")") {
                let value = parseUnary()
                switch possibleType {
                case "int", "long": return .int(safeClampedInt(value.number))
                case "double", "float": return .double(value.number)
                case "string": return .string(value.text)
                case "bool": return .bool(value.truthy)
                default: return value
                }
            }
            position = saved + 1
            let value = parseExpression()
            _ = match(")")
            return value
        }
        if char == "$" || char == "@" {
            var interpolated = false
            var verbatim = false
            while position < chars.count && (chars[position] == "$" || chars[position] == "@") {
                if chars[position] == "$" { interpolated = true }
                if chars[position] == "@" { verbatim = true }
                position += 1
            }
            return parseString(interpolated: interpolated, verbatim: verbatim)
        }
        if char == "\"" {
            return parseString(interpolated: false)
        }
        if char == "'" {
            position += 1
            var value = ""
            while position < chars.count && chars[position] != "'" {
                if chars[position] == "\\" && position + 1 < chars.count {
                    let next = chars[position + 1]
                    value.append(next == "n" ? "\n" : next == "t" ? "\t" : next == "r" ? "\r" : next == "0" ? "\0" : next)
                    position += 2
                } else {
                    value.append(chars[position]); position += 1
                }
            }
            if position < chars.count { position += 1 }
            return .string(value)
        }
        if char == "{" {
            position += 1
            var values: [LocalValue] = []
            if !match("}") {
                while true {
                    values.append(parseExpression())
                    if match(",") { continue }
                    _ = match("}")
                    break
                }
            }
            return .array(values)
        }
        if char.isNumber || char == "." {
            return parseNumber()
        }
        if char.isLetter || char == "_" {
            let name = parseName()
            lastTarget = name
            if name == "true" { return .bool(true) }
            if name == "false" { return .bool(false) }
            if name == "null" { return .null }
            if name == "new" {
                skipSpaces()
                var className = parseName()
                // Generic type: List<int>, Dictionary<string,int>
                if position < chars.count && chars[position] == "<" {
                    var depth = 0
                    while position < chars.count {
                        if chars[position] == "<" { depth += 1 }
                        if chars[position] == ">" { depth -= 1; position += 1; if depth == 0 { break }; continue }
                        position += 1
                    }
                }
                if className == "StringBuilder" {
                    var initial = ""
                    if match("(") { initial = parseArguments().first?.text ?? "" }
                    return .string(initial)
                }
                if ["List", "HashSet", "Queue", "Stack"].contains(className) {
                    if match("(") { _ = parseArguments() }
                    if position < chars.count && chars[position] == "{" { return parsePrimary() }
                    return .array([])
                }
                if className == "Dictionary" {
                    if match("(") { _ = parseArguments() }
                    if position < chars.count && chars[position] == "{" {
                        position += 1
                        var result: [String: LocalValue] = [:]
                        while position < chars.count && chars[position] != "}" {
                            skipSpaces()
                            if position < chars.count && chars[position] == "{" {
                                position += 1
                                let key = parseExpression()
                                _ = match(",")
                                let value = parseExpression()
                                _ = match("}")
                                result[key.text] = value
                            } else if position < chars.count && chars[position] == "[" {
                                position += 1
                                let key = parseExpression()
                                _ = match("]")
                                _ = match("=")
                                let value = parseExpression()
                                result[key.text] = value
                            } else { break }
                            skipSpaces()
                            _ = match(",")
                        }
                        _ = match("}")
                        return .dictionary(result)
                    }
                    return .dictionary([:])
                }
                // Array: new int[3], new int[] {1,2}, new[] {1,2}
                if position < chars.count && chars[position] == "[" {
                    position += 1
                    var size = 0
                    if position < chars.count && chars[position] != "]" {
                        size = min(100_000, max(0, safeClampedInt(parseExpression().number)))
                    }
                    _ = match("]")
                    if position < chars.count && chars[position] == "{" { return parsePrimary() }
                    return .array(Array(repeating: LocalValue.int(0), count: max(0, size)))
                }
                var arguments: [LocalValue] = []
                var namedArguments: [(Int, String)] = []
                if match("(") {
                    let parsed = parseArgumentsWithRefs()
                    arguments = parsed.values
                    namedArguments = parsed.named
                }
                if position < chars.count && chars[position] == "{" {
                    if interpreter.hasClass(className) {
                        position += 1
                        var depth = 1
                        var raw = ""
                        while position < chars.count && depth > 0 {
                            let c = chars[position]
                            if c == "{" { depth += 1 }
                            if c == "}" { depth -= 1; if depth == 0 { position += 1; break } }
                            raw.append(c); position += 1
                        }
                        let object = interpreter.makeObject(className: className, arguments: arguments, namedArguments: namedArguments)
                        if case .object(let localObject) = object {
                            for part in raw.split(separator: ",") {
                                let pair = part.components(separatedBy: "=")
                                guard pair.count == 2 else { continue }
                                let field = pair[0].trimmingCharacters(in: .whitespacesAndNewlines)
                                var sub = ExpressionParser(text: pair[1], interpreter: interpreter, env: env, thisObject: thisObject)
                                let value = sub.parseExpression()
                                if !interpreter.assignProperty(localObject, field, value) {
                                    localObject.fields[field] = value
                                }
                            }
                        }
                        return object
                    }
                    return parsePrimary()
                }
                return interpreter.makeObject(className: className, arguments: arguments, namedArguments: namedArguments)
            }
            let linqMembers = ["Where", "Select", "OrderBy", "OrderByDescending", "Any", "All", "First", "Count", "Sum", "Average", "Min", "Max"]
            if name.contains("."), linqMembers.contains(String(name.split(separator: ".").last ?? "")),
               position < chars.count, chars[position] == "(" {
                // Capture raw argument to support lambdas: x => expr
                position += 1
                var depth = 1
                var raw = ""
                while position < chars.count && depth > 0 {
                    let c = chars[position]
                    if c == "(" { depth += 1 }
                    if c == ")" { depth -= 1; if depth == 0 { position += 1; break } }
                    raw.append(c); position += 1
                }
                let owner = String(name.split(separator: ".").first ?? "")
                let member = String(name.split(separator: ".").last ?? "")
                var items: [LocalValue] = []
                if let stored = env[owner], case .array(let values) = stored { items = values }
                if raw.trimmingCharacters(in: .whitespaces).isEmpty {
                    switch member {
                    case "Count": return .int(items.count)
                    case "Sum": return .double(items.reduce(0) { $0 + $1.number })
                    case "Average": return .double(items.isEmpty ? 0 : items.reduce(0) { $0 + $1.number } / Double(items.count))
                    case "Min": return .double(items.map { $0.number }.min() ?? 0)
                    case "Max": return .double(items.map { $0.number }.max() ?? 0)
                    case "First": return items.first ?? .null
                    case "Any": return .bool(!items.isEmpty)
                    default: return .array(items)
                    }
                }
                let lambdaParts = raw.components(separatedBy: "=>")
                guard lambdaParts.count == 2 else { return .null }
                let parameter = lambdaParts[0].trimmingCharacters(in: .whitespacesAndNewlines)
                    .split(separator: " ").last.map(String.init) ?? "x"
                let body = lambdaParts[1]
                func evalLambda(_ item: LocalValue) -> LocalValue {
                    var lambdaEnv = env
                    lambdaEnv[parameter] = item
                    var sub = ExpressionParser(text: body, interpreter: interpreter, env: lambdaEnv, thisObject: thisObject)
                    return sub.parseExpression()
                }
                switch member {
                case "Where": return .array(items.filter { evalLambda($0).truthy })
                case "Select": return .array(items.map { evalLambda($0) })
                case "OrderBy": return .array(items.sorted { evalLambda($0).number < evalLambda($1).number })
                case "OrderByDescending": return .array(items.sorted { evalLambda($0).number > evalLambda($1).number })
                case "Any": return .bool(items.contains { evalLambda($0).truthy })
                case "All": return .bool(items.allSatisfy { evalLambda($0).truthy })
                case "First": return items.first { evalLambda($0).truthy } ?? .null
                case "Count": return .int(items.filter { evalLambda($0).truthy }.count)
                case "Sum": return .double(items.reduce(0) { $0 + evalLambda($1).number })
                default: return .null
                }
            }
            if match("(") {
                interpreter.pushEnv(env)
                let parsed = parseArgumentsWithRefs()
                let value = interpreter.callFunction(name: name, arguments: parsed.values, thisObject: thisObject, refTargets: parsed.refTargets, namedArguments: parsed.named)
                interpreter.popEnv()
                if let update = interpreter.lastEnvUpdate {
                    env[update.0] = update.1
                    interpreter.syncCollectionAliases(update.0, value: update.1, env: &env)
                    interpreter.lastEnvUpdate = nil
                }
                for update in interpreter.lastEnvUpdates {
                    env[update.0] = update.1
                    interpreter.syncCollectionAliases(update.0, value: update.1, env: &env)
                }
                interpreter.lastEnvUpdates = []
                return value
            }
            if name.contains(".") {
                let parts = name.split(separator: ".").map(String.init)
                if parts.count == 2 {
                    if parts[1] == "Length" || parts[1] == "Count" {
                        if let value = env[parts[0]] {
                            switch value {
                            case .array(let values): return .int(values.count)
                            case .dictionary(let values): return .int(values.count)
                            case .string(let text): return .int(text.count)
                            default: break
                            }
                        }
                    }
                    if parts[0] == "this", let thisObject {
                        return interpreter.propertyValue(thisObject, parts[1]) ?? thisObject.fields[parts[1]] ?? .null
                    }
                    if parts[0] == "base", let thisObject {
                        return interpreter.propertyValue(thisObject, parts[1]) ?? thisObject.fields[parts[1]] ?? .null
                    }
                    if parts[1] == "Message", let stored = env[parts[0]], case .string(let message) = stored {
                        return .string(message)
                    }
                    if let staticVal = interpreter.staticValue(parts[0], parts[1]) {
                        return staticVal
                    }
                    if let stored = env[parts[0]], case .object(let object) = stored {
                        if object.className == "Vec3" && parts[1] == "Length" {
                            let x = object.fields["x"]?.number ?? 0
                            let y = object.fields["y"]?.number ?? 0
                            let z = object.fields["z"]?.number ?? 0
                            return .double(sqrt(x*x + y*y + z*z))
                        }
                        return object.fields[parts[1]] ?? .null
                    }
                    if parts[0] == "Math" && parts[1] == "PI" { return .double(Double.pi) }
                    if parts[0] == "Math" && parts[1] == "E" { return .double(2.718281828459045) }
                }
            }
            var result: LocalValue = .null
            if name == "int.MaxValue" {
                result = .int(2147483647)
            } else if name == "int.MinValue" {
                result = .int(-2147483648)
            } else if name == "long.MaxValue" {
                result = .int(Int.max)
            } else if name == "long.MinValue" {
                result = .int(Int.min)
            } else if name == "double.MaxValue" {
                result = .double(Double.greatestFiniteMagnitude)
            } else if name == "double.MinValue" {
                result = .double(-Double.greatestFiniteMagnitude)
            } else if name == "double.NaN" {
                result = .double(Double.nan)
            } else if name == "double.PositiveInfinity" {
                result = .double(Double.infinity)
            } else if name == "double.NegativeInfinity" {
                result = .double(-Double.infinity)
            } else if name == "string.Empty" || name == "String.Empty" {
                result = .string("")
            } else if name == "Environment.NewLine" {
                result = .string("\n")
            } else if name == "Environment.MachineName" {
                result = .string("iPhone")
            } else if name == "Environment.UserName" {
                result = .string("SharpLab")
            } else if name == "Environment.OSVersion" {
                result = .string("iOS")
            } else if name == "Environment.ProcessorCount" {
                result = .int(ProcessInfo.processInfo.processorCount)
            } else if name == "Environment.CurrentDirectory" {
                result = .string("/SharpLab")
            } else if name == "DateTime.Now" || name == "DateTime.Today" || name == "DateTime.UtcNow" {
                let formatter = DateFormatter()
                formatter.dateFormat = name == "DateTime.Today" ? "yyyy-MM-dd" : "yyyy-MM-dd HH:mm:ss"
                result = .string(formatter.string(from: Date()))
            } else if name.contains(".") {
                let parts = name.split(separator: ".").map(String.init)
                if parts.count == 2, let stored = env[parts[0]] {
                    switch stored {
                    case .array(let values) where parts[1] == "Count" || parts[1] == "Length": result = .int(values.count)
                    case .dictionary(let values) where parts[1] == "Count": result = .int(values.count)
                    case .dictionary(let values) where parts[1] == "Keys": result = .array(values.keys.sorted().map { .string($0) })
                    case .dictionary(let values) where parts[1] == "Values": result = .array(values.keys.sorted().compactMap { values[$0] })
                    case .string(let text) where parts[1] == "Length": result = .int(text.count)
                    case .object(let object): result = interpreter.propertyValue(object, parts[1]) ?? object.fields[parts[1]] ?? .null
                    default: result = env[name] ?? .null
                    }
                } else if parts.count == 2, let value = interpreter.classFieldDefault(parts[0], parts[1]) {
                    result = value
                } else {
                    result = env[name] ?? .null
                }
            } else if let value = env[name] {
                result = value
            } else if let thisObject, let value = interpreter.propertyValue(thisObject, name) {
                result = value
            } else if let thisObject, let value = thisObject.fields[name] {
                result = value
            }
            // Indexer: items[0], items[^1], items[1..3], map["key"], text[0]
            while match("[") {
                var depth = 1
                var raw = ""
                var inString = false
                var escaped = false
                while position < chars.count && depth > 0 {
                    let c = chars[position]
                    if escaped { escaped = false }
                    else if c == "\\" && inString { escaped = true }
                    else if c == "\"" { inString.toggle() }
                    else if !inString && c == "[" { depth += 1 }
                    else if !inString && c == "]" {
                        depth -= 1
                        if depth == 0 { position += 1; break }
                    }
                    raw.append(c); position += 1
                }
                let trimmedRaw = raw.trimmingCharacters(in: .whitespaces)
                func boundValue(_ text: String, length: Int, defaultValue: Int) -> Int {
                    let part = text.trimmingCharacters(in: .whitespaces)
                    if part.isEmpty { return defaultValue }
                    if part.hasPrefix("^") {
                        var sub = ExpressionParser(text: String(part.dropFirst()), interpreter: interpreter, env: env, thisObject: thisObject)
                        return length - safeClampedInt(sub.parseExpression().number)
                    }
                    var sub = ExpressionParser(text: part, interpreter: interpreter, env: env, thisObject: thisObject)
                    return safeClampedInt(sub.parseExpression().number)
                }
                if let rangeParts = trimmedRaw.range(of: "..") {
                    let left = String(trimmedRaw[..<rangeParts.lowerBound])
                    let right = String(trimmedRaw[rangeParts.upperBound...])
                    switch result {
                    case .array(let values):
                        let start = max(0, min(values.count, boundValue(left, length: values.count, defaultValue: 0)))
                        let end = max(start, min(values.count, boundValue(right, length: values.count, defaultValue: values.count)))
                        result = .array(Array(values[start..<end]))
                    case .string(let text):
                        let start = max(0, min(text.count, boundValue(left, length: text.count, defaultValue: 0)))
                        let end = max(start, min(text.count, boundValue(right, length: text.count, defaultValue: text.count)))
                        result = .string(String(Array(text)[start..<end]))
                    default:
                        result = .null
                    }
                    continue
                }
                var keyParser = ExpressionParser(text: trimmedRaw.hasPrefix("^") ? String(trimmedRaw.dropFirst()) : trimmedRaw, interpreter: interpreter, env: env, thisObject: thisObject)
                let key = keyParser.parseExpression()
                env = keyParser.env
                let fromEnd = trimmedRaw.hasPrefix("^")
                switch result {
                case .array(let values):
                    let index = fromEnd ? values.count - safeClampedInt(key.number) : safeClampedInt(key.number)
                    if values.indices.contains(index) { result = values[index] }
                    else { interpreter.throwLocal("IndexOutOfRangeException: индекс \(index) вне диапазона"); result = .null }
                case .dictionary(let values):
                    if let value = values[key.text] { result = value }
                    else { interpreter.throwLocal("KeyNotFoundException: ключа \(key.text) нет в словаре"); result = .null }
                case .string(let text):
                    let index = fromEnd ? text.count - safeClampedInt(key.number) : safeClampedInt(key.number)
                    if index >= 0 && index < text.count {
                        result = .string(String(text[text.index(text.startIndex, offsetBy: index)]))
                    } else {
                        interpreter.throwLocal("IndexOutOfRangeException: индекс \(index) вне строки"); result = .null
                    }
                default:
                    result = .null
                }
            }
            return result
        }
        position += 1
        return .null
    }

    // Arguments with ref/out targets: `Swap(ref a, ref b)`, `Try(out var n)`.
    private mutating func parseArgumentsWithRefs() -> (values: [LocalValue], refTargets: [(Int, String)], named: [(Int, String)]) {
        var values: [LocalValue] = []
        var refTargets: [(Int, String)] = []
        var named: [(Int, String)] = []
        skipSpaces()
        if match(")") { return (values, refTargets, named) }
        while true {
            skipSpaces()
            // Named argument: Greet(level: 5)
            let savedNamed = position
            let possibleName = parseName()
            skipSpaces()
            if !possibleName.isEmpty, !possibleName.contains("."),
               position < chars.count, chars[position] == ":",
               !(position + 1 < chars.count && chars[position + 1] == ":") {
                position += 1
                named.append((values.count, possibleName))
            } else {
                position = savedNamed
            }
            skipSpaces()
            let rest = position < chars.count ? String(chars[position...]) : ""
            var consumedRef = false
            for keyword in ["ref ", "out "] where rest.hasPrefix(keyword) {
                position += keyword.count
                skipSpaces()
                // Skip optional type/`var` before the variable name.
                let first = parseName()
                skipSpaces()
                var variable = first
                if position < chars.count, chars[position].isLetter || chars[position] == "_" {
                    variable = parseName()
                }
                if !variable.isEmpty {
                    refTargets.append((values.count, variable))
                    values.append(env[variable] ?? .null)
                    consumedRef = true
                }
                break
            }
            if !consumedRef {
                // Plain variable argument: remember name for collection
                // reference-semantics writeback (List/Dictionary params).
                let saved = position
                let name = parseName()
                skipSpaces()
                if !name.isEmpty, !name.contains("."),
                   position < chars.count, chars[position] == "," || chars[position] == ")" {
                    refTargets.append((values.count, "\u{1}" + name))
                    values.append(env[name] ?? .null)
                } else {
                    position = saved
                    values.append(parseExpression())
                }
            }
            if match(",") { continue }
            _ = match(")")
            break
        }
        return (values, refTargets, named)
    }

    private mutating func parseArguments() -> [LocalValue] {
        var arguments: [LocalValue] = []
        skipSpaces()
        if match(")") { return arguments }
        while true {
            arguments.append(parseExpression())
            if match(",") { continue }
            _ = match(")")
            break
        }
        return arguments
    }

    private mutating func parseString(interpolated: Bool, verbatim: Bool = false) -> LocalValue {
        guard position < chars.count, chars[position] == "\"" else { return .string("") }
        position += 1
        var result = ""
        while position < chars.count {
            let char = chars[position]
            if verbatim && char == "\"" && position + 1 < chars.count && chars[position + 1] == "\"" {
                result.append("\"")
                position += 2
                continue
            }
            if !verbatim && char == "\\" && position + 1 < chars.count {
                let next = chars[position + 1]
                if next == "u" && position + 5 < chars.count,
                   let code = UInt32(String(chars[(position + 2)...(position + 5)]), radix: 16),
                   let scalar = UnicodeScalar(code) {
                    result.append(Character(scalar))
                    position += 6
                    continue
                }
                result.append(next == "n" ? "\n" : next == "t" ? "\t" : next == "r" ? "\r" : next == "0" ? "\0" : next)
                position += 2
                continue
            }
            if interpolated && char == "{" && position + 1 < chars.count && chars[position + 1] == "{" {
                result.append("{")
                position += 2
                continue
            }
            if interpolated && char == "}" && position + 1 < chars.count && chars[position + 1] == "}" {
                result.append("}")
                position += 2
                continue
            }
            if interpolated && char == "{" {
                position += 1
                var expr = ""
                var depth = 1
                while position < chars.count && depth > 0 {
                    if chars[position] == "{" { depth += 1 }
                    if chars[position] == "}" { depth -= 1; if depth == 0 { break } }
                    expr.append(chars[position]); position += 1
                }
                if position < chars.count { position += 1 }
                var format: String? = nil
                var alignment: Int? = nil
                var valueExpr = expr
                if let colon = expr.firstIndex(of: ":") {
                    format = String(expr[expr.index(after: colon)...]).trimmingCharacters(in: .whitespaces)
                    valueExpr = String(expr[..<colon])
                }
                if let comma = valueExpr.firstIndex(of: ",") {
                    alignment = Int(String(valueExpr[valueExpr.index(after: comma)...]).trimmingCharacters(in: .whitespaces))
                    valueExpr = String(valueExpr[..<comma])
                }
                var sub = ExpressionParser(text: valueExpr, interpreter: interpreter, env: env, thisObject: thisObject)
                var rendered = sub.parseExpression().text
                env = sub.env
                if let format, let number = Double(rendered.replacingOccurrences(of: ",", with: ".")) {
                    rendered = Self.formatNumber(number, format: format) ?? rendered
                }
                if let alignment {
                    let width = abs(alignment)
                    if rendered.count < width {
                        let padding = String(repeating: " ", count: width - rendered.count)
                        rendered = alignment > 0 ? padding + rendered : rendered + padding
                    }
                }
                result += rendered
                continue
            }
            if char == "\"" {
                position += 1
                break
            }
            result.append(char)
            position += 1
        }
        return .string(result)
    }

    private static func formatNumber(_ number: Double, format: String) -> String? {
        let upper = format.uppercased()
        if upper.hasPrefix("F"), let digits = Int(upper.dropFirst()) {
            return String(format: "%.*f", digits, number)
        }
        if upper.hasPrefix("P"), let digits = Int(upper.dropFirst()) {
            return String(format: "%.*f%%", digits, number * 100)
        }
        if upper.hasPrefix("N"), let digits = Int(upper.dropFirst()) {
            return String(format: "%.*f", digits, number)
        }
        if upper.hasPrefix("X") {
            return String(Int(number), radix: 16, uppercase: true)
        }
        if format.contains(".") {
            let digits = format.split(separator: ".").last?.count ?? 0
            return String(format: "%.*f", digits, number)
        }
        if format.allSatisfy({ $0 == "0" }) {
            return String(format: "%0\(format.count)d", Int(number))
        }
        return nil
    }

    private mutating func parseNumber() -> LocalValue {
        if position + 1 < chars.count && chars[position] == "0" && (chars[position + 1] == "x" || chars[position + 1] == "X") {
            position += 2
            var text = ""
            while position < chars.count && (chars[position].isHexDigit || chars[position] == "_") {
                if chars[position] != "_" { text.append(chars[position]) }
                position += 1
            }
            while position < chars.count && "uUlL".contains(chars[position]) { position += 1 }
            return .int(Int(text, radix: 16) ?? 0)
        }
        if position + 1 < chars.count && chars[position] == "0" && (chars[position + 1] == "b" || chars[position + 1] == "B") {
            position += 2
            var text = ""
            while position < chars.count && (chars[position] == "0" || chars[position] == "1" || chars[position] == "_") {
                if chars[position] != "_" { text.append(chars[position]) }
                position += 1
            }
            while position < chars.count && "uUlL".contains(chars[position]) { position += 1 }
            return .int(Int(text, radix: 2) ?? 0)
        }
        var text = ""
        var isDouble = false
        while position < chars.count && (chars[position].isNumber || chars[position] == "." || chars[position] == "_") {
            if chars[position] == "." {
                // 1.ToString() is a member access, not a fraction.
                if position + 1 < chars.count && chars[position + 1].isLetter { break }
                isDouble = true
            }
            if chars[position] != "_" { text.append(chars[position]) }
            position += 1
        }
        if position < chars.count && (chars[position] == "e" || chars[position] == "E") {
            var lookahead = position + 1
            if lookahead < chars.count && (chars[lookahead] == "+" || chars[lookahead] == "-") { lookahead += 1 }
            if lookahead < chars.count && chars[lookahead].isNumber {
                isDouble = true
                text.append("e")
                position += 1
                if position < chars.count && (chars[position] == "+" || chars[position] == "-") {
                    text.append(chars[position]); position += 1
                }
                while position < chars.count && chars[position].isNumber {
                    text.append(chars[position]); position += 1
                }
            }
        }
        if position < chars.count && "fFdDmM".contains(chars[position]) {
            isDouble = true; position += 1
        }
        while position < chars.count && "uUlL".contains(chars[position]) { position += 1 }
        return isDouble ? .double(Double(text) ?? 0) : .int(Int(text) ?? Int(Double(text) ?? 0))
    }

    private mutating func parseName() -> String {
        skipSpaces()
        var name = ""
        while position < chars.count {
            let char = chars[position]
            if char.isLetter || char.isNumber || char == "_" || char == "." {
                name.append(char); position += 1
            } else { break }
        }
        while name.hasSuffix(".") { name.removeLast() }
        return name
    }

    private mutating func match(_ token: String) -> Bool {
        skipSpaces()
        let tokenChars = Array(token)
        guard position + tokenChars.count <= chars.count else { return false }
        for offset in tokenChars.indices where chars[position + offset] != tokenChars[offset] {
            return false
        }
        position += tokenChars.count
        return true
    }

    private mutating func matchWord(_ word: String) -> Bool {
        skipSpaces()
        let wordChars = Array(word)
        guard position + wordChars.count <= chars.count else { return false }
        for offset in wordChars.indices where chars[position + offset] != wordChars[offset] { return false }
        let after = position + wordChars.count
        if after < chars.count && (chars[after].isLetter || chars[after].isNumber || chars[after] == "_") { return false }
        position = after
        return true
    }

    private mutating func skipSpaces() {
        while position < chars.count && chars[position].isWhitespace { position += 1 }
    }

    private func isDouble(_ value: LocalValue) -> Bool {
        if case .double = value { return true }
        return false
    }

    private func equal(_ left: LocalValue, _ right: LocalValue) -> Bool {
        switch (left, right) {
        case (.null, .null): return true
        case (.null, _), (_, .null): return false
        case (.object(let a), .object(let b)): return a === b
        case (.object, _), (_, .object): return false
        case (.array(let a), .array(let b)): return a.count == b.count && zip(a, b).allSatisfy { equal($0, $1) }
        case (.dictionary(let a), .dictionary(let b)): return a.count == b.count && a.allSatisfy { pair in b[pair.key].map { equal(pair.value, $0) } ?? false }
        default: break
        }
        if case .string = left { return left.text == right.text }
        if case .string = right { return left.text == right.text }
        if case .bool = left { return left.truthy == right.truthy }
        return left.number == right.number
    }
}

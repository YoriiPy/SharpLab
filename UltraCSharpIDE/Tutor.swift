import Foundation
import SwiftUI

// Локальный учебный ИИ SharpLab.
// Без облака и без генерации готового кода: анализирует стиль и ошибки,
// объясняет простым русским, задаёт наводящие вопросы и даёт мини-задачи.

struct TutorKnowledge {
    let term: String
    let signature: String
    let explanation: String
    let example: String
    let mistake: String
    let question: String
}

struct TutorTask {
    let id: String
    let area: String
    let title: String
    let goal: String
    let hint1: String
    let hint2: String
    let check: String
}

struct TutorReport {
    let score: Int
    let level: String
    let strengths: [String]
    let issues: [String]
    let hints: [String]
    let errorExplanations: [String]
    let task: TutorTask
}

enum TutorAI {
    static let knowledge: [TutorKnowledge] = [
        TutorKnowledge(term: "переменная", signature: "int health = 100;", explanation: "Коробка с именем и типом. Тип говорит, что внутри: целое число, текст, правда/ложь.", example: "int health = 100;", mistake: "Забыть тип при создании или точку с запятой в конце.", question: "Что изменится в игре, если health станет 0?"),
        TutorKnowledge(term: "int", signature: "int x = 42;", explanation: "Целое число без дробной части. Деление int на int даёт int: 5 / 2 = 2.", example: "int damage = 15;", mistake: "Ждать 2.5 от 5 / 2. Для дробного результата нужен double.", question: "Почему 5 / 2 не равно 2.5 в C#?"),
        TutorKnowledge(term: "double", signature: "double speed = 3.5;", explanation: "Дробное число. Подходит для скорости, дистанции, процентов.", example: "double speed = 3.5;", mistake: "Писать запятую вместо точки: 3,5 компилятор не поймёт.", question: "Где в твоей игре нужна дробная скорость, а где хватит int?"),
        TutorKnowledge(term: "string", signature: "string name = \"Герой\";", explanation: "Текст в двойных кавычках. Склеивается через + или интерполяцию $\"...{name}...\".", example: "string name = \"Герой\";", mistake: "Одинарные кавычки для строки: 'Герой' — это не string.", question: "Чем $\"HP: {health}\" удобнее, чем \"HP: \" + health?"),
        TutorKnowledge(term: "bool", signature: "bool alive = true;", explanation: "Только true или false. На bool работают if и while.", example: "bool alive = health > 0;", mistake: "Писать = вместо == в условии: if (alive = true) присваивает, а не сравнивает.", question: "Какое условие означает «игрок жив и враг рядом»?"),
        TutorKnowledge(term: "if / else", signature: "if (health <= 0) { } else { }", explanation: "Ветвление: если условие true — первый блок, иначе else.", example: "if (health <= 0) { Console.WriteLine(\"Конец\"); }", mistake: "Точка с запятой после if (...); — блок выполнится всегда.", question: "Что произойдёт при health ровно 0 в твоём условии?"),
        TutorKnowledge(term: "while", signature: "while (health > 0) { }", explanation: "Цикл, пока условие true. Внутри что-то должно менять условие, иначе вечный цикл.", example: "while (attempts < 5) { attempts++; }", mistake: "Забыть изменить счётчик внутри — программа зависнет.", question: "Какая строка внутри твоего while приближает конец цикла?"),
        TutorKnowledge(term: "for", signature: "for (int i = 0; i < 10; i++) { }", explanation: "Цикл со счётчиком: старт, условие, шаг. Удобен, когда известно число повторов.", example: "for (int i = 0; i < 3; i++) { }", mistake: "i <= length вместо i < length при работе с массивом — выход за границу.", question: "Сколько раз выполнится тело при i < 3 и старте с 0?"),
        TutorKnowledge(term: "foreach", signature: "foreach (var item in items) { }", explanation: "Перебирает каждый элемент коллекции без индексов.", example: "foreach (var item in items) { Console.WriteLine(item); }", mistake: "Менять коллекцию внутри foreach — будет исключение.", question: "Когда foreach удобнее, чем for с индексом?"),
        TutorKnowledge(term: "метод", signature: "void Heal(int amount) { }", explanation: "Именованный кусок кода. Принимает параметры, может возвращать значение через return.", example: "int Double(int x) { return x * 2; }", mistake: "Забыть return в методе, который обещал вернуть int.", question: "Что метод получает на вход и что отдаёт наружу?"),
        TutorKnowledge(term: "класс", signature: "class Player { }", explanation: "Чертёж объекта: поля, свойства и методы. После имени класса скобки () не нужны.", example: "class Player { public int Health; }", mistake: "class Player() — скобки после имени класса запрещены.", question: "Какие данные и действия принадлежат именно Player?"),
        TutorKnowledge(term: "объект", signature: "var player = new Player();", explanation: "Конкретный экземпляр класса, созданный через new.", example: "var player = new Player();", mistake: "Обращаться к полю без объекта: Player.Health вместо player.Health.", question: "Чем класс отличается от объекта на примере чертежа и дома?"),
        TutorKnowledge(term: "поле и свойство", signature: "public int Health { get; set; }", explanation: "Данные объекта. Свойство с get/set — вежливый доступ к данным, поле — прямой.", example: "public int Health { get; set; }", mistake: "Делать всё public без причины: потом трудно контролировать изменения.", question: "Кто должен иметь право менять Health напрямую?"),
        TutorKnowledge(term: "конструктор", signature: "public Player(int health) { Health = health; }", explanation: "Метод с именем класса, который готовит новый объект при new.", example: "public Player() { Health = 100; }", mistake: "Писать void перед конструктором: тогда это обычный метод.", question: "Какое начальное состояние должен получить каждый новый Player?"),
        TutorKnowledge(term: "namespace", signature: "namespace Learn { }", explanation: "Папка для классов, чтобы имена не сталкивались. После имени скобки () не нужны.", example: "namespace Learn { class Program { } }", mistake: "namespace Learn() — скобки запрещены.", question: "Зачем двум классам Program из разных namespace не мешать друг другу?"),
        TutorKnowledge(term: "using", signature: "using System;", explanation: "Подключает namespace, чтобы писать Console вместо System.Console. В конце нужна ;", example: "using System;", mistake: "Забыть using System; и удивляться, что Console не найден.", question: "Что означает каждая строка using в начале твоего файла?"),
        TutorKnowledge(term: "List<T>", signature: "List<string> items = new();", explanation: "Растущий список. Add добавляет, Count считает, индекс начинается с 0.", example: "items.Add(\"меч\");", mistake: "items[items.Count] — такого индекса нет, последний равен Count - 1.", question: "Почему первый элемент имеет индекс 0, а не 1?"),
        TutorKnowledge(term: "Dictionary", signature: "Dictionary<string, int> prices = new();", explanation: "Словарь ключ-значение: быстрый поиск по ключу, например цена по имени предмета.", example: "prices[\"меч\"] = 50;", mistake: "Читать отсутствующий ключ: сначала ContainsKey или TryGetValue.", question: "Что будет ключом, а что значением в инвентаре магазина?"),
        TutorKnowledge(term: "массив", signature: "int[] numbers = { 1, 2, 3 };", explanation: "Фиксированный набор одного типа. Length — размер, индексы от 0 до Length - 1.", example: "Console.WriteLine(numbers[0]);", mistake: "Выход за границу массива — самая частая авария новичка.", question: "Какой индекс у последнего элемента массива из 3 чисел?"),
        TutorKnowledge(term: "switch", signature: "switch (x) { case 1: break; default: break; }", explanation: "Выбор ветки по значению, когда вариантов много и они конкретные.", example: "switch (choice) { case 1: break; }", mistake: "Забыть break в case.", question: "Когда switch читается лучше цепочки if/else?"),
        TutorKnowledge(term: "try / catch", signature: "try { } catch (Exception ex) { }", explanation: "Ловит исключение, чтобы программа не падала. ex.Message объясняет, что случилось.", example: "catch (Exception ex) { Console.WriteLine(ex.Message); }", mistake: "Пустой catch прячет ошибку и мешает понять причину.", question: "Какая именно ошибка может случиться внутри твоего try?"),
        TutorKnowledge(term: "enum", signature: "enum State { Patrol, Chase, Attack }", explanation: "Набор именованных состояний. Для врага лучше, чем магические числа 0, 1, 2.", example: "State state = State.Patrol;", mistake: "Сравнивать enum с числом без приведения типа.", question: "Какие состояния нужны монстру в твоей игре?"),
        TutorKnowledge(term: "интерфейс", signature: "interface IInteractable { void Interact(); }", explanation: "Контракт: класс обещает иметь указанные методы. Дверь, ключ и шкаф могут быть IInteractable.", example: "class Door : IInteractable { public void Interact() { } }", mistake: "Забыть реализовать метод интерфейса в классе.", question: "Что общего у двери и ключа, если игрок нажимает E?"),
        TutorKnowledge(term: "наследование", signature: "class Boss : Enemy { }", explanation: "Дочерний класс получает поля и методы родителя и добавляет свои.", example: "class Boss : Enemy { }", mistake: "Наследоваться ради одной строки вместо композиции.", question: "Что Boss умеет такого, чего не умеет обычный Enemy?"),
        TutorKnowledge(term: "static", signature: "static void Main() { }", explanation: "Принадлежит классу, а не объекту. Main static, потому что программа стартует без объекта.", example: "Console.WriteLine(\"Hi\");", mistake: "Вызывать обычный метод из static Main без создания объекта.", question: "Почему Console.WriteLine не требует new Console()?"),
        TutorKnowledge(term: "public / private", signature: "private int secret;", explanation: "Видимость: public видно снаружи, private только внутри класса.", example: "private int secret;", mistake: "Делать всё public: любой код может сломать состояние объекта.", question: "Какие данные Player нельзя трогать снаружи?"),
        TutorKnowledge(term: "return", signature: "return health;", explanation: "Возвращает значение из метода и сразу выходит из него.", example: "return health > 0;", mistake: "Код после return в той же ветке никогда не выполнится.", question: "Что метод должен вернуть, если данные некорректны?"),
        TutorKnowledge(term: "break / continue", signature: "if (found) break;", explanation: "break выходит из цикла, continue пропускает остаток текущего круга.", example: "if (item == target) break;", mistake: "Путать break в switch и в цикле.", question: "Когда поиск в списке можно остановить раньше конца?"),
        TutorKnowledge(term: "LINQ Where", signature: "items.Where(x => x > 0)", explanation: "Фильтр коллекции по условию-лямбде x => условие.", example: "var alive = enemies.Where(e => e.Health > 0);", mistake: "Забыть using System.Linq; в полном .NET.", question: "Какое условие отберёт только живых врагов?"),
        TutorKnowledge(term: "LINQ Select", signature: "items.Select(x => x * 2)", explanation: "Преобразует каждый элемент в новое значение.", example: "var names = players.Select(p => p.Name);", mistake: "Путать Where (отбор) и Select (преобразование).", question: "Что получится, если Select берёт только Name у каждого игрока?"),
        TutorKnowledge(term: "async / await", signature: "await Task.Delay(100);", explanation: "Ожидание без блокировки интерфейса. Локально в SharpLab упрощённо, полностью на сервере.", example: "await Task.Delay(500);", mistake: "Thread.Sleep в интерфейсе замораживает экран.", question: "Чем ожидание с await лучше заморозки потока?"),
        TutorKnowledge(term: "Random", signature: "int roll = random.Next(1, 7);", explanation: "Случайные числа. Верхняя граница Next не включается: Next(1, 7) даёт 1...6.", example: "int roll = random.Next(1, 7);", mistake: "Создавать new Random() в каждом круге цикла.", question: "Как получить бросок кубика от 1 до 6 включительно?"),
        TutorKnowledge(term: "DateTime", signature: "DateTime now = DateTime.Now;", explanation: "Дата и время. Now — сейчас, Today — дата без времени.", example: "Console.WriteLine(DateTime.Now.Year);", mistake: "Сравнивать даты как строки.", question: "Какая часть DateTime нужна для таймера, а какая для календаря?"),
        TutorKnowledge(term: "Math", signature: "Math.Max(a, b)", explanation: "Математика: Max, Min, Pow, Sqrt, Round, Clamp.", example: "health = Math.Clamp(health, 0, 100);", mistake: "Писать health = Math.Max(health, 100), когда хотел ограничить сверху.", question: "Чем Clamp удобен для здоровья от 0 до 100?"),
        TutorKnowledge(term: "Convert и Parse", signature: "int n = int.Parse(text);", explanation: "Parse превращает строку в число и падает на буквах. TryParse безопаснее.", example: "if (int.TryParse(text, out var n)) { }", mistake: "int.Parse(Console.ReadLine()) без проверки ввода пользователя.", question: "Что введёт пользователь, чтобы Parse упал?"),
        TutorKnowledge(term: "интерполяция", signature: "$\"HP: {health}\"", explanation: "Вставка значений прямо в строку через { }. Перед кавычкой нужен $.", example: "Console.WriteLine($\"HP: {health}\");", mistake: "Забыть $: тогда {health} напечатается буквально.", question: "Почему без $ фигурные скобки не подставляют значение?"),
        TutorKnowledge(term: "null", signature: "string? name = null;", explanation: "Отсутствие значения. Обращение к null даёт NullReferenceException.", example: "if (name != null) { Console.WriteLine(name.Length); }", mistake: "Вызывать метод у переменной, которая может быть null.", question: "Где в твоём коде значение может отсутствовать?"),
        TutorKnowledge(term: "var", signature: "var player = new Player();", explanation: "Компилятор сам определяет тип по правой части. Тип всё равно строгий.", example: "var count = items.Count;", mistake: "Думать, что var значит «любой тип потом». Тип фиксируется сразу.", question: "Какой тип получит var x = \"текст\"?"),
        TutorKnowledge(term: "&& и ||", signature: "if (alive && near) { }", explanation: "&& — и, оба условия true. || — или, хотя бы одно true. ! — отрицание.", example: "if (distance <= 2 && visible) { }", mistake: "Путать & и &&, а также забывать скобки при смешивании && и ||.", question: "Враг атакует, если близко И видит. Какое условие запишешь?"),
        TutorKnowledge(term: "== и =", signature: "if (health == 0) { }", explanation: "== сравнивает, = присваивает. В условии почти всегда нужен ==.", example: "bool dead = health == 0;", mistake: "if (health = 0) — присваивание вместо сравнения.", question: "Что делает строка x = 5, а что проверяет x == 5?"),
        TutorKnowledge(term: "++ и +=", signature: "health += 10;", explanation: "Короткая запись: health += 10 то же, что health = health + 10. i++ увеличивает на 1.", example: "attempts++;", mistake: "Писать health + 10 без присваивания: значение не сохранится.", question: "Почему health + 10 само по себе не лечит игрока?"),
        TutorKnowledge(term: "точка с запятой", signature: "Console.WriteLine(\"Hi\");", explanation: "Завершает оператор. Без ; компилятор не понимает, где закончилась команда.", example: "int x = 5;", mistake: "Ставить ; после if (...) или после объявления метода.", question: "Найди в своём коде три оператора и покажи, где каждый заканчивается."),
        TutorKnowledge(term: "скобки { }", signature: "if (ok) { }", explanation: "Группируют блок кода: тело метода, класса, условия, цикла.", example: "while (ok) { ok = false; }", mistake: "Несбалансированные скобки: открывающих и закрывающих должно быть поровну.", question: "Какая закрывающая скобка соответствует открывающей у Main?"),
        TutorKnowledge(term: "generics", signature: "List<int> numbers;", explanation: "Тип-параметр в угловых скобках: List<int> хранит только int, List<string> только string.", example: "Dictionary<string, int> prices;", mistake: "Класть строку в List<int> — компилятор не разрешит.", question: "Почему List<int> безопаснее списка «чего угодно»?"),
        TutorKnowledge(term: "StringBuilder", signature: "StringBuilder sb = new();", explanation: "Быстрая сборка длинных строк через Append вместо множества +.", example: "sb.Append(\"HP\");", mistake: "Склеивать строку в большом цикле через +.", question: "Когда обычная склейка строк становится медленной?"),
        TutorKnowledge(term: "Queue и Stack", signature: "Queue<int> q = new();", explanation: "Queue — очередь, первый вошёл, первый вышел. Stack — стопка, последний вошёл, первый вышел.", example: "q.Enqueue(1); int first = q.Dequeue();", mistake: "Путать порядок Dequeue и Pop.", question: "Для каких задач нужна очередь, а для каких стопка?"),
        TutorKnowledge(term: "HashSet", signature: "HashSet<int> ids = new();", explanation: "Множество уникальных значений с быстрой проверкой Contains.", example: "ids.Add(42);", mistake: "Ждать от HashSet порядка элементов как у List.", question: "Где уникальность важнее порядка?"),
        TutorKnowledge(term: "record и tuple", signature: "(int x, int y) point = (3, 4);", explanation: "Короткие контейнеры данных. Tuple для пары значений, record для неизменяемых данных.", example: "var point = (x: 3, y: 4);", mistake: "Использовать tuple там, где нужен полноценный класс с поведением.", question: "Когда пары чисел хватает, а когда нужен класс?"),
        TutorKnowledge(term: "свойство с проверкой", signature: "public int Health { get => health; set => health = Math.Clamp(value, 0, 100); }", explanation: "Свойство может проверять запись: здоровье никогда не уйдёт ниже 0 и выше 100, кто бы ни присваивал.", example: "player.Health = 999; // станет 100", mistake: "В set присваивать самому свойству вместо скрытого поля — бесконечная рекурсия.", question: "Какие значения Health вообще допустимы в твоей игре?"),
        TutorKnowledge(term: "индексатор", signature: "public int this[int index] { get { return items[index]; } }", explanation: "Позволяет обращаться к объекту как к массиву: inventory[0].", example: "string first = inventory[0];", mistake: "Делать индексатор без проверки границ индекса.", question: "Что должно произойти при inventory[999]?"),
        TutorKnowledge(term: "рекурсия", signature: "int Fact(int n) { return n <= 1 ? 1 : n * Fact(n - 1); }", explanation: "Метод вызывает сам себя с меньшей задачей. Обязательно условие остановки, иначе стек переполнится.", example: "Console.WriteLine(Fact(5)); // 120", mistake: "Забыть базовый случай: рекурсия никогда не остановится.", question: "Какая строка в твоей рекурсии приближает остановку?"),
        TutorKnowledge(term: "params", signature: "int Sum(params int[] values)", explanation: "params собирает любое число последних аргументов в массив. Вызов без аргументов тоже допустим, массив будет пустым.", example: "Sum(1, 2, 3)", mistake: "Ставить params не последним параметром.", question: "Какие значения должен принимать твой метод в любом количестве?"),
        TutorKnowledge(term: "необязательные и именованные аргументы", signature: "Greet(level: 5)", explanation: "Параметр со значением по умолчанию можно пропустить, а именованный аргумент передаётся по имени параметра в любом порядке.", example: "Move(y: 2, x: 1)", mistake: "Писать имя аргумента с опечаткой: компилятор такого параметра не знает.", question: "Какой параметр у твоего метода почти всегда одинаковый?"),
        TutorKnowledge(term: "ref и out", signature: "void Swap(ref int a, ref int b)", explanation: "ref даёт методу менять существующую переменную вызывающего, out обязывает метод записать результат.", example: "int.TryParse(text, out var n)", mistake: "Забыть ref/out при вызове: C# требует писать их явно.", question: "Методу нужно вернуть два результата или изменить переменную на месте?"),
        TutorKnowledge(term: "перегрузка методов", signature: "Plus(int a) и Plus(int a, int b)", explanation: "Одно имя, разные параметры: компилятор выбирает вариант по числу и типам аргументов.", example: "Heal() и Heal(int amount)", mistake: "Делать перегрузки, отличающиеся только типом возвращаемого значения.", question: "Какие два варианта вызова естественно назвать одним именем?"),
        TutorKnowledge(term: "ссылка на коллекцию", signature: "var b = a; b.Add(x);", explanation: "List, Dictionary и массив — ссылочные типы: две переменные могут смотреть на одну коллекцию, изменения видны через обе.", example: "AddLoot(loot) меняет список вызывающего", mistake: "Думать, что var b = a скопировал список. Копия делается через new List<>(a).", question: "Тебе нужна вторая ссылка на тот же инвентарь или независимая копия?"),
        TutorKnowledge(term: "делегат и событие", signature: "event Action OnDeath;", explanation: "Способ сообщить другим частям кода: «что-то случилось», не зная, кто слушает.", example: "OnDeath?.Invoke();", mistake: "Вызывать событие без проверки на null.", question: "Кто должен узнать о смерти игрока в твоей игре?")
    ]

    static let quiz: [(question: String, answer: String, why: String)] = [
        ("Что выведет Console.WriteLine(5 / 2);", "2", "Оба числа int, деление целочисленное. Для 2.5 нужен double: 5.0 / 2."),
        ("Чем == отличается от = ?", "== сравнивает, = присваивает", "В условии if почти всегда нужен ==."),
        ("Сколько элементов у List после трёх Add и одного Remove?", "2", "Count меняется при каждом Add и Remove."),
        ("Какой индекс у последнего элемента массива длиной 5?", "4", "Индексы идут от 0 до Length - 1."),
        ("Что делает break внутри while?", "Сразу выходит из цикла", "continue только пропускает остаток текущего круга."),
        ("Почему class Player() — ошибка?", "После имени класса скобки запрещены", "Скобки нужны методам и конструкторам, класс открывается {."),
        ("Что вернёт random.Next(1, 7)?", "Целое от 1 до 6", "Верхняя граница Next не включается."),
        ("Чем foreach удобнее for по списку?", "Не нужен индекс", "Меньше шансов выйти за границу коллекции."),
        ("Что случится при int.Parse(\"abc\")?", "Исключение FormatException", "TryParse вместо падения вернёт false."),
        ("Зачем нужен $ перед строкой $\"HP: {health}\"?", "Включает интерполяцию", "Без $ фигурные скобки напечатаются буквально."),
        ("Что означает static у Main?", "Метод принадлежит классу, а не объекту", "Программа стартует без создания объекта Program."),
        ("Враг близко и видит игрока. Какое условие для Attack?", "distance <= 2 && visible", "&& требует оба условия одновременно."),
        ("Что выведет Console.WriteLine(10 % 3);", "1", "% даёт остаток от деления: 10 = 3*3 + 1."),
        ("Чем var отличается от dynamic?", "var: тип определяет компилятор, dynamic: проверки в runtime", "var не отменяет строгие типы, он только прячет запись типа."),
        ("Что делает Math.Clamp(120, 0, 100)?", "Вернёт 100", "Clamp ограничивает значение диапазоном от 0 до 100."),
        ("Сколько раз выполнится for (int i = 0; i < 3; i++)?", "3 раза: i = 0, 1, 2", "При i = 3 условие i < 3 ложно, цикл останавливается."),
        ("Что вернёт \"Привет\".Length?", "6", "Length считает символы строки."),
        ("Зачем нужен out в int.TryParse(text, out var n)?", "Метод возвращает bool и дополнительно кладёт число в n", "out позволяет методу отдать второй результат через переменную."),
        ("Что случится при list[10], если в списке 3 элемента?", "Исключение ArgumentOutOfRangeException", "Индекс обязан быть от 0 до Count - 1."),
        ("Чем свойство { get; set; } лучше публичного поля?", "Можно добавить проверку в set позже", "Снаружи выглядит как поле, внутри можно контролировать запись."),
        ("Что выведет Console.WriteLine(2 + 3 * 4);", "14", "Умножение сильнее сложения: сначала 3 * 4 = 12."),
        ("Чем Dictionary лучше List для цен магазина?", "Поиск по имени-ключу сразу, без перебора", "List пришлось бы сканировать целиком ради одной цены."),
        ("Что делает continue в цикле?", "Пропускает остаток текущего круга", "break выходит из цикла полностью, continue только круг."),
        ("Почему int health = 100.5; не скомпилируется?", "100.5 это double, в int не помещается без приведения", "Нужен double health или явный (int)100.5 с потерей дробной части."),
        ("Что вернёт Math.Max(3, 7) + Math.Min(3, 7)?", "10", "Max даёт 7, Min даёт 3, сумма 10."),
        ("Что соберёт Sum(params int[] values) при вызове Sum(1, 2, 3)?", "Массив из трёх чисел 1, 2, 3", "params собирает последние аргументы в массив."),
        ("Метод Greet(string name = \"Гасан\", int level = 1). Что даст Greet(level: 5)?", "name по умолчанию, level равен 5", "Именованный аргумент позволяет пропустить необязательный параметр перед ним."),
        ("var b = a; b.Add(1); Что станет со списком a?", "В a тоже появится 1: это одна коллекция", "List — ссылочный тип, b и a смотрят на один объект."),
        ("Зачем enum вместо int для состояния врага?", "Имена вместо магических чисел, компилятор ловит опечатки", "EnemyState.Attack читается, а state = 3 ничего не объясняет.")
    ]

    static func quizChoices(index: Int) -> [String] {
        let item = quiz[index % quiz.count]
        var distractors: [String] = []
        var step = 7
        while distractors.count < 3 && step < quiz.count * 2 {
            let candidate = quiz[(index + step) % quiz.count].answer
            if candidate != item.answer && !distractors.contains(candidate) {
                distractors.append(candidate)
            }
            step += 5
        }
        var choices = distractors + [item.answer]
        // Deterministic rotation so the right answer is not always last.
        let rotate = index % choices.count
        choices = Array(choices[rotate...]) + Array(choices[..<rotate])
        return choices
    }

    static let patterns: [(name: String, idea: String, question: String)] = [
        ("Состояние + switch", "enum состояния врага и switch по нему: Patrol, Chase, Search, Attack. Один источник правды вместо флагов.", "Какое состояние сейчас у врага и кто имеет право его менять?"),
        ("Интерфейс взаимодействия", "IInteractable для двери, ключа и шкафа: одна клавиша E, разные действия.", "Что общего у всех объектов, с которыми игрок взаимодействует?"),
        ("Проверка ввода", "TryParse в цикле, пока пользователь не введёт корректное число.", "Сколько попыток даёшь и что скажешь на каждой ошибке?"),
        ("Ограничение значения", "Math.Clamp(health, 0, maxHealth) после каждого изменения здоровья.", "Где ещё значение может выйти за допустимый диапазон?"),
        ("Ранний выход", "if (!alive) return; в начале метода вместо глубокой вложенности.", "Какое условие делает остаток метода бессмысленным?"),
        ("Словарь вместо цепочки if", "Цены, урон и настройки по ключу в Dictionary вместо десяти сравнений.", "Что здесь ключ, а что значение?"),
        ("Список объектов", "List<Enemy> и foreach для обновления всех врагов одним циклом.", "Что произойдёт, если враг умрёт прямо во время перебора?"),
        ("Флаг подозрения", "Две шкалы: человечность растёт от доброты, подозрение — от резких действий. Порог решает исход.", "Какое действие игрока должно двигать обе шкалы сразу?")
    ]

    static let tasks: [TutorTask] = [
        TutorTask(id: "semicolon", area: "синтаксис", title: "Охотник за точкой с запятой", goal: "Напиши 5 операторов печати и присваивания. Перед запуском сам проверь конец каждой строки.", hint1: "Оператор заканчивается там, где команда полностью сказана.", hint2: "Объявления класса и метода точку с запятой не требуют, а вызовы методов требуют.", check: "Программа запускается, а ты можешь объяснить, где ; нужна, а где запрещена."),
        TutorTask(id: "naming", area: "стиль", title: "Имена, которые читаются", goal: "Переименуй переменные так, чтобы по имени было понятно назначение без комментариев.", hint1: "Классы и методы — PascalCase, переменные — camelCase.", hint2: "x и a допустимы только в короткой математике, не в игровом состоянии.", check: "Другой человек читает код и понимает смысл без твоих объяснений."),
        TutorTask(id: "conditions", area: "условия", title: "Мозг врага на условиях", goal: "По дистанции и видимости выбери Attack, Chase, Search или Patrol одной цепочкой if/else.", hint1: "Сначала проверяй самое опасное условие.", hint2: "&& сильнее ||, при смешивании ставь скобки.", check: "Проверены границы: дистанция ровно 2 и ровно 12."),
        TutorTask(id: "loops", area: "циклы", title: "Счётчик без зависания", goal: "Выведи числа от 1 до 10 циклом while и тем же результатом циклом for.", hint1: "В while счётчик надо менять внутри тела.", hint2: "Сравни, где в for живут старт, условие и шаг.", check: "Оба цикла дают одинаковый вывод и не зависают."),
        TutorTask(id: "methods", area: "методы", title: "Метод вместо повтора", goal: "Найди повторяющийся кусок из 3+ строк и вынеси его в метод с параметрами.", hint1: "Параметры — то, что меняется между повторами.", hint2: "Если метод считает значение, он должен его return, а не только печатать.", check: "Повтор исчез, а поведение программы не изменилось."),
        TutorTask(id: "collections", area: "коллекции", title: "Инвентарь на List", goal: "Собери список предметов, добавь, удали один и напечатай оставшиеся через foreach.", hint1: "Индексы начинаются с 0, Count — количество.", hint2: "Remove возвращает bool: получилось удалить или нет.", check: "Вывод показывает именно оставшиеся предметы."),
        TutorTask(id: "dictionary", area: "коллекции", title: "Магазин на Dictionary", goal: "Храни цены по именам предметов и безопасно отвечай, если предмета нет.", hint1: "Сначала ContainsKey, потом чтение по ключу.", hint2: "Ключ — имя, значение — цена.", check: "Запрос отсутствующего предмета не роняет программу."),
        TutorTask(id: "classes", area: "ООП", title: "Player как объект", goal: "Сделай класс Player с Health и методом Heal, создай двух игроков и полечи одного.", hint1: "Класс — чертёж, объект создаётся через new.", hint2: "Heal меняет Health именно своего объекта через this.", check: "Здоровье второго игрока не изменилось."),
        TutorTask(id: "strings", area: "строки", title: "Красивый вывод", goal: "Напечатай состояние игрока одной интерполированной строкой с именем, HP и дистанцией.", hint1: "Перед кавычкой нужен $.", hint2: "Внутри { } можно писать выражения, не только переменные.", check: "Вывод читается как строка из игры, а не как набор чисел."),
        TutorTask(id: "errors", area: "ошибки", title: "Безопасный ввод числа", goal: "Прочитай ввод и разбери число через TryParse, с понятным ответом на буквы.", hint1: "TryParse возвращает bool и кладёт результат в out переменную.", hint2: "Ветка else — место для подсказки пользователю.", check: "Ввод букв не роняет программу."),
        TutorTask(id: "enum", area: "ООП", title: "Состояния без магических чисел", goal: "Замени числовые состояния врага на enum и switch по состоянию.", hint1: "enum перечисляет все допустимые состояния.", hint2: "switch по enum читается лучше цепочки сравнений с числами.", check: "В коде не осталось голых 0, 1, 2 для состояний."),
        TutorTask(id: "switch", area: "условия", title: "Меню на switch", goal: "Сделай выбор пункта меню 1-3 через switch и ветку default на неверный ввод.", hint1: "Каждый case заканчивается break.", hint2: "default ловит всё, что не совпало ни с одним case.", check: "Ввод 7 даёт понятный ответ, а не молчание."),
        TutorTask(id: "arrays", area: "коллекции", title: "Массив оценок", goal: "Храни 5 чисел в массиве, найди максимум циклом и напечатай его индекс.", hint1: "Начни с первого элемента как текущего максимума.", hint2: "Сравнивай каждый следующий с максимумом и запоминай индекс.", check: "Максимум и индекс совпали с ручной проверкой."),
        TutorTask(id: "trycatch", area: "ошибки", title: "Поймай ошибку", goal: "Оберни деление на введённое число в try/catch и выведи ex.Message при падении.", hint1: "Опасный код — в try, реакция — в catch.", hint2: "Пустой catch запрещён: ошибка должна быть видна.", check: "Ввод 0 не роняет программу молча."),
        TutorTask(id: "properties", area: "ООП", title: "Health со свойством", goal: "Сделай свойство Health, которое не даёт уйти ниже 0 и выше максимума.", hint1: "Скрытое поле хранит значение, свойство проверяет запись.", hint2: "Ограничение удобно делать через Math.Clamp в set.", check: "Присваивание 999 и -50 даёт граничные значения."),
        TutorTask(id: "params", area: "методы", title: "Сумма любого количества", goal: "Сделай метод, который принимает любое число оценок через params и возвращает среднее.", hint1: "params стоит последним и внутри метода выглядит как массив.", hint2: "Пустой вызов не должен делить на ноль.", check: "Проверены вызовы с нулём, одним и пятью числами."),
        TutorTask(id: "named", area: "методы", title: "Вызов по именам", goal: "Сделай метод с необязательным параметром и вызови его именованным аргументом, пропустив первый.", hint1: "Значение по умолчанию пишется в объявлении параметра.", hint2: "Именованный аргумент: имяПараметра: значение.", check: "Пропущенный параметр получил значение по умолчанию."),
        TutorTask(id: "linq", area: "LINQ", title: "Фильтр живых", goal: "Из списка чисел отбери положительные через Where и посчитай сумму.", hint1: "Where получает условие x => ...", hint2: "После Where можно продолжить цепочку Sum().", check: "Результат совпал с ручным подсчётом.")
    ]

    static func explain(diagnostic: DiagnosticItem) -> String {
        switch diagnostic.code ?? "" {
        case "LOCAL003":
            return "Строка \(diagnostic.line): не хватает ; — компилятор не видит, где закончилась команда. Поставь точку с запятой в конце оператора, а не после if или объявления метода."
        case "LOCAL004":
            return "Строка \(diagnostic.line): после namespace/class скобки () запрещены. Скобки нужны методам, а класс и namespace открываются фигурной скобкой {."
        case "LOCAL001":
            return "Скобки не сбалансированы: открывающих и закрывающих должно быть поровну. Иди от Main вниз и проверяй каждую пару { }."
        case "LOCAL002":
            return "Не найден Main — программе не с чего стартовать. Нужен static void Main() внутри класса."
        case "LOCAL005":
            return "Строка \(diagnostic.line): переменная объявлена, но нигде не используется. Либо используй её, либо удали — мёртвый код путает читателя."
        case "LOCAL006":
            return "Строка \(diagnostic.line): в условии стоит = вместо ==. Один знак присваивает значение, два сравнивают. Спроси себя: я проверяю или изменяю?"
        case "LOCAL007":
            return "Строка \(diagnostic.line): код после return, break, continue или throw в том же блоке никогда не выполнится. Перемести его выше или удали."
        case "LOCAL008":
            return "Строка \(diagnostic.line): пустой catch прячет ошибку. Выведи ex.Message — сначала узнай причину, потом решай, что делать."
        case "LOCAL009":
            return "Строка \(diagnostic.line): точка с запятой после if/while/for обрывает условие. Блок ниже выполнится всегда. Убери ; после закрывающей скобки условия."
        case "LOCAL010":
            return "Строка \(diagnostic.line): деление на ноль роняет программу. Сначала проверь, что делитель не равен нулю."
        case "LOCAL012":
            return "Строка \(diagnostic.line): такое имя компилятор не знает. Проверь написание по буквам: Console, Math, Convert пишутся именно так."
        case "LOCAL011":
            return "Такой приём в телефонном запуске пока не исполняется. Можно переписать проще или запустить, когда сеть есть."
        case "CS1002":
            return "Строка \(diagnostic.line): Roslyn говорит — не хватает точки с запятой ; в конце оператора."
        case "CS1513":
            return "Строка \(diagnostic.line): не хватает закрывающей фигурной скобки }. Проверь пары { } от Main вниз."
        case "CS0246":
            return "Строка \(diagnostic.line): тип или namespace не найден. Проверь опечатку и using в начале файла, например using System.Collections.Generic; для List."
        case "CS0103":
            return "Строка \(diagnostic.line): имя не существует здесь. Переменная объявлена в другом блоке, с опечаткой или ещё не создана."
        case "CS1061":
            return "Строка \(diagnostic.line): у объекта нет такого метода или свойства. Поставь точку и выбери из подсказок IntelliSense."
        case "CS0029", "CS0266":
            return "Строка \(diagnostic.line): типы не совпадают. C# не положит строку в int сам — нужен Parse, TryParse или Convert."
        case "CS0117":
            return "Строка \(diagnostic.line): у типа нет такого члена. Проверь имя после точки по подсказкам."
        case "CS0120":
            return "Строка \(diagnostic.line): нужен объект. Обычный метод или поле нельзя вызывать через имя класса без new."
        case "CS0161":
            return "Строка \(diagnostic.line): метод обещал вернуть значение, но не все ветки делают return."
        case "CS1501", "CS1503", "CS7036":
            return "Строка \(diagnostic.line): аргументы вызова не подходят методу — число, типы или обязательный параметр. Сверь вызов с сигнатурой в подсказке."
        case "CS0165":
            return "Строка \(diagnostic.line): переменная используется до присвоения значения. Дай ей начальное значение при объявлении."
        case "CS0122":
            return "Строка \(diagnostic.line): член класса недоступен из-за private. Либо сделай его public, либо добавь публичный метод или свойство."
        case "CS1525":
            return "Строка \(diagnostic.line): неожиданный символ. Часто это лишняя скобка, запятая или пропущенный оператор перед ним."
        default:
            if diagnostic.message.contains("does not exist") || diagnostic.message.contains("не существует") {
                return "Строка \(diagnostic.line): имя не найдено. Проверь опечатку, using в начале файла и область видимости переменной."
            }
            if diagnostic.message.contains("Cannot implicitly convert") {
                return "Строка \(diagnostic.line): типы не совпадают. C# строгий: строку нельзя просто положить в int, нужно преобразование Parse или Convert."
            }
            return "Строка \(diagnostic.line): \(diagnostic.message). Прочитай ошибку справа налево: сначала что случилось, потом где."
        }
    }

    static func analyze(files: [SourcePayload], currentText: String, diagnostics: [DiagnosticItem]) -> TutorReport {
        let allText = files.map { $0.text }.joined(separator: "\n")
        let lines = currentText.components(separatedBy: "\n")
        var strengths: [String] = []
        var issues: [String] = []
        var hints: [String] = []
        var score = 100

        let errorCodes = diagnostics.filter { $0.severity == "Error" }.map { $0.code ?? "" }
        if errorCodes.contains("LOCAL003") {
            score -= 18
            issues.append("Повторяющаяся ошибка: пропущенная точка с запятой.")
            hints.append("Перед запуском пробеги глазами концы строк с вызовами методов: там почти всегда нужна ;")
        }
        if errorCodes.contains("LOCAL004") {
            score -= 18
            issues.append("Скобки () после namespace/class.")
            hints.append("Запомни пару: метод — Main(), класс и namespace — без скобок, сразу {.")
        }
        if errorCodes.contains("LOCAL001") {
            score -= 15
            issues.append("Несбалансированные скобки { }.")
            hints.append("Отступы — карта скобок: блок внутри метода должен быть сдвинут вправо.")
        }
        if diagnostics.isEmpty {
            strengths.append("Ошибок локального анализа нет — код компилируется по базовым правилам.")
        }

        if allText.contains("Console.WriteLine($\"") || allText.contains("Console.Write($\"") {
            strengths.append("Используешь интерполяцию строк — вывод читается как в настоящей игре.")
        }
        if allText.contains("TryParse") {
            strengths.append("TryParse вместо голого Parse — ввод пользователя не роняет программу.")
        }
        if allText.contains("foreach") {
            strengths.append("foreach для перебора коллекций — меньше шансов выйти за границу.")
        }
        if allText.contains("class ") && allText.contains("new ") {
            strengths.append("Классы и объекты уже в работе, а не только процедурный код.")
        }
        if allText.contains("enum ") {
            strengths.append("enum вместо магических чисел — состояния читаются по именам.")
        }

        let longLines = lines.filter { $0.count > 110 }.count
        if longLines > 0 {
            score -= min(10, longLines * 2)
            issues.append("Длинных строк больше 110 символов: \(longLines). На телефоне их трудно читать.")
            hints.append("Длинное условие разбей на переменные с именами: bool canAttack = ...;")
        }
        let tabLines = lines.filter { $0.hasPrefix("\t") }.count
        let spaceLines = lines.filter { $0.hasPrefix("    ") }.count
        if tabLines > 0 && spaceLines > 0 {
            score -= 6
            issues.append("Смешаны табы и пробелы в отступах.")
            hints.append("Выбери один стиль отступов: 4 пробела на уровень вложенности.")
        }
        if let regex = try? NSRegularExpression(pattern: #"\b(?:int|double|float|bool|string|var)\s+([a-z])\s*="#),
           regex.numberOfMatches(in: allText, range: NSRange(allText.startIndex..., in: allText)) >= 3 {
            score -= 6
            issues.append("Много однобуквенных переменных вне короткой математики.")
            hints.append("Имя переменной должно отвечать на вопрос «что это», а не «какая буква свободна».")
        }
        if let regex = try? NSRegularExpression(pattern: #"\bclass\s+([a-z][A-Za-z0-9_]*)"#),
           regex.firstMatch(in: allText, range: NSRange(allText.startIndex..., in: allText)) != nil {
            score -= 8
            issues.append("Имя класса со строчной буквы. В C# классы пишут PascalCase: Player, Enemy.")
        }
        if allText.contains("int.Parse(Console.ReadLine") {
            score -= 8
            issues.append("int.Parse прямо на вводе упадёт на буквах.")
            hints.append("Попробуй int.TryParse: он отвечает true/false вместо аварии.")
        }
        if allText.components(separatedBy: "Console.WriteLine").count > 8 && !allText.contains("void ") {
            hints.append("Много печати подряд: подумай, какой кусок повторяется и просится в метод.")
        }
        let methodBodies = LocalCSharp.parseClasses(files).values.flatMap { $0.methods.values }
        if let longest = methodBodies.max(by: { $0.body.components(separatedBy: "\n").count < $1.body.components(separatedBy: "\n").count }),
           longest.body.components(separatedBy: "\n").count > 35 {
            score -= 7
            issues.append("Метод \(longest.name) длиннее 35 строк — его трудно держать в голове.")
            hints.append("Длинный метод обычно делает несколько дел. Какое одно дело можно вынести?")
        }
        var depth = 0
        var maxDepth = 0
        for line in lines {
            depth += line.filter { $0 == "{" }.count
            maxDepth = max(maxDepth, depth)
            depth -= line.filter { $0 == "}" }.count
        }
        if maxDepth > 5 {
            score -= 6
            issues.append("Вложенность глубже пяти уровней — логику трудно читать.")
            hints.append("Много ступеней сразу. Какое условие внешнее, а что можно вынести в метод или ранний return?")
        }
        if let regex = try? NSRegularExpression(pattern: #"\b(if|while)\s*\([^)]*\b\d{2,}\b"#),
           regex.numberOfMatches(in: allText, range: NSRange(allText.startIndex..., in: allText)) >= 2 {
            hints.append("В условиях есть магические числа. Дай им имена: const double AttackRange = 2; — код станет объяснять сам себя.")
        }
        if hints.isEmpty {
            hints.append("Следующий шаг роста: вынеси повторяющуюся логику в метод или замени магические числа на enum.")
        }
        if strengths.isEmpty {
            strengths.append("Код уже структурирован файлами проекта — это база настоящей IDE-работы.")
        }

        let constructs = ["class ", "foreach", "List<", "Dictionary<", "enum ", "switch", "try", "Where(", "async", "interface "]
            .filter { allText.contains($0) }.count
        let level: String
        if constructs >= 6 { level = "уверенная база" }
        else if constructs >= 3 { level = "база растёт" }
        else { level = "старт" }

        let history = Dictionary(uniqueKeysWithValues: TutorHistory.errorCounts().map { ($0.code, $0.count) })
        if (history["LOCAL003"] ?? 0) >= 3 {
            hints.append("По истории точка с запятой — твоя самая частая ошибка (\(history["LOCAL003"] ?? 0) раз). Сделай паузу перед запуском и проверь концы строк.")
        }
        if (history["LOCAL004"] ?? 0) >= 2 {
            hints.append("Скобки после namespace/class повторялись в истории. Метод — со скобками, класс и namespace — без.")
        }
        let weakArea: String
        if errorCodes.contains("LOCAL003") || errorCodes.contains("LOCAL004") || (history["LOCAL003"] ?? 0) >= 3 { weakArea = "синтаксис" }
        else if issues.contains(where: { $0.contains("переменных") || $0.contains("PascalCase") }) { weakArea = "стиль" }
        else if !allText.contains("foreach") && !allText.contains("List<") { weakArea = "коллекции" }
        else if !allText.contains("class ") { weakArea = "ООП" }
        else if !allText.contains("TryParse") { weakArea = "ошибки" }
        else { weakArea = "методы" }
        let doneTaskIds = TutorHistory.doneTasks()
        let task = tasks.first { $0.area == weakArea && !doneTaskIds.contains($0.id) }
            ?? tasks.first { $0.area == weakArea }
            ?? tasks.first { !doneTaskIds.contains($0.id) }
            ?? tasks[0]

        return TutorReport(
            score: max(5, min(100, score)),
            level: level,
            strengths: strengths.map(sanitize),
            issues: issues.map(sanitize),
            hints: hints.map(sanitize),
            errorExplanations: diagnostics.prefix(6).map { sanitize(explain(diagnostic: $0)) },
            task: task
        )
    }
}

extension TutorAI {
    // Учебный ИИ не отдаёт готовое решение: длинные фрагменты кода
    // заменяются наводящим вопросом, короткие подписи остаются.
    static func sanitize(_ text: String) -> String {
        let semicolons = text.filter { $0 == ";" }.count
        let hasBody = text.range(of: #"\{[^}]*;[^}]*\}"#, options: .regularExpression) != nil
        let looksLikeSolution = text.contains("static void Main")
            || text.contains("class Program")
            || text.contains("namespace ")
            || semicolons > 2
            || (hasBody && semicolons >= 2)
            || text.components(separatedBy: "\n").count > 4
        if looksLikeSolution {
            return "Подумай сам: какая одна строка здесь главная, а что можно проверить запуском?"
        }
        return text
    }

    // Словарь показывает сигнатуру и форму, но не готовое тело метода:
    // `{ return x * 2; }` превращается в `{ /* твоё тело */ }`.
    static func dictionaryCode(_ text: String) -> String {
        var result = text
        if result.contains("get") && result.contains("set") {
            // Property shape stays visible, the checking expression does not.
            if let regex = try? NSRegularExpression(pattern: #"set\s*=>\s*[^;]+;"#) {
                result = regex.stringByReplacingMatches(
                    in: result,
                    range: NSRange(result.startIndex..., in: result),
                    withTemplate: "set => /* твоя проверка */;"
                )
            }
            return sanitize(result)
        }
        if let regex = try? NSRegularExpression(pattern: #"\{[^}]*;[^}]*\}"#) {
            result = regex.stringByReplacingMatches(
                in: result,
                range: NSRange(result.startIndex..., in: result),
                withTemplate: "{ /* твоё тело */ }"
            )
        }
        return sanitize(result)
    }
}

enum TutorHistory {
    private static let countsKey = "sharplab-tutor-error-counts"
    private static let doneKey = "sharplab-tutor-done-tasks"
    private static let lastSignatureKey = "sharplab-tutor-last-signature"
    private static let quizKey = "sharplab-tutor-quiz"
    private static let eventsKey = "sharplab-tutor-error-events-7d"

    static func record(diagnostics: [DiagnosticItem]) {
        let signature = diagnostics.map { "\($0.code ?? ""):\($0.line)" }.joined(separator: ",")
        guard UserDefaults.standard.string(forKey: lastSignatureKey) != signature else { return }
        UserDefaults.standard.set(signature, forKey: lastSignatureKey)
        var counts = UserDefaults.standard.dictionary(forKey: countsKey) as? [String: Int] ?? [:]
        var events = UserDefaults.standard.array(forKey: eventsKey) as? [[String: Any]] ?? []
        let cutoff = Date().addingTimeInterval(-7 * 24 * 3600).timeIntervalSince1970
        events.removeAll { (($0["t"] as? Double) ?? 0) < cutoff }
        for diagnostic in diagnostics where diagnostic.severity == "Error" {
            let code = diagnostic.code ?? "OTHER"
            counts[code, default: 0] += 1
            events.append(["code": code, "t": Date().timeIntervalSince1970])
        }
        UserDefaults.standard.set(counts, forKey: countsKey)
        UserDefaults.standard.set(events, forKey: eventsKey)
    }

    static func errorCounts() -> [(code: String, count: Int)] {
        let cutoff = Date().addingTimeInterval(-7 * 24 * 3600).timeIntervalSince1970
        let events = (UserDefaults.standard.array(forKey: eventsKey) as? [[String: Any]] ?? [])
            .filter { (($0["t"] as? Double) ?? 0) >= cutoff }
        if !events.isEmpty {
            var counts: [String: Int] = [:]
            for event in events {
                counts[(event["code"] as? String) ?? "OTHER", default: 0] += 1
            }
            return counts.map { (code: $0.key, count: $0.value) }.sorted { $0.count > $1.count }
        }
        let counts = UserDefaults.standard.dictionary(forKey: countsKey) as? [String: Int] ?? [:]
        return counts.map { (code: $0.key, count: $0.value) }.sorted { $0.count > $1.count }
    }

    static func doneTasks() -> Set<String> {
        Set(UserDefaults.standard.stringArray(forKey: doneKey) ?? [])
    }

    static func toggleTask(_ id: String) {
        var done = doneTasks()
        if done.contains(id) { done.remove(id) } else { done.insert(id) }
        UserDefaults.standard.set(Array(done), forKey: doneKey)
    }

    static func quizStats() -> [String: [Int]] {
        UserDefaults.standard.dictionary(forKey: quizKey) as? [String: [Int]] ?? [:]
    }

    static func recordQuiz(index: Int, known: Bool) {
        var stats = quizStats()
        var pair = stats["\(index)"] ?? [0, 0]
        pair[known ? 0 : 1] += 1
        stats["\(index)"] = pair
        UserDefaults.standard.set(stats, forKey: quizKey)
    }

    static func weakestQuizIndex(excluding current: Int, total: Int) -> Int {
        let stats = quizStats()
        var best = (current + 1) % max(1, total)
        var bestScore = Int.min
        for index in 0..<total where index != current {
            let pair = stats["\(index)"] ?? [0, 0]
            let score = pair[1] * 2 - pair[0]
            if score > bestScore {
                bestScore = score
                best = index
            }
        }
        return best
    }

    static func errorName(_ code: String) -> String {
        switch code {
        case "LOCAL003": return "Пропущенная точка с запятой"
        case "LOCAL004": return "Скобки после namespace/class"
        case "LOCAL001": return "Несбалансированные скобки"
        case "LOCAL002": return "Нет метода Main"
        case "LOCAL005": return "Неиспользуемая переменная"
        case "LOCAL006": return "Присваивание в условии"
        case "LOCAL007": return "Недостижимый код"
        case "LOCAL008": return "Пустой catch"
        case "LOCAL009": return "Точка с запятой после условия"
        case "LOCAL010": return "Деление на ноль"
        case "LOCAL011": return "Конструкция вне локального подмножества"
        case "LOCAL012": return "Неизвестное имя или член"
        default: return code
        }
    }
}

struct TutorView: View {
    let files: [SourcePayload]
    let currentText: String
    let diagnostics: [DiagnosticItem]
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""
    @State private var showHint2 = false
    @State private var done = TutorHistory.doneTasks()
    @State private var quizIndex = 0
    @State private var quizRevealed = false
    @State private var quizChoice: String?

    private let report: TutorReport

    init(files: [SourcePayload], currentText: String, diagnostics: [DiagnosticItem]) {
        self.files = files
        self.currentText = currentText
        self.diagnostics = diagnostics
        self.report = TutorAI.analyze(files: files, currentText: currentText, diagnostics: diagnostics)
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Твой код сейчас") {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Оценка стиля: \(report.score) / 100").font(.headline)
                            Text("Уровень: \(report.level)").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "brain.head.profile").font(.title2).foregroundStyle(.green)
                    }
                    ForEach(report.strengths, id: \.self) { item in
                        Label(item, systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    }
                    ForEach(report.issues, id: \.self) { item in
                        Label(item, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                    }
                }
                if !report.errorExplanations.isEmpty {
                    Section("Ошибки простым языком") {
                        ForEach(report.errorExplanations, id: \.self) { item in
                            Text(item).font(.subheadline)
                        }
                    }
                }
                Section("Подсказки") {
                    ForEach(report.hints, id: \.self) { item in
                        Label(item, systemImage: "lightbulb.fill").foregroundStyle(.yellow)
                    }
                }
                Section("План на сегодня") {
                    Label("1. Исправь первую ошибку из панели Проблем и объясни себе её причину вслух.", systemImage: "1.circle.fill")
                    Label("2. Сделай мини-задачу ниже без готового кода: сначала план словами, потом код.", systemImage: "2.circle.fill")
                    Label("3. Открой словарь по теме, где ошибся, и ответь на вопрос «Подумай».", systemImage: "3.circle.fill")
                }
                Section("Мини-задача по слабому месту") {
                    Text(report.task.title).font(.headline)
                    Text(report.task.goal).font(.subheadline)
                    Text("Подсказка: \(report.task.hint1)").font(.footnote).foregroundStyle(.secondary)
                    if showHint2 {
                        Text("Ещё подсказка: \(report.task.hint2)").font(.footnote).foregroundStyle(.secondary)
                    } else {
                        Button("Нужна ещё подсказка") { showHint2 = true }
                    }
                    Text("Проверка себя: \(report.task.check)").font(.footnote).foregroundStyle(.secondary)
                    Button(done.contains(report.task.id) ? "Задача выполнена ✓" : "Отметить выполненной") {
                        TutorHistory.toggleTask(report.task.id)
                        done = TutorHistory.doneTasks()
                    }
                    .foregroundStyle(done.contains(report.task.id) ? .green : .accentColor)
                }
                Section("История ошибок и прогресс") {
                    let counts = TutorHistory.errorCounts()
                    if counts.isEmpty {
                        Text("Ошибок в истории пока нет. Так держать.").foregroundStyle(.secondary)
                    } else {
                        ForEach(counts, id: \.code) { item in
                            HStack {
                                Text(TutorHistory.errorName(item.code))
                                Spacer()
                                Text("\(item.count)").monospacedDigit().foregroundStyle(.secondary)
                            }
                        }
                    }
                    Text("Выполнено мини-задач: \(done.count) из \(TutorAI.tasks.count)")
                        .font(.subheadline.weight(.semibold))
                }
                quizSection
                patternsSection
                dictionarySection
            }
            .navigationTitle("Учебный ИИ")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Готово") { dismiss() }
                }
            }
        }
    }
    private var quizSection: some View {
        Section("Проверка себя") {
            let item = TutorAI.quiz[quizIndex % TutorAI.quiz.count]
            Text(item.question).font(.headline)
            ForEach(TutorAI.quizChoices(index: quizIndex), id: \.self) { choice in
                Button {
                    quizChoice = choice
                    quizRevealed = true
                    TutorHistory.recordQuiz(index: quizIndex % TutorAI.quiz.count, known: choice == item.answer)
                } label: {
                    HStack {
                        Text(choice).font(.subheadline).multilineTextAlignment(.leading)
                        Spacer()
                        if quizRevealed && choice == item.answer {
                            Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                        } else if quizRevealed && choice == quizChoice {
                            Image(systemName: "xmark.circle.fill").foregroundStyle(.red)
                        }
                    }
                }
                .disabled(quizRevealed)
                .foregroundStyle(quizRevealed && choice == item.answer ? .green : .primary)
            }
            if quizRevealed {
                Text("Ответ: \(item.answer)").font(.subheadline.weight(.bold)).foregroundStyle(.green)
                Text(item.why).font(.footnote).foregroundStyle(.secondary)
            } else {
                Text("Сначала ответь сам вслух, потом открывай.").font(.footnote).foregroundStyle(.secondary)
            }
            if quizRevealed {
                let stats = TutorHistory.quizStats()
                let known = stats.values.reduce(0) { $0 + ($1.first ?? 0) }
                let unknown = stats.values.reduce(0) { $0 + ($1.dropFirst().first ?? 0) }
                if known + unknown > 0 {
                    Text("По квизу: знал \(known), не знал \(unknown). Следующий вопрос подбирается по слабому месту.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            HStack {
                Button(quizRevealed ? "Скрыть ответ" : "Показать ответ") { quizRevealed.toggle() }
                Spacer()
                Button("Следующий вопрос") {
                    quizIndex = TutorHistory.weakestQuizIndex(excluding: quizIndex % TutorAI.quiz.count, total: TutorAI.quiz.count)
                    quizRevealed = false
                    quizChoice = nil
                }
            }
        }
    }

    private var patternsSection: some View {
            Section("Паттерны для твоей игры") {
                ForEach(TutorAI.patterns, id: \.name) { pattern in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(pattern.name).font(.headline)
                        Text(TutorAI.sanitize(pattern.idea)).font(.footnote)
                        Text("Подумай: \(pattern.question)").font(.footnote).foregroundStyle(.blue)
                    }
                    .padding(.vertical, 2)
                }
            }
    }

    private var dictionarySection: some View {
            Section("Словарь C#") {
                TextField("Поиск: класс, цикл, List...", text: $search)
                    .autocorrectionDisabled()
                ForEach(TutorAI.knowledge.filter {
                    search.isEmpty || $0.term.localizedCaseInsensitiveContains(search) || $0.explanation.localizedCaseInsensitiveContains(search)
                }, id: \.term) { item in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.term).font(.headline)
                        Text(TutorAI.dictionaryCode(item.signature)).font(.caption.monospaced()).foregroundStyle(.green)
                        Text(item.explanation).font(.footnote)
                        Text("Форма: \(TutorAI.dictionaryCode(item.example))").font(.caption.monospaced()).foregroundStyle(.secondary)
                        Text("Частая ошибка: \(item.mistake)").font(.footnote).foregroundStyle(.orange)
                        Text("Подумай: \(item.question)").font(.footnote).foregroundStyle(.blue)
                    }
                    .padding(.vertical, 2)
                }
            }
    }
}

struct DocumentationView: View {
    @State private var search = ""

    var body: some View {
        List {
            Section {
                TextField("Поиск документации", text: $search).autocorrectionDisabled()
            }
            ForEach(LocalCSharp.documentation.filter {
                search.isEmpty || $0.title.localizedCaseInsensitiveContains(search) || $0.text.localizedCaseInsensitiveContains(search)
            }, id: \.title) { item in
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.title).font(.headline.monospaced()).lineLimit(1)
                    Text(item.signature).font(.caption.monospaced()).foregroundStyle(.secondary).lineLimit(2)
                    Text(item.text).font(.footnote)
                }
            }
        }
        .navigationTitle("Документация C#")
    }
}

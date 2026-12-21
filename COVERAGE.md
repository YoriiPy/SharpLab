# SharpLab C# coverage checklist

Thematic checklist only. No book text is copied into the app or repository.

## Basics
- Variables, types, operators, if/else, switch, loops: local interpreter yes
- Methods, parameters, return, params and optional parameters: local yes
- Strings and interpolation: yes, expanding
- Constants int/long/double MaxValue/MinValue, NaN/Infinity, string.Empty: local yes
- char.IsDigit/IsLetter/ToUpper, Convert.ToInt64/ToChar: local yes
- Environment.MachineName/UserName/OSVersion/ProcessorCount/NewLine: local yes
- Arrays: yes

## OOP
- Classes, objects, fields, custom/auto properties, expression-bodied members, constructors: local yes
- Inheritance, virtual/override: partial
- Interfaces with LOCAL013 implementation check, struct value copy, base method/ctor, is/as: local yes
- Abstract, static, enum: partial
- Generics: List/Dictionary/HashSet/Queue/Stack partial

## Collections
- List, Dictionary, HashSet, Queue, Stack: local yes
- LINQ Where/Select/OrderBy/Any/All/First/Sum/Average/Min/Max/Count: local yes

## Exceptions
- try/catch/finally/throw: local partial, propagation through methods still limited

## Files, threads, async
- File IO and threads: server run only, not local sandbox
- async/await, Task.Delay: local simplified synchronous form
- Web and Entity Framework: server topics, not local iPhone execution

## Compiler modes
- Local bytecode VM for supported subset, automatic
- Server Roslyn compiler with JIT in sandbox, automatic

## Remaining
- AST interpreter, collection reference semantics (List/Dictionary aliasing), exception propagation edges, interfaces implementation checks
- Overloads by arity/type and static field storage: local yes (8.11.0)
- Unknown name/member diagnostics LOCAL012: local yes (8.11.0)

## 8.x additions
- Vec3 learning vector: local yes, not UnityEngine
- Stop button for local VM and server run: yes
- Hardware keyboard Cmd+R/S/F, Cmd+/, Cmd+D, Cmd+Shift+K: yes
- Custom theme JSON by token role: yes

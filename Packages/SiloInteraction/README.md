# SiloInteraction

Пакет связывает интерактивные компоненты [SiloComponents](../SiloComponents) с приложением. В SwiftPM добавьте локальный пакет `Packages/SiloInteraction` и выберите нужные продукты.

- `SiloInteraction` описывает события, выбор цели и жизненный цикл жеста. Работает с Foundation и `SiloComponents`, без SwiftUI, Metal и ZeroKit.
- `SiloSwiftUI` предоставляет `SiloInteractionLayer` для системного ввода, фокуса, жестов и accessibility. Для отрисовки подключите отдельно `SiloCanvas` или `SiloZeroKit`.

## Путь события

Один вызов `SiloLayout` строит визуальную сцену и видимые области взаимодействия. Обе части используют одну систему координат. Обновление состояния запускает следующую компоновку.

```text
Состояние страницы → SiloLayout ┬─ scene   → Canvas или ZeroKit → кадр
                               └─ targets → SiloInteractionLayer
                                                ↓
Состояние страницы ← обработчик страницы ← SiloEvent
```

| Событие | Кто отправляет | Что получает приложение |
|---|---|---|
| `activate(id:)` | Кнопка, в том числе через accessibility | ID команды |
| `focusChanged(id:)` | Хост после изменения клавиатурного фокуса | ID кнопки, поля или списка. При выходе — `nil` |
| `textChanged(id:value:)` | Редактор текста | Новое значение поля целиком |
| `submit(id:)` | Системная клавиатура | ID подтверждённого поля |
| `adjust(id:direction:)` | Стрелки или действие accessibility для списка | Один шаг `increment` или `decrement` |
| `drag(id:value:)` | Распознанный жест | Фаза, видимый прямоугольник, начало и смещение в pt |

ID стабилен для одной команды и уникален в пределах текущей компоновки. Префикс `identifierPrefix` меняет только `accessibilityIdentifier`. ID в событии остаётся прежним. Смысл команды, значение поля, единицы прокрутки и переходы между экранами определяет приложение.

## SwiftUI

В этом примере кнопка передаёт фокус полю. При подтверждении хост снимает фокус. Состояние поля возвращается в компоновку целиком, включая вставку и удаление текста.

```swift
import SiloCanvas
import SiloComponents
import SiloInteraction
import SiloSwiftUI
import SwiftUI

struct SearchPanel: View {
    @State private var query = ""
    @FocusState private var focus: String?

    var body: some View {
        let layout = SiloLayout(size: CGSize(width: 320, height: 44)) {
            SiloHStack(spacing: 8) {
                SiloTextField("Name", id: "query", value: query, focused: focus == "query")
                SiloButton("FIND", id: "find").frame(width: 72)
            }
        }
        ZStack(alignment: .topLeading) {
            SiloSurface(scene: layout.scene(focusedOn: focus))
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            SiloInteractionLayer(
                targets: layout.targets, focus: $focus,
                submitLabel: .search, text: { _ in query },
                handleEvent: { event in
                    switch event {
                    case .activate("find"): return .focus("query")
                    case .textChanged("query", let value): query = value
                    case .submit("query"): return .focus(nil)
                    default: break
                    }
                    return .none
                }
            )
            .focusEffectDisabled()
        }
        .frame(width: layout.scene.size.width, height: layout.scene.size.height)
    }
}
```

Для Metal замените `SiloSurface` на `SiloMetalSurface` из `SiloZeroKit`. При масштабировании применяйте преобразование ко всему `ZStack`. Для каждой поверхности выделите свой `@FocusState`. Когда полей несколько, возвращайте значение по переданному ID в `text`. Для списка передайте в `scrollValue` доступное описание видимого диапазона.

В [Judicial](../../Demo/SiloDemo/pages/judicial/ui/JudicialPage.swift) запрос фокуса и факт его получения разделены. Кнопка поиска возвращает эффект `.focus("query")`. Хост записывает его в `@FocusState`, а меню закрывается при получении `.focusChanged("query")`. Фокус клавиатуры и фокус VoiceOver независимы.

## Клавиатура и фокус

`SiloInteractionMap.focusTarget(from:moving:)` следует порядку объявления видимых целей, включая частично обрезанные строки и прокручиваемые области. Из `nil` направление `.forward` выбирает первую цель, `.backward` — последнюю. Для исчезнувшего ID, пустой поверхности и при выходе за край результат равен `nil`.

| Клавиша | Действие в активной поверхности |
|---|---|
| Tab / Shift+Tab | Следующая или предыдущая цель. На границе управление возвращается системе |
| Пробел / Return | Активировать кнопку. В текстовом поле работают системный ввод и подтверждение |
| ↓ / ↑ | Сдвинуть список с фокусом на один шаг |
| Клавиши из `shortcuts` | Активировать видимую кнопку по ID. В Judicial цифры работают на экране ввода кода |

Вход на поверхность со стороны другого контрола определяет система. Внутри поверхности `SiloInteractionLayer` обрабатывает нажатия без Command, Control и Option. Одноклавишные команды приложения не перехватывают ввод в поле.

Обработчик `handleEvent` возвращает `SiloEventResult`. Вариант `.none` оставляет фокус на месте, `.focus(id)` запрашивает цель в новой компоновке, `.focus(nil)` снимает фокус. Для простого наблюдения остаётся `onEvent` без возвращаемого значения. При выходе из редактора и смене экрана адаптер дожидается освобождения фокуса SwiftUI и проверяет, что новая цель существует. Промежуточный сброс при передаче фокуса остаётся внутри адаптера.

`layout.scene(focusedOn:)` добавляет янтарные уголки в пределах видимой части цели. Геометрия и hit testing остаются прежними. При использовании этого индикатора можно отключить стандартную подсветку через `.focusEffectDisabled()`. Для экранов с динамическим составом кнопок стройте сцену по последнему `focusChanged`, как в [JudicialInteraction](../../Demo/SiloDemo/pages/judicial/model/JudicialInteraction.swift).

## Выбор цели без SwiftUI

```swift
import Foundation
import SiloComponents
import SiloInteraction

let layout = SiloLayout(size: CGSize(width: 200, height: 88)) {
    SiloScrollView("Records", id: "records") {
        SiloVStack {
            for id in ["a", "b", "c"] {
                SiloButton("Open", id: id).frame(height: 44)
            }
        }
    }
}
let map = SiloInteractionMap(targets: layout.targets)
precondition(map.focusTarget(from: nil, moving: .forward)?.id == "a")
precondition(map.focusTarget(from: "a", moving: .forward)?.id == "b")
let point = CGPoint(x: 20, y: 60)
let row = map.hitTest(point, for: .control)
precondition(row?.id == "b")
precondition(map.activation(of: "b") == .activate(id: "b"))
precondition(map.hitTest(point, for: .scroll)?.id == "records")
```

Передавайте `layout.targets` целиком в исходном порядке. Координаты касания переведите в логические точки сцены. Карта учитывает обрезку и рассматривает верхнюю область первой. При касании строки `.control` возвращает строку, `.scroll` — ближайший прокручиваемый контейнер. Отдельная кнопка поверх списка перекрывает его. Повторяющиеся ID попадают в `duplicateIDs`. Карта исключает их вместе с содержимым неоднозначных контейнеров. Команда для исчезнувшей цели или чужой роли возвращает `nil`.

### Перетаскивание

1. Сохраните один `SiloDragSession` на каждый распознаватель. Передавайте актуальную карту в `changed(from:translation:in:)`. Первый образец выбирает список по начальной точке и отправляет `began`. Смещение уже может быть ненулевым.
2. В `changed` смещение отсчитывается от начала жеста. Прибавляйте его к позиции на момент захвата. Выход за границу и смена видимых строк сохраняют захват.
3. При обновлении разметки вызывайте `reconcile(in:)`. Исчезновение цели, смена роли, родителя или видимого прямоугольника дают один `cancelled`. До завершения жеста другой список его не получит.
4. При отпускании вызовите `ended(translation:in:)` с последним смещением, при системной отмене — `cancel()`. Обработчик страницы решает, как завершить прокрутку. [JudicialInteraction](../../Demo/SiloDemo/pages/judicial/model/JudicialInteraction.swift) выравнивает позицию по ближайшей строке.

`SiloInteractionLayer` выполняет эти шаги для одного жеста прокрутки. Первая версия поддерживает кнопки, однострочные поля и вертикальные списки. Инерция и озвучивание статического содержимого сцены пока остаются за пределами адаптера.

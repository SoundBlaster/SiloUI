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
| `pressChanged(id:)` | Касание видимой кнопки | ID нажатой кнопки. При отпускании или отмене — `nil` |
| `interruptScroll(id:)` | Касание движущегося списка | ID области, в которой нужно остановить инерцию |
| `focusChanged(id:)` | Хост после изменения клавиатурного фокуса | ID кнопки, поля или списка. При выходе — `nil` |
| `textChanged(id:value:)` | Редактор текста | Новое значение поля целиком |
| `submit(id:)` | Системная клавиатура | ID подтверждённого поля |
| `adjust(id:direction:)` | Стрелки или действие accessibility для списка | Один шаг `increment` или `decrement` |
| `drag(id:value:)` | Перетаскивание, трекпад или колесо мыши | Источник, фаза, видимый прямоугольник, начало и смещение в pt, скорость отпускания в pt/s |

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
    @State private var pressedID: String?
    @FocusState private var focus: String?

    var body: some View {
        let layout = SiloLayout(size: CGSize(width: 320, height: 44)) {
            SiloHStack(spacing: 8) {
                SiloTextField("Name", id: "query", value: query, focused: focus == "query")
                SiloButton("FIND", id: "find").frame(width: 72)
            }
        }
        ZStack(alignment: .topLeading) {
            SiloSurface(scene: layout.scene(focusedOn: focus, pressed: pressedID))
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            SiloInteractionLayer(
                targets: layout.targets, focus: $focus,
                submitLabel: .search, text: { _ in query },
                handleEvent: { event in
                    switch event {
                    case .pressChanged(let id): pressedID = id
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

## Выбор цели и жест без SwiftUI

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
var press = SiloPressSession()
precondition(press.began(at: point, in: map) == .pressChanged(id: "b"))
precondition(press.end() == .pressChanged(id: nil))

var drag = SiloDragSession()
let distance = CGSize(width: 0, height: -11)
_ = drag.changed(from: point, translation: distance, in: map)
let speed = CGSize(width: 0, height: -220)
if case let .drag("records", sample) = drag.ended(translation: distance, velocity: speed, in: map) {
    let motion = SiloRowDeceleration(position: -sample.translation.height / 44,
                                     velocity: -sample.velocity.height / 44, limit: 1)
    precondition(motion?.destination == 1)
    precondition(motion?.position(at: 1) == 1)
} else {
    preconditionFailure("Missing drag")
}
```

Передавайте `layout.targets` целиком в исходном порядке. Координаты касания переведите в логические точки сцены. Карта учитывает обрезку и рассматривает верхнюю область первой. При касании строки `.control` возвращает строку, `.scroll` — ближайший прокручиваемый контейнер. Отдельная кнопка поверх списка перекрывает его. Повторяющиеся ID попадают в `duplicateIDs`. Карта исключает их вместе с содержимым неоднозначных контейнеров. Команда для исчезнувшей цели или чужой роли возвращает `nil`.

### Нажатие

`pressChanged` управляет только внешним видом. Команду выполняйте по `activate`. При переходе от нажатия к перетаскиванию хост снимает подсветку. Клавиатурный фокус при этом может оставаться на другой кнопке. Заливка и левая кромка ограничены видимой частью кнопки и исчезают сразу, даже в режиме `Beam`. [Пример нажатой строки в Judicial](../../Previews/JudicialPressed.png).

Собственный хост передаёт начало касания в `SiloPressSession.began(at:in:deceleratingID:)`, смену карты в `reconcile(in:)`, отпускание, отмену или начало прокрутки в `end()`. Если сессия вернула `interruptScroll`, это касание не должно активировать кнопку под пальцем.

### Перетаскивание

1. Сохраните один `SiloDragSession` на каждый распознаватель. Передавайте актуальную карту в `changed(from:translation:in:)`. Первый образец выбирает список по начальной точке и отправляет `began`. Смещение уже может быть ненулевым.
2. В `changed` смещение отсчитывается от начала жеста. Прибавляйте его к позиции на момент захвата. Выход за границу и смена видимых строк сохраняют захват.
3. При обновлении разметки вызывайте `reconcile(in:)`. Исчезновение цели, смена роли, родителя или видимого прямоугольника дают один `cancelled`. До завершения жеста другой список его не получит.
4. При отпускании вызовите `ended(translation:velocity:in:)` с последним смещением и скоростью пальца в pt/s. Пропущенная или некорректная скорость даёт `.zero`. При системной отмене вызовите `cancel()`.

`SiloInteractionLayer` выполняет эти шаги для каждого распознавателя. Если у вас есть исчерпывающий `switch` по `SiloEvent`, добавьте обработку `pressChanged` и `interruptScroll`.

### Трекпад и мышь

На iPad и Mac в режиме Designed for iPad `SiloInteractionLayer` выбирает список под указателем в начале прокрутки. Фокус и предварительное нажатие не требуются. Для прокрутки двумя пальцами или колёсиком `drag.source` равен `.indirectScroll`. Применяйте смещение к содержимому даже над полосой прокрутки. Захватывайте ползунок только при `drag.source == .direct`. В конце прокрутки адаптер передаёт нулевую скорость, чтобы приложение не добавляло инерцию повторно.

Для отдельной области SwiftUI без карты целей доступен модификатор `.siloPointerScroll`. Он передаёт фазу, исходную точку указателя и суммарное смещение в локальных координатах. Пример пересчёта в строки с учётом масштаба есть в [RecordComparison](../../Demo/SiloDemo/widgets/record-comparison/ui/RecordComparison.swift).

### Инерция по строкам

1. После `ended` примените последнее смещение. Для вертикального списка переведите скорость пальца в строки в секунду через `-drag.velocity.height / rowHeight`. Передайте текущую позицию, эту скорость и максимальную целую позицию в `SiloRowDeceleration(position:velocity:limit:)`. Например, для 18 записей и 8 видимых строк `limit` равен 10.
2. При скорости меньше трёх строк в секунду или отсутствии пути модель вернёт `nil`. В этом случае можно сразу округлить позицию. При быстром свайпе модель рассчитывает торможение до целой строки. Вызов `position(at:)` принимает время с момента отпускания в секундах. При достижении `duration` зафиксируйте последнюю позицию и остановите обновления.
3. На время движения укажите `deceleratingID` в `SiloInteractionLayer`. Первое касание в этой области даёт `interruptScroll` и не открывает строку. Сбросьте инерцию и передайте `nil`. Следующий тап снова активирует кнопку. При изменении состава списка или размеров области также остановите движение.

[JudicialInteraction](../../Demo/SiloDemo/pages/judicial/model/JudicialInteraction.swift) применяет эту модель к реестру и журналу. [JudicialPage](../../Demo/SiloDemo/pages/judicial/ui/JudicialPage.swift) подключает `CADisplayLink` только на время торможения. Ползунок, шаги клавиатуры и VoiceOver работают без инерции. При `Reduce Motion` и в режиме `Instant` палец управляет прокруткой напрямую, а отпускание сразу выравнивает позицию.

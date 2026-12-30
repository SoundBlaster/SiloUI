# SiloUI

Последний релиз [0.2.0](https://github.com/SoundBlaster/SiloUI/releases/tag/v0.2.0) · В разработке [0.3 · Взаимодействие](Packages/SiloInteraction/README.md) · [Состояние CI](https://github.com/SoundBlaster/SiloUI/actions/workflows/ci.yml)

Библиотека векторного интерфейса для iPhone, iPad и Mac. Демо построено на FSD-iOS. Графические пакеты подключаются через SwiftPM. В демо четыре вкладки — интерактивный каталог Judicial, сравнение карточек Record, уведомление Mail и исследование эффектов Pilot.

## Как попробовать

Откройте [SiloDemo.xcodeproj](Demo/SiloDemo.xcodeproj) в Xcode с поддержкой Swift tools 6.1 или новее. Выберите схему `SiloDemo` и симулятор iPhone или iPad с iOS 17 или новее. Xcode загрузит закреплённую ревизию ZeroKit из GitHub. Проект, схема и `Package.resolved` входят в репозиторий. Генерировать проект для первого запуска не требуется.

По умолчанию открывается Record. Аргумент `--judicial` запускает каталог, `--pilot` открывает сравнение Canvas и Metal. [Результаты проверки ProMotion и повторяемый тест прокрутки](Performance.md).

### Нативное приложение macOS

В macOS-приложении подключите продукты `SiloCore` и `SiloZeroKit`. Передайте готовую сцену в `SiloMetalSurface(scene: scene)` и задайте размер через SwiftUI. На Mac поверхность использует AppKit и `ZeroKitMac`, на iOS — UIKit и `ZeroKitIOS`. Обе версии принимают один список команд рисования. Системные поля ввода и обработчики событий остаются у приложения.

### Компоненты в существующем кадре ZeroKit

Создайте один `SiloSceneRenderer` на страницу и передайте ему текущий `RenderContext`.
Для подписей можно задать собственный обработчик `drawText`, например для настройки базовой линии.
Используйте одну и ту же `SiloScenePlacement` для отрисовки и hit testing.
Смещение и обрезка задаются в точках окна. Масштаб дисплея учитывает ZeroKit.

```swift
// В buildScene контроллера страницы, где layout содержит кнопки SiloUI.
let placement = SiloScenePlacement(origin: panel.origin, clip: panel)
renderer.draw(layout.scene, into: ctx, placement: placement, textures: canvas.sharedTexturePool)
for target in layout.targets where target.role == .button {
    guard let rect = placement.visibleRect(target.frame) else { continue }
    ctx.registerHit(HitRegion(id: target.id, rectPt: rect, role: .button, label: target.label))
}
```

Результат входит в общую сцену окна. Фон, эффекты, фокус и действия остаются у контроллера страницы.

### Списки с переменной высотой

Для длинных документов в существующем ZeroKit canvas используйте
`SiloVirtualList` из `SiloZeroKit`. Список хранит индекс высот `VirtualListLayout`.
Состояние жестов и инерции остаётся в `ScrollAxisState` приложения. Вызовите
`rebuild(heights:)` при смене данных или ширины колонки. В `prepare` передайте
высоту видимой области и функцию измерения. Для строки с готовой разметкой
верните `nil`. Если уточнение высот откроет новые строки, список измерит их
в том же кадре. На каждую строку приходится максимум один вызов за проход.
`overscan` задаёт дополнительную область в точках по обе стороны окна.

```swift
var list = SiloVirtualList()
var axis = ScrollAxisState()
list.rebuild(heights: Array(repeating: 64, count: 10_000))
let range = list.prepare(axis: &axis, viewport: 480, target: 8_000,
                         measure: { index in index.isMultiple(of: 2) ? 60 : 78 })
for index in range {
    let y = list.layout.topY(for: index) - axis.offset
    // Передайте y в локальную разметку видимой строки.
}
```

По умолчанию `target` прокручивает список до ближайшей позиции с видимой целью.
С `inset` хост после измерения целевой строки возвращает смещение внутри неё.
При изменении ширины храните ID объекта и позицию в исходном тексте, находите
новую строку и выравнивайте её по верхней границе. При достижении края
списка итоговый offset ограничивается диапазоном оси.

`SiloScrollBar` из `SiloComponents` рисует ползунок без целей ввода. Передайте
ему длину трека, объём содержимого, высоту окна и смещение в точках. Для
коротких списков он скрывается. `SiloScrollView` использует ту же геометрию.

### SiloDemo на Mac с Apple silicon

Выберите в Xcode **My Mac (Designed for iPad)**, укажите свою команду в **Signing & Capabilities** и запустите **Product → Run**. В [этом режиме](https://developer.apple.com/documentation/apple-silicon/running-your-ios-apps-in-macos) macOS запускает подписанное iPad-приложение. Сохраняются SwiftUI, UIKit, Canvas и Metal через `ZeroKitIOS`. Сама цель `SiloDemo` использует iOS SDK.

Для своего приложения подключите пакеты к iOS-target, включите iPad в **Supported Destinations** и оставьте `SUPPORTS_MAC_DESIGNED_FOR_IPHONE_IPAD = YES`. Пример настроек хранится в [project.yml](Demo/project.yml).

Наведите указатель на строки и прокрутите их двумя пальцами на трекпаде или колёсиком мыши. Кликать в список для этого не нужно. В `Judicial` так прокручиваются каталог и журнал открытого досье, в `Record` — обе версии журнала синхронно. Ползунок по-прежнему можно перетаскивать с нажатой кнопкой мыши.

### Judicial · архив

Выберите запись или найдите `Ellis`. Фильтр по уровням и сортировка раскрываются под полем поиска. Список можно прокручивать пальцем и перелистывать кнопками. Тестовый код **142061** открывает досье. Это имитация интерфейса на локальных вымышленных данных. При закрытии карточки запрос и положение списка сохраняются.

На Mac щёлкните в поле поиска, на iPad с аппаратной клавиатурой нажмите Tab. Если первое нажатие активировало окно, нажмите Tab ещё раз. Введите `ellis` и нажмите Tab. Фокус перейдёт к кнопке очистки, запрос сохранится. Пробел очистит поле и вернёт все 18 записей.

Tab и Shift+Tab перемещают янтарные уголки между элементами. Пробел или Return открывает запись. Введите `142061` цифрами, прокрутите журнал клавишами ↓ и ↑, затем нажмите Tab и пробел для закрытия досье. Фокус вернётся на выбранную запись.

В широком окне слева остаётся список, справа видна разбивка результатов по уровням. Выберите запись, чтобы открыть справа клавиатуру, а затем досье. Измените размер окна или поверните iPad. Число строк в каталоге и журнале зависит от высоты окна.

Снимки 0.3 с симулятора iPad Pro 11″ · [Альбомная ориентация](Previews/JudicialPadLandscape.png) · [Портретная ориентация](Previews/JudicialPadPortrait.png) · [Досье](Previews/JudicialPadDossier.png)

Снимки 0.3 с симулятора iPhone Air · [Фокус в журнале](Previews/JudicialLogFocus.png) · [Возврат к записи](Previews/JudicialFocus.png) · [Нажатая строка](Previews/JudicialPressed.png)

Снимки 0.2 с симулятора iPhone Air · [Каталог](Previews/JudicialDirectory.png) · [После поворота](Previews/JudicialWide.png) · [Клавиатура](Previews/JudicialKeypad.png) · [Досье](Previews/JudicialDetail.png)

### Pilot · Canvas и ZeroKit

Нажмите `Change status`, чтобы увидеть, как луч обходит рамку и рисует галочку. Canvas показывает конечную форму. До перезапуска приложения две настройки действуют на всех вкладках.

- `Lines` регулирует горизонтальные полосы в светлых буквах на обеих поверхностях. По умолчанию выставлено 70%. При 0% текст гладкий. Тёмные подписи на ярких плашках остаются сплошными.
- `Beam` включает прорисовку контуров в Metal, `Persistence` оставляет только затухание, `Instant` отключает оба временных эффекта. Reduce Motion включает мгновенный вывод.

Ползунок `Glow` управляет свечением текущего примера. В `Judicial` откройте фильтр или запись, в `Record` нажмите `Replay`. В `Mail` луч проходит по угловым меткам при остановке панели. Ввод, текст и прокрутка обновляются сразу.

[Настройки Pilot](Previews/PilotLines.png) · [Клавиатура на Air во время прохода](Previews/KeypadBeamAir.png) · [После прохода](Previews/KeypadSettledAir.png) · [Полосы в каталоге](Previews/JudicialLinesAir.png)

Зафиксирована ревизия [ZeroKit v1.3.0](https://github.com/OskarGroth/ZeroKit/releases/tag/v1.3.0) `dadcfa817cd9a178bb9eadd5e858d3722038f820`.

### Record · карточка

Переключатель `Canvas / ZeroKit` сохраняет положение журнала, плотность и свечение. Оба движка получают одну сцену с портретом, счётчиком, рамкой и журналом. Metal рисует всю карточку на одной поверхности. [Замер на iPhone Air](Performance.md).

![Кадр Metal с iPhone Air](Previews/RecordAirMetal.png)

1. Потяните текст журнала или его правый ползунок в любой из двух карточек. Стрелки на экране и клавиатуре сдвигают обе панели на одну запись.
2. Нажмите `Replay`. Из начального положения журнал делает десять шагов с паузами из [записи 11](References/Motion.md#11--прокрутка-внутри-карточки). При шести строках видимая область переходит с 01–06 на 11–16. Ручная прокрутка прерывает повтор.
3. Сравните [шесть строк](Previews/Record.png) и [четыре более крупные строки](Previews/RecordSpacious.png). Уменьшите `Glow` до нуля и проверьте читаемость дат и разделителей.

### Mail · уведомление

Переключатель `Canvas / ZeroKit` меняет renderer и сохраняет текущую фазу. Обе версии получают один и тот же `MessageScene`. В ZeroKit линии и штриховка рисуются GPU-примитивами. Glow создаётся размытием копии собранного кадра и наложением поверх него с режимом screen. На крупных переходах и тексте эффекты с историей отключены. Фактура внутри штрихов отличается от Canvas.

1. Нажмите `Replay`, чтобы повторить раскрытие с начала. Нажатие на любую из панелей меняет направление у обеих. `Pause` останавливает, `Play` продолжает движение.
2. Перемещайте `Transition` или выберите `Header`, `Panel`, `Message`. [Сравните](Previews/Landscape.png) яркость при разных значениях `Glow` на [промежуточном кадре](Previews/Transition.png).
3. Включите `Instant`, чтобы переходы завершались сразу. Режим также включается при системном Reduce Motion. Положение ползунка можно выбирать вручную.

## Как устроено

| SwiftPM-пакет | Назначение |
|---|---|
| [SiloCore](Packages/SiloCore) | Список примитивов, палитра и интенсивность штрихов |
| [SiloCanvas](Packages/SiloCanvas) | Отрисовка сцены через SwiftUI Canvas с регулируемым свечением |
| [SiloZeroKit](Packages/SiloZeroKit) | Metal-поверхность, компоновка глифов, текстуры и ореол |
| [SiloPhosphor](Packages/SiloPhosphor) | Выборочное послесвечение, возбуждение и проход луча |
| [SiloComponents](Packages/SiloComponents) | Стеки, выравнивание, отступы, панели, текст, кнопки, поля, прогресс и прокрутка |
| [SiloInteraction](Packages/SiloInteraction) | Модель событий, hit testing, клавиатурный фокус и инерция прокрутки. В том же пакете доступен адаптер `SiloSwiftUI` для нативного ввода |
| [JudicialFeature](Demo/LocalPackages/JudicialFeature) | Каталог, поиск, сортировка и переходы между экранами |
| [CitizenRecordFeature](Demo/LocalPackages/CitizenRecordFeature) | Карточка, журнал и общая позиция прокрутки |
| [MessagePreviewFeature](Demo/LocalPackages/MessagePreviewFeature) | Содержимое уведомления, фазы и управление воспроизведением |

Демо создано через `fsd-ios`. В проект уже входят локальные зависимости и общая Xcode-схема. Если меняется состав пакетов или targets, обновите [project.yml](Demo/project.yml) и выполните `xcodegen generate` из каталога `Demo`. Уведомление об использовании шаблона находится в [FSD-LICENSE](Demo/FSD-LICENSE).

## Компоновка

В 0.2 горизонтальные и вертикальные стеки распределяют место между компонентами. В примере подпись занимает 72 pt, индикатор растягивается на оставшуюся ширину, а высота обеих строк остаётся постоянной.

```swift
import SiloComponents
import SiloZeroKit
import SwiftUI

struct StatusPanel: View {
    var body: some View {
        GeometryReader { proxy in
            let layout = SiloLayout(size: proxy.size) {
                SiloPanel {
                    SiloVStack(spacing: 6) {
                        SiloText("LIFT 04", ink: .phosphor)
                        SiloHStack(spacing: 8) {
                            SiloText("POWER").frame(width: 72)
                            SiloProgressBar(0.75)
                        }
                    }.padding(10)
                }
            }
            SiloMetalSurface(scene: layout.scene)
        }
        .frame(height: 64)
    }
}
```

В [руководстве SiloComponents](Packages/SiloComponents/README.md) разобраны размеры, совместимость с `CGRect` и прокрутка.

## Взаимодействие · 0.3

Передайте `layout.scene` выбранному renderer, а `layout.targets` в `SiloInteractionLayer` из продукта `SiloSwiftUI`. В [JudicialPage](Demo/SiloDemo/pages/judicial/ui/JudicialPage.swift) нажатая строка подсвечивается, а свайп прокручивает список с инерцией. Коснитесь движущегося списка, чтобы остановить его. Следующий тап откроет запись. В журнале досье работает та же прокрутка. Страница получает `SiloEvent` и решает, как изменить данные и фокус. [Публичный API и примеры с Canvas и без SwiftUI](Packages/SiloInteraction/README.md).

## Проверка

[SiloUI CI](.github/workflows/ci.yml) запускается при push в `main`, в pull request к `main` и вручную. На macOS он выполняет FSD lint, тесты девяти пакетов и оба тестовых target схемы `SiloDemo` на iPhone Air Simulator. Для `My Mac (Designed for iPad)` CI проверяет компиляцию Release без подписи. Запуск приложения на Mac требует отдельной проверки с подписью. При сбое iOS-тестов отчёт Xcode с доступными снимками хранится в артефакте `SiloDemo-xcresult` пять дней. Замеры производительности проводятся отдельно на физическом устройстве.

- В Xcode запустите **Product → Test** для схемы `SiloDemo` на симуляторе со стандартными настройками движения. UI-тест сохраняет снимки фаз в отчёте.
- Тесты пакетов запускаются из корня через SwiftPM, например `swift test --package-path Packages/SiloPhosphor`. Команда `swift test --package-path Packages/SiloZeroKit` на Mac с Metal проверяет кадр с кириллицей и контуром при масштабах 1× и 2×. Если Metal недоступен, графический тест пропускается.
- Из каталога `Demo` выполните `fsd-ios lint --config .fsd-ios.yml` для проверки границ слоёв приложения. CI использует [fsd-ios 0.4.0](https://github.com/SoundBlaster/FSD/releases/tag/v0.4.0).

[Архитектура](Architecture.md) · [Физика векторного дисплея](References/Display.md) · [Кадры](References/README.md) · [Разбор движения](References/Motion.md)

В `Previews` лежат снимки демо с симулятора и кадр Metal с физического iPhone Air (`RecordAirMetal.png`). Данные вымышлены. Портрет для карточки сгенерирован специально для демо. Оригинальные кадры и видеозаписи остаются локально в `References` и исключены из приложения и Git.

### Интерактивная поверхность macOS

`SiloInteractiveSurface` создаёт один `ZeroKitCanvasView` на область SwiftUI. Передайте фабрику `ZeroKitPageController` в `makePage`. Замыкание `update` получает сохранённый контроллер и canvas при обновлении данных. Для рисования используйте переданный в `buildScene` контекст. Контроллер отвечает за hit regions, клавиатуру и accessibility. Декоративные вставки по-прежнему используют `SiloMetalSurface`.

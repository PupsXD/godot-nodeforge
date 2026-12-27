# NodeForge Studio for Godot 4

> **Zero-overhead Visual Logic & Visual Shader Studio for Godot 4.x** — вдохновлённый Unreal Blueprints, Blender Shader Nodes и Unity Shader Graph.  
> Компилирует графы напрямую в чистый нативный **GDScript 2.0**, **C# (.NET)**, **C++ (GDExtension)** и **`.gdshader`** за **< 1 мс** с **нулевым рантайм-оверхедом**.

![NodeForge Shader Studio inside Godot 4.8](docs/screenshots/live_godot_hex_shader.png)

---

## Зачем нужен NodeForge?

- **Нулевой рантайм-оверхед:** в собранной игре вообще нет интерпретатора графов — NodeForge генерирует обычные строго типизированные `.gd` / `.cs` / `.cpp` и нативные `.gdshader`.
- **Порог входа «для людей» (Mode: Simple / Pro):**
  - В режиме **Simple** скрыт шум из 300+ сырых API-методов — остаются понятные блоки на простом английском и высокоуровневые **`★ SMART BLOCK` / `★ SMART FX`** (3rd-Person Orbit камера со SpringArm и Screen Shake, 2-нодовый WASD-контроллер, NavMesh AI, Raycast-пушка, Forcefield-щит, Hologram, Portal Vortex, Dissolve Burn).
  - В режиме **Pro** открывается живая интроспекция **Godot `ClassDB`** (370+ нод), просмотр скомпилированного кода и таргеты **C# / C++**.
- **Устойчивость к обновлениям Godot:** графы хранятся в версионированном JSON (`*.nfg.json`, `*.nfs.json`), а сам плагин использует только стабильные публичные API (`EditorPlugin`, `GraphEdit`, `GraphFrame`, `ClassDB`) без привязки к внутренним бинарникам Godot.

---

## Галерея

| Logic Graphs (`Mode: Simple`) | Shader Studio (`● Solo Preview`) |
| :---: | :---: |
| ![Logic Graphs](docs/screenshots/logic_editor.png) | ![Solo Preview](docs/screenshots/live_godot_solo_preview.png) |

| Drag + Double-Click Wire Reroute | 3D Demo Arena (5 Live Shaders + NavMesh @ 144 FPS) |
| :---: | :---: |
| ![Drag and Reroute](docs/screenshots/live_godot_reroute_drag.png) | ![3D Arena](docs/screenshots/arena_vortex.png) |

---

## Что внутри (v3.5)

### 1. ⚡ Logic Graphs (`*.nfg.json` → `.gd` / `.cs` / `.cpp`)
- **85 Simple / 374 Pro нод** + автоматическое чтение методов `ClassDB` под выбранный `base_class`.
- **10 готовых шаблонов (`+ Template`):**
  - `Camera: 3rd-Person Orbit + Shake` (SpringArm анти-клип стен + зум + Screen Shake)
  - `Camera: Top-Down / Isometric Smooth`
  - `Camera: First-Person Look (FPS)`
  - `3D Player: WASD + Sprint + Jump (2 Blocks!)` (работает даже без настройки InputMap)
  - `2D Player: Top-Down WASD + Sprint (2 Blocks!)`
  - `Enemy AI: NavMesh Chaser`
  - `Collectible Loot / Coin (Spin + Shake)`
  - `Interact / Raycast Gun (Aim + Shake)`
  - `Health & Death System (HP + Delay)`
  - `Blank Graph`
- **Мост Logic → Shaders:** блок **`★ Shader: Set Material Parameter`** позволяет анимировать uniform-параметры шейдеров (например `dissolve_amount` или цвет щита) прямо из игровой логики.
- **Умный UX:**
  - **Smart Context Drop:** тяни провод в пустое место → открывается отфильтрованное меню совместимых нод и **автоподключается `Delta Time`**.
  - **Живой линтер + 1-клик `Auto-Fix`:** ловит неверный `base_class`, неподключённый `Delta Time`, висящие блоки и пустые переменные ещё до нажатия Play.
  - **Кнопка `Attach to Selected`:** компилирует и сразу вешает скрипт на выделенный узел в Scene Tree Godot.

### 2. ✨ Shader Studio (`*.nfs.json` → `.gdshader`)
- **52 ноды** с автоматической конвертацией типов (`Float ↔ Vec2 ↔ Vec3 ↔ Color` — никаких ошибок несовместимости типов).
- **12 готовых пресетов (`+ Shader Preset`):**
  1. `★ Sci-Fi Forcefield / Energy Shield` (Voronoi + Fresnel)
  2. `★ Honeycomb Hex Energy Shield` (гексагональные соты + Fresnel)
  3. `★ Swirling Portal Vortex` (полярный вихревой портал с FBM)
  4. `★ Iridescent Cyber Armor / Holo Foil` (радужный металлик от угла обзора)
  5. `★ Pulsing Energy Crystal`
  6. `★ Triplanar Cyber Neon Grid` (мировые координаты без растяжения UV)
  7. `★ Sci-Fi Hologram Projection` (сканлайны + мерцание)
  8. `★ Dissolve Burn Effect` (огненное растворение по параметру `0..1`)
  9. `★ Stylized Water` (3D-волны вершин + пена)
  10. `★ Stylized Fire / Plasma Flame`
  11. `★ World-Space Snow / Moss Top Shader` (авто-покрытие верхних граней по `World Normal`)
  12. `Blank 3D Material`
- **Живой 3D-превью материалов:** изолированный `SubViewport` (MSAA 4x, ACES + HDR Bloom), вращение и зум мышью, выбор меша (`Sphere / Cube / Torus / Capsule / Plane`), переключатель света (`Neon / Daylight / Sunset / Dark`).
- **Blender-style `● Solo Preview`:** кнопка на **каждой** ноде изолирует её выход прямо на 3D-сфере — моментальная отладка шумов и масок.
- **Кнопка `Apply to Selected Mesh`:** компилирует `.gdshader` и сразу применяет `ShaderMaterial` на выделенный `MeshInstance3D`.

### 3. Общие удобства редактора
- **Auto-Fit View (`Fit` / `F`):** автоподгонка зума и центра при открытии любого графа и переключении вкладок.
- **Двойной клик по любому проводу** → вставляет компактную **Reroute-точку (`•` / `▶`)**.
- **Правый клик по ноде** → контекстное меню (`Solo Preview`, `Duplicate`, `Disconnect All`, `Group`, `Delete`).
- **Полный Undo/Redo (`Ctrl+Z` / `Ctrl+Y`)** — включая перетаскивание нод и групп (до 60 шагов).
- **Цветные группы (`GraphFrame`, `Ctrl+G`):** автоматически тащат вложенные ноды и сохраняют расширенные размеры.

---

## Установка

### Способ 1 — Скопировать в любой проект Godot 4 (ручной / универсальный)

1. Скачай или клонируй репозиторий:
   ```bash
   git clone https://github.com/PupsXD/godot-nodeforge.git
   ```
2. Скопируй папку `addons/nodeforge` в папку `addons/nodeforge` своего проекта Godot.
3. Открой проект в **Godot 4.3+ (проверено на Steam Godot 4.8)**.
4. Перейди в **Project → Project Settings → Plugins** и включи **NodeForge**.
5. Вверху по центру рядом с `2D / 3D / Script` появится вкладка **NodeForge**.

### Способ 2 — Установка в другой проект прямо из интерфейса Godot (1 клик)

Если NodeForge уже открыт в одном проекте, просто нажми **`+ Install in Another Project`** в правом верхнем углу панели NodeForge и выбери папку любого другого проекта Godot — плагин сам создаст ссылку (junction) и включит себя в `project.godot`.

### Способ 3 — Установка через скрипт (Windows PowerShell)

```powershell
# Подключить NodeForge в конкретный проект (через Junction — автообновляется из репо!)
.\install\Install-NodeForge.ps1 -ProjectPath "C:\Path\To\YourGodotProject"

# Или скопировать автономно (для коммита в чужой Git-репозиторий)
.\install\Install-NodeForge.ps1 -ProjectPath "C:\Path\To\YourGodotProject" -Copy
```

### Способ 4 — Автоматическая установка во ВСЕ текущие и новые проекты Godot (Windows)

Поскольку в Godot 4 пока нет нативных «глобальных» плагинов, в `install/` есть невесомый фоновый скрипт (без прав администратора), который следит за `projects.cfg` (Steam и обычный Godot) и сам подключает NodeForge в каждый создаваемый проект:

```powershell
# Включить автоустановку для всех проектов Godot
.\install\Enable-GlobalAutoInstall.ps1

# Отключить и удалить задачу планировщика
.\install\Enable-GlobalAutoInstall.ps1 -Uninstall
```

> Чтобы исключить конкретный проект из автоустановки, просто создай пустой файл `.nodeforge_ignore` в корне этого проекта.

---

## Горячие клавиши

| Хоткей / Жест | Действие |
| :--- | :--- |
| **ПКМ по пустому полю** / `Shift + A` | Открыть поиск нод |
| **ПКМ по ноде** | Контекстное меню ноды (Solo / Duplicate / Disconnect / Group / Delete) |
| **Перетащить провод в пустоту** | Smart Context Drop (фильтрованное меню + автоподключение) |
| **Двойной клик по проводу** | Вставить Reroute-точку (`•` / `▶`) |
| `F` | Вписать весь граф в окно (`Fit View`) |
| `Ctrl + Z` / `Ctrl + Y` | Undo / Redo (включая перемещение нод) |
| `Ctrl + D` | Дублировать выделенные ноды с внутренними связями |
| `Ctrl + G` | Обернуть выделенные ноды в цветную группу (`GraphFrame`) |
| `Ctrl + S` | Сохранить граф и скомпилировать `.gd` / `.gdshader` |

---

## Структура проекта

```text
godot-nodeforge/
├── addons/nodeforge/
│   ├── plugin.cfg                  # Манифест EditorPlugin
│   ├── plugin.gd                   # Точка входа плагина
│   ├── core/                       # Logic Graphs: типы, модель JSON, реестр, валидатор, компиляторы (GD/C#/C++), GlobalInstaller
│   ├── editor/                     # StudioShell, Logic GraphEdit, виджеты нод, поиск
│   └── shader/                     # Shader Studio: типы, модель, реестр (52 ноды), GLSL-компилятор, 12 пресетов, 3D-превью
├── graphs/                         # Демо-графы логики (SmartCamera, PlayerController, NavDroneAI, EnergyCrystal)
├── shaders/                        # Скомпилированные демо-шейдеры (.nfs.json + .gdshader)
├── scenes/main.tscn                # Интерактивная 3D-арена с NavMesh и 5 живыми шейдерами
├── scripts/                        # Сгенерированные скрипты + сборщик арены
├── install/                        # Портативные скрипты установки (1 проект / авто-установка во все проекты)
└── tools/compile_all_graphs.gd     # Headless-тест компиляторов, шаблонов, живых симуляций и UX
```

---

## Запуск встроенного демо-проекта и автотестов

- Просто открой корень репозитория в **Godot 4.8+** и нажми **F5** (запустится 3D-арена `scenes/main.tscn` с WASD, прыжком, орбитальной камерой на ПКМ, NavMesh-дронами и 5 живыми шейдерами).
- Headless-проверка всех компиляторов, 12 шейдеров, 10 логических шаблонов и живых симуляций:
  ```powershell
  godot --headless --path . --script res://tools/compile_all_graphs.gd
  ```

## Лицензия

[MIT](LICENSE)

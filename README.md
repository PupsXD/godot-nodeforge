# NodeForge Studio v7.2.0 for Godot 4

> **Blueprint-Grade Prod-Ready Visual Creative Suite for Godot 4 (`641` Verified Nodes + Pro AI & 6-State FSM Toolkit + Multi-Document IDE Tabs + Live Visual Debugger + Reusable SubGraphs + Live .NET Mono + AI MCP Server):**  
> **⚡ Logic Graphs** (`199 Manual + 312 ClassDB Pro Nodes · 24 Templates · 6-State Visual FSM + Vision Cone + Blackboard · Typed Functions & External SubGraphs · Live Wire Debugger + Breakpoints · class_name & .tres Resources -> GDScript / C# / C++`) + **✨ Shader Studio** (`130 Nodes · 34 Presets · ALL 5 Godot Shader Modes`) + **★ Particle VFX Studio** (`Live 3D GPUParticles3D -> .tscn`) + **🤖 Built-in MCP Server** (`11 Tools`).

![NodeForge Studio v7.2 — Pro AI 6-State FSM Toolkit (Stealth Guard with Dynamic State Pin Labels & Live Debug)](docs/screenshots/v72_ai_fsm_stealth_guard.png)

---

## Зачем нужен NodeForge?

- **Нулевой рантайм-оверхед:** в собранной игре нет никакого интерпретатора — NodeForge компилирует чистый строго типизированный **GDScript 2.0 / C# / C++**, нативный **`.gdshader`** и нативные **`.tscn` префабы `GPUParticles3D`**.
- **Три студии в одной вкладке + мосты между ними:**
  - Сделай огненное растворение в **Shader Studio** → анимируй его из **Logic Graphs** блоком **`★ Shader: Set Material Parameter`**.
  - Собери взрыв частиц в **Particle VFX Studio** → спавни его из **Logic Graphs** блоком **`★ VFX: Spawn Particle Burst`** (с авто-удалением после проигрывания).
- **Порог входа «для людей» (`Mode: Simple` / `Mode: Pro`):** понятные названия на простом английском, готовые **`★ SMART BLOCK` / `★ SMART FX`** (3rd-Person Orbit камера со SpringArm, 2-нодовый WASD, NavMesh AI, Scale Punch, FOV Kick, Molten Lava с 3D-рельефом, Hex Shield, Portal Vortex), авто-конвертация типов в шейдерах и 1-клик `Auto-Fix` линтер.
- **Устойчивость к обновлениям Godot:** графы и префабы хранятся в версионированном JSON (`*.nfg.json`, `*.nfs.json`, `*.nfv.json`), а редактор опирается только на стабильные публичные API Godot 4 (`EditorPlugin`, `GraphEdit`, `GraphFrame`, `ClassDB`, `GPUParticles3D`).

---

## Галерея

| ✨ Shader Studio v6.0 — All 5 Godot Shader Modes | ★ Particle VFX Studio (Live Godot 4.8 — GPUParticles3D) |
| :---: | :---: |
| ![NodeForge Studio v6.0 — 100% Shader Parity Showcase](docs/screenshots/shader_v6_parity.png) | ![Particle VFX Studio in Live Godot 4.8](docs/screenshots/vfx_studio.png) |

| ✨ Shader Studio v4.0 (Live Godot 4.8 — Studio Shader Ball) | Blender-Style `● Solo Preview` (0.18 мс) |
| :---: | :---: |
| ![Studio Shader Ball in Live Godot 4.8](docs/screenshots/live_godot_v4_shader.png) | ![Solo Preview](docs/screenshots/live_godot_solo_preview.png) |

| Live Drag + Double-Click Wire Reroute | 3D Shader Showcase v4.1 (Refract, Potion, Cel, Nebula, Rune, Depth Foam) |
| :---: | :---: |
| ![Drag and Reroute](docs/screenshots/live_godot_reroute_drag.png) | ![3D Shader Showcase v4.1](docs/screenshots/shader_gallery_v41.png) |

| 2D Sprite (`canvas_item`) + Full-Screen Post-FX (`CRT / NVG / PS1 Pixel`) | 3D Demo Arena (Shaders + 3 Live GPU VFX + NavMesh) |
| :---: | :---: |
| ![2D Sprite and Post-FX Shaders](docs/screenshots/shader_2d_postfx_v5.png) | ![3D Arena VFX](docs/screenshots/arena_vfx.png) |

| Sunlit Sky-Isles — 3D-платформер на 100% нодах v6.1 (Dawn Terrace) | Sunlit Sky-Isles — Sun Citadel & GPU Portal Vortex (`particles` + `.tres`) |
| :---: | :---: |
| ![Sunlit Sky-Isles Gameplay](docs/screenshots/sunlit_sky_isles_gameplay.png) | ![Sunlit Sky-Isles Sun Citadel](docs/screenshots/sunlit_sky_isles_citadel.png) |

---

## Что внутри (v7.2.0 — Blueprint-Grade Prod-Ready)

### 1. ⚡ Logic Graphs (`*.nfg.json` → `.gd` / `.cs` / `.cpp`)
- **199 ручных нод** (`0` заглушек — 100% паритет во всех 3 компиляторах: **GDScript 2.0**, **C# `GodotSharp 4.8.0`**, **C++17 GDExtension**) + **312 живых методов Godot `ClassDB`** (`100%` строгий парсинг GDScript 4.8) + **защита от циклов проводов и рекурсивных SubGraph** во всех 4 компиляторах.
- **Pro AI & 6-State Visual FSM Toolkit (NEW v7.2):**
  - **12 специализированных AI/FSM-нод** с 100% паритетом в GDScript, C# и C++:
    - **`★ AI State Machine (6 States + Timer)`** (`ai/state_machine`) — полноценная 6-состояний FSM в одной карточке со встроенными `State Time (s)`, `Just Entered?` (`OnEnter` флаг на 1 кадр), `Current State` и **живыми подписями выходных пинов** прямо по именам состояний (`▶ patrol`, `▶ investigate`, `▶ chase`, `▶ attack`, `▶ stagger`, `▶ retreat`), которые обновляются на лету при редактировании!
    - **`★ AI: Change State (FSM)`** (`ai/set_state`) и **`AI: State & Timer Info`** (`ai/get_state`) — чистые переходы состояний с авто-сбросом `State Time` и взводом `Just Entered?`, плюс чтение `Prev State` в любой ветке графа.
    - **Сенсорика и Память (Blackboard):** **`★ AI: Can See Target (FOV + LoS)`** (`ai/can_see_target` — дистанция + конус обзора в градусах + 3D Raycast по стенам + авто-запись `last_seen_pos` в память), **`★ AI: Find Nearest In Group`** (`ai/find_nearest`), **`AI Remember / Recall Value`** (`ai/memory_set` / `ai/memory_get` — встроенный Blackboard без лишних переменных).
    - **Навигация и Тактика:** **`★ AI: Move To Point (NavMesh)`** (`ai/move_to_point` с ветками `Moving` / `On Arrived` и плавным поворотом), **`★ AI: Wander Random Nav Point`** (`ai/wander`), **`★ AI: Strafe / Keep Distance`** (`ai/strafe_keep_dist` для лучников/магов со sweet-spot), **`★ AI: Smooth Turn Toward Point`** (`ai/turn_toward` с `Is Facing?`), **`★ AI: Weighted Random Choice (4)`** (`ai/weighted_random` для вероятностного выбора атак боссов).
  - **2 новых AI-шаблона (`+ Template`):** **`★ AI Stealth Guard (6-State FSM + Vision Cone + Investigate)`** (19 нод, 4 цветокодированные дорожки-состояния) и **`★ AI Tactical Ranged Archer (Keep Distance + Strafe + Weighted Attacks)`**.
- **Типизированные функции и переиспользуемые внешние SubGraphs (NEW v7.0):**
  - 5 нод в категории **`Functions & SubGraphs`**: `fn/define` (`Function: name() -> type`), `fn/return` (`Return Value`), `fn/call` (`Call Function (Exec)`), `fn/call_pure` (`Pure Function Call`), `fn/subgraph` (`SubGraph: Call External Graph (.nfg.json)`).
  - Внешние `.nfg.json` библиотеки компилятор **инлайнит напрямую** в приватные функции (`_nf_sub_*` / `_NfSub*`) в **GDScript, C# и C++** с **нулевым рантайм-оверхедом** и автоматическим перехватом циклов `A ↔ B`.
  - Секция **`⚡ Functions / SubGraphs`** в левой панели: создание типизированной функции в 1 клик + дроп `Call` / `Fn` (Pure) + `✎` рефактор.
- **Живой визуальный отладчик и Breakpoints (NEW v7.0):**
  - Встроенный **`EditorDebuggerPlugin`** (`live_debugger_plugin.gd`) + переключатель **`🐞 Live Debug`** в тулбаре и **`Toggle Breakpoint 🔴`** в ПКМ-меню любой ноды.
  - Во время Play в Godot активные провода и ноды **подсвечиваются в реальном времени** (`GraphEdit.set_connection_activity` + неоновые рамки), переменные показывают живые значения прямо в левой панели (**Live Watch**), а на Breakpoint срабатывает нативный `breakpoint` Godot с авто-фокусом камеры графа.
  - Полностью обёрнуто в `if OS.is_debug_build():` — **0 строк и 0% оверхеда в релизных сборках** (и вообще не эмитится при выключенном `Live Debug`).
- **Pro UX и Мульти-документная IDE (v7.0–v7.1):**
  - **Вкладки открытых документов (`TabBar`) в Logic и Shader Studio:** держи открытыми сколько угодно графов одновременно (`Ctrl+Tab` переключение, `Ctrl+W` / средняя кнопка закрыть, перетаскивание вкладок мышкой). У каждой вкладки сохраняется свой черновик (маркер `●`), собственный `Undo/Redo`, зум, скролл и защита `Save & Close / Discard / Cancel` при закрытии.
  - **Авто-подхват из Scene Tree Godot:** пока открыта вкладка NodeForge, клик по любому узлу в сцене с прикрученным скриптом (`@nodeforge_source:`) или шейдером (`@nodeforge_shader:`) автоматически открывает/фокусит нужный граф (обычные рукописные `.gd` не перехватываются); плюс **ПКМ на `fn/subgraph` → `Open SubGraph in New Tab ↗`**.
  - **Быстрый фильтр файлов** над `Project Graphs` / `Shader Graphs` + точная синхронизация подсветки активного файла.
  - **`✎` Rename Refactor:** переименование любой переменной или функции синхронно обновляет все `var/get`, `var/set`, `fn/define`, `fn/call`, `fn/call_pure` ноды в графе с полной поддержкой `Undo/Redo`.
  - **Межграфовый `Ctrl + C` / `Ctrl + V`:** копируй группы нод вместе с внутренними проводами из одного `.nfg.json` в другой через системный буфер обмена.
  - **`Ctrl + F` поиск по графу:** живой фильтр по названиям нод, переменным и функциям со счётчиком `1/N`, кнопками `◀ ▶` и авто-центровкой.
  - **Умный Topological Auto-Layout (`Tidy`):** раскладывает независимые события/функции в чистые горизонтальные полосы (swimlanes) с учётом реальной высоты каждой ноды и автоматически подгоняет рамки групп (`GraphFrame`).
- **`class_name`, наследование и полноценная система `Resource` (.tres) (v6.1):**
  - Поле **`class_name`** в настройках графа → генерирует `class_name MyClass` (GDScript), `[GlobalClass]` (C#) и `GDCLASS` (C++), плюс кастомное наследование `Extends` от любого своего `class_name` или **`Resource`**.
  - 5 типов переменных-ресурсов: **`Resource`**, **`PackedScene`**, **`Texture2D`**, **`AudioStream`**, **`Material`** с поддержкой кастомного подтипа (`@export var weapon: WeaponData`) и `preload("res://...")`.
  - Кнопка **`+ Create .tres Asset`** для графов с `extends Resource` — в 1 клик создаёт переиспользуемый `.tres` файл в `res://resources/`.
  - 7 нод ресурсов: `Resource: Load Asset`, `Resource: Save (.tres)`, `Resource: Unique Copy (Duplicate)`, `Resource: Get Field`, `Resource: Set Field`, `Scene: Spawn PackedScene Variable`, `Logic: Is Class / Type?`.
- **24 готовых шаблона (`+ Template`):** включая **`★ AI Stealth Guard (6-State FSM + Vision Cone + Investigate)`**, **`★ AI Tactical Ranged Archer (Keep Distance + Strafe + Weighted Attacks)`**, **`★ Typed Function & SubGraph: Damage Calculator`**, `★ Data Resource: WeaponData (class_name + .tres!)` и `★ Gameplay: Equip Resource & Spawn PackedScene`.
  - Камеры: `3rd-Person Orbit + Shake` (SpringArm), `3rd-Person Orbit + Sprint FOV Kick`, `Top-Down / Isometric Smooth`, `First-Person Look (FPS)`, `FPS Cursor Lock + 3D Line-of-Sight + For Each`
  - Игроки (3D и 2D): `3D Player: WASD + Sprint + Jump`, `2D Player: Platformer + Coyote-Time Jump`, `2D Player: Top-Down WASD + Sprint`
  - Машины состояний, Интерактив и Триггеры: `Visual State Machine (idle / chase / attack)`, `Interactive Sliding Door (Flip-Flop + Tween + 3D Sound)`, `Trigger Zone: Trap / Lava Damage Area`, `AoE Explosive Barrel`, `UI Button: Save High Score & HUD Label`
  - Геймплей и Juice: `Juicy Collectible (VFX Burst + Shake)`, `Collectible Loot`, `Enemy AI: NavMesh Chaser`, `Interact / Raycast Gun`, `Health & Death System`, `Blank`
- **Полный паритет логики (Blueprint / Godot GDScript / C# / C++):**
  - **Списки и Словари (`Lists & Maps`):** полноценные типы `Array` и `Dictionary` (`Create`, `Append`, `Get`, `Set`, `Remove`, `Size`, `Contains`, `For Each Item in List`, `Get All Objects in Group`).
  - **Поток и State Machine:** `Visual State Machine (Switch Text)`, `Switch on Number (0/1/2)`, `Flip-Flop (Toggle A/B)`, `Gate (Open/Close)`, `Interval Gate (Every N Sec)`, `Wait`, `Do Once`, `Cooldown`, `For Loop`, `Branch`, `Sequence`.
  - **Все ключевые события:** `When Game Starts`, `Every Frame`, `Physics Step`, `When Area Enters/Leaves Body/Area`, `Repeating Timer Event`, `When 3D Object Clicked`, `When Destroyed / Exiting`, `When UI Button Clicked`, `When Animation Finishes`, `When Action Pressed`, `Custom Event` + `Emit Custom Signal`.
  - **Полный 2D + 3D набор:** `2D Platformer + Coyote Jump`, `2D Aim at Mouse`, `2D & 3D Line-of-Sight Raycast`, `3D Spatial Audio`, `Mouse Lock/Unlock + Cursor Pos`, `Smooth 3D Look-At`, `Forward / Right / Scale`, `Tween Move / Fade`, `Strings`, полная `Math + Vec2 + Vec3`, `ConfigFile Save/Load`, `Slow-Mo`.

### 2. ✨ Shader Studio v6.0 (`*.nfs.json` → ALL 5 Godot 4 Shader Modes!)
- **130 нод** (`0` пропусков!) и **все 5 нативных режимов шейдеров Godot 4** с живым превью прямо в редакторе:
  1. **`3D Material (shader_type spatial)`:** полный PBR (`Albedo`, `Emission`, `Roughness`, `Metallic`, `Alpha`, `3D Mikkelsen Bump`, `Normal Map`, `AO`, `Specular`, `Clearcoat`, `Backlight`, `Anisotropy`, `Rim`, `SSS Strength`, `Custom Fog`, `Alpha Scissor`, `Discard Mask`, `Vertex Offset`), `hint_screen_texture`, `hint_depth_texture`, кастомный `void light()` Anime Cel-Shading, `Triplanar Texture`, `Seamless 3D Noise / Voronoi`, `Parallax Interior Depth`, `ZBrush MatCap`, `Procedural Brick Wall`, `Wave Bands`.
  2. **`2D Sprite / UI (shader_type canvas_item)`:** живое 2D-превью + `8-Dir Outline`, `Holo Card Foil`, `2D Fire Dissolve`, `Sample 2D Sprite`.
  3. **`Screen Post-FX (Full Screen)`:** живой 3D-мир под реальным `ColorRect` оверлеем + `Retro CRT`, `Night Vision`, `PS1 Pixel Mosaic`.
  4. **`3D Sky (shader_type sky)`:** живой 360°-просмотр неба с вращением мышью + `Stylized Sunset Clouds + Sun Disk`, `Starry Night + Aurora Borealis`, `EYEDIR`, `LIGHT0_DIRECTION`.
  5. **`GPU Particles (shader_type particles)`:** живое 3D-превью `GPUParticles3D` на кастомном compute-шейдере `void start()` + `void process()` + `Orbital Vortex Field`, `Ballistic Fountain + Gravity`.
- **Полный GLSL-паритет:** вся тригонометрия (`Sin/Cos/Tan/Asin/Acos/Atan2`), `Exp/Log/Pow/Sqrt/Sign/Round/Negate/Abs/Floor/Ceil/Fract/Mod/Min/Max/Remap/Smoothstep/Step`, производные (`fwidth`, `dFdx/dFdy`), `If A > B Switch`, все векторы (`Dot`, `Cross`, `Reflect`, `Refract`, `Faceforward`, `Normalize`, `Length`, `Distance`, `Split/Make`), все входы (`World/Local/Camera/Object Pos`, `Normal View/World`, `View Dir`, `FragCoord`, `Front Facing`, `Linear Depth`, `Vertex Color`, `Screen UV`).
- **34 готовых пресета (`+ Shader Preset`)** и 1-клик **`Save .gdshader`**, **`Save .tres Mat`**, **`Apply to Mesh / Sprite / WorldEnvironment / GPUParticles3D`**!

### 3. ★ Particle VFX Studio (`*.nfv.json` → `GPUParticles3D .tscn`)
- **10 готовых 3D VFX пресетов в 1 клик:** `Cyber Portal Vortex Sparks`, `Sci-Fi Energy Explosion`, `Campfire Embers`, `Level-Up Golden Ring Pillar`, `Loot Pickup Pop`, `Hit Impact Sparks`, `Mystic Floating Crystals`, `Toxic Bubbles`, `Snowfall / Ash`, `Cyber Dash Trail`.
- **Понятные визуальные ползунки вместо 45 вложенных вкладок Godot:** 3-точечный градиент цвета (`Start -> Mid -> Fade`), HDR-свечение, Additive Blend, форма эмиттера (`Point / Sphere / Ring / Box`), форма частиц (`Orb / Diamond / Spark Streak / Cube / Energy Ring`), гравитация, вихревая сила (`Vortex Swirl`) и `One-Shot Burst`.
- **1-клик экспорт:** **`Save .tscn Prefab`** (чистый нативный `GPUParticles3D` без сторонних скриптов) и **`+ Drop Into Active Scene`** прямо под выделенный узел в Scene Tree.

### 4. ⚙ Quick-Setup Tools (1-клик настройка новой сцены/проекта)
В шапке NodeForge доступна кнопка **`⚙ Quick-Setup`**:
1. **Add Cinematic Sky + Sun + ACES Bloom** — мгновенно делает любую серую 3D-сцену красивой.
2. **Setup Standard InputMap (WASD + Jump + Sprint + Fire + Interact)** — прописывает стандартное управление в `project.godot`.
3. **Drop 32m Proto Floor + Baked NavMesh** — добавляет пол с коллайдером и запечённой навигацией.
4. **Drop Player + SmartCamera Rig** — создаёт готовые `Player` (`player`) и `SmartCamera` (`camera`).
5. **Drop 3D Shader Showcase Gallery (10 Live Materials!)** — ставит прямо в твою сцену 10 живых Shader Ball на пьедесталах с подписями для мгновенного сравнения материалов в реальном освещении.

### 5. 🤖 Встроенный MCP-сервер для ИИ-агентов (`mcp/nodeforge-mcp.mjs`)
Нулевой `npm install` (чистый Node.js 18+ stdio JSON-RPC 2.0) + встроенный мост `addons/nodeforge/cli/nodeforge_cli.gd` (автоматически попадает в каждый проект с плагином!). Предоставляет агентам (Antigravity, Claude Code, Cursor, Codex, OpenCode) **11 инструментов**:
- `nodeforge_discover` / `nodeforge_catalog` — живое обнаружение всех графов, шейдеров, VFX, `.tres`, сцен и точных имён/пинов всех 199+312 Logic и 130 Shader нод.
- `nodeforge_logic_inspect` / `nodeforge_logic_create` / `nodeforge_logic_edit` / `nodeforge_logic_compile` — создание, правка (включая `functions`, `debug_trace`, `breakpoints`, `rename_variable`, `rename_function`, `auto_layout`), валидация + `Auto-Fix` и компиляция графов с реальным `GDScript.reload()`.
- `nodeforge_resource_create` — создание классов `class_name ... extends Resource` и выпуск `.tres` ассетов со значениями полей.
- `nodeforge_shader_create` / `nodeforge_vfx_create` — генерация всех 5 типов шейдеров (`.gdshader` + `.tres`) и `GPUParticles3D` префабов (`.tscn`).
- `nodeforge_scene_wire` — безопасная привязка скриптов, ресурсов, материалов, префабов и `Quick-Setup` прямо в `.tscn`.
- `nodeforge_render_preview` — реальный 1:1 Vulkan GPU рендер любого шейдера/VFX в PNG (в свёрнутом окне без звука), чтобы ИИ-агент сам визуально проверял результат.

Пример подключения MCP-сервера см. в [`mcp/mcp-config.example.json`](mcp/mcp-config.example.json).

---

## Установка

### Способ 1 — Вручную в любой проект Godot 4

1. Клонируй репозиторий:
   ```bash
   git clone https://github.com/PupsXD/godot-nodeforge.git
   ```
2. Скопируй `addons/nodeforge` в папку `addons/nodeforge` своего проекта Godot.
3. Открой проект в **Godot 4.3+ (проверено на Steam Godot 4.8)**.
4. Включи плагин: **Project → Project Settings → Plugins → NodeForge**.
5. Вверху по центру появится вкладка **NodeForge** с тремя студиями (`Logic Graphs`, `Shader Studio`, `Particle VFX`).

### Способ 2 — Прямо из интерфейса Godot (1 клик)

Нажми **`+ Install in Another Project`** в правом верхнем углу панели NodeForge и выбери папку любого другого проекта Godot — плагин сам создаст junction-ссылку и включит себя в `project.godot`.

### Способ 3 — Через PowerShell-скрипт (Windows)

```powershell
# Подключить через Junction (обновляется автоматически из этого репо)
.\install\Install-NodeForge.ps1 -ProjectPath "C:\Path\To\YourGodotProject"

# Или скопировать автономно
.\install\Install-NodeForge.ps1 -ProjectPath "C:\Path\To\YourGodotProject" -Copy
```

### Способ 4 — Автоустановка во ВСЕ текущие и будущие проекты Godot (Windows, без админа)

Поскольку Godot 4 не имеет нативной глобальной папки плагинов, скрипт в `install/` включает лёгкий фоновый наблюдатель за `projects.cfg` (Steam и обычный Godot): каждый создаваемый или открываемый проект автоматически получает `addons/nodeforge` и включает его.

```powershell
# Включить автоустановку во все проекты
.\install\Enable-GlobalAutoInstall.ps1

# Отключить
.\install\Enable-GlobalAutoInstall.ps1 -Uninstall
```

> Чтобы исключить конкретный проект из автоустановки, положи в его корень пустой файл `.nodeforge_ignore`.

---

## Подключение MCP-сервера для ИИ-агентов (Antigravity, Cursor, Claude Code, Codex, OpenCode)

MCP-сервер `mcp/nodeforge-mcp.mjs` работает на чистом **Node.js 18+** без `npm install` (stdio JSON-RPC 2.0, поддерживает NDJSON и `Content-Length`). Добавь в конфиг своего агента (см. шаблон [`mcp/mcp-config.example.json`](mcp/mcp-config.example.json)):

```json
{
  "mcpServers": {
    "godot-nodeforge": {
      "command": "node",
      "args": ["C:/path/to/godot-nodeforge/mcp/nodeforge-mcp.mjs"],
      "env": {
        "NODEFORGE_PROJECT": "C:/path/to/your-godot-project",
        "GODOT_BIN": "C:/Program Files (x86)/Steam/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe"
      }
    }
  }
}
```

- `NODEFORGE_PROJECT` — проект по умолчанию (любой вызов MCP-инструмента может переопределить его параметром `project_path`).
- `GODOT_BIN` — опционально, если Godot установлен в нестандартную папку (Steam и стандартные пути находятся автоматически).
- В целевом проекте должен быть подключён `addons/nodeforge` (содержит `cli/nodeforge_cli.gd`).

---

## Статус таргетов и матрица проверок (Godot 4.8)

| Таргет / Подсистема | Статус | Что проверено |
| :--- | :---: | :--- |
| **GDScript 2.0** (`.gd`, `AI/FSM`, `SubGraphs`, `Live Debug`) | **Prod-Ready** | **199/199** ручных + **312/312** `ClassDB` Pro нод (`GDScript.reload()`), **24** шаблона, живая 3D-симуляция `StealthGuardAI` (`patrol → chase → attack → investigate → patrol`) и `RangedArcherAI`, `fn/define` + внешний `fn/subgraph` + `Live Debug`/`Breakpoint`, 3D-игра *Sunlit Sky-Isles* (`STDERR: <EMPTY>`). |
| **C# (.NET 10 / `GodotSharp 4.8.0`)** | **Prod-Ready** | **37/37** классов (`dotnet build`: `0` Warning / `0` Error) + **живой запуск в `Godot 4.8 Mono`** (`StealthGuardAI` 6-State FSM `patrol→chase→attack→investigate→patrol`, `[GlobalClass] Resource`, `fn/define` + инлайненный внешний `fn/subgraph` `_NfSub*`, `CallGroup`/`Call`, `Cooldown`, `WASD` — `STDERR: <EMPTY>`). |
| **Shader Studio (все 5 типов)** & **VFX** | **Prod-Ready** | **130/130** нод, **34** пресета (`spatial`, `canvas_item`, `post_fx`, `sky`, `particles`), **10** VFX префабов, **0** SPIR-V ошибок на RTX 3060 Vulkan. |
| **Editor UI & Live Debugger** | **Prod-Ready** | Реальный `--editor --quit` старт `EditorPlugin` + `EditorDebuggerPlugin`, 1:1 Vulkan аудит UI v7.2 (`1600×900`, динамические пины FSM, multi-doc вкладки, 4 дорожки состояний), 0 скриптовых ошибок. |
| **MCP Server v7.2.0 (11 инструментов)** | **Prod-Ready** | E2E JSON-RPC 2.0 тест всех инструментов (`199` Logic / `24` Templates / `130` Shader) включая живой 1:1 Vulkan GPU `nodeforge_render_preview`. |
| **C++17 GDExtension** (`.h` + `.cpp`) | **Beta (MSVC Verified)** | **37/37** `.obj` (включая `StealthGuardAI`, `RangedArcherAI`, `BossArbiterAI`, `V70Caller` с `fn/subgraph`) собраны MSVC 2026 `/std:c++17 /W3` (`0` Error / `0` Warning) против `godot-cpp` shim; полная линковка `.dll` требует проекта с официальным `godot-cpp` + `SCons`. |

---

## Горячие клавиши

| Хоткей / Жест | Действие |
| :--- | :--- |
| **ПКМ по пустому полю** / `Shift + A` | Открыть поиск нод |
| **ПКМ по ноде** | Контекстное меню ноды (`Toggle Breakpoint 🔴` / Copy / Duplicate / Disconnect / Group / Delete) |
| **Перетащить провод в пустоту** | Smart Context Drop (фильтрованное меню + авто-`Delta Time`) |
| **Двойной клик по проводу** | Вставить Reroute-точку (`•` / `▶`) |
| `Ctrl + Tab` / `Ctrl + Shift + Tab` | Циклическое переключение открытых вкладок графов/шейдеров |
| `Ctrl + W` / СКМ по вкладке | Закрыть вкладку (с защитой `Save / Discard / Cancel` при наличии правок `●`) |
| `Ctrl + F` | Поиск по графу (ноды, переменные, функции + фокус камеры) |
| `Ctrl + C` / `Ctrl + V` | Межграфовое копирование/вставка выделенных нод со связями |
| `F` | Вписать весь граф в окно (`Fit View`) |
| `Ctrl + Z` / `Ctrl + Y` | Undo / Redo (включая перемещение нод, групп, рефактор и авто-раскладку) |
| `Ctrl + D` | Дублировать выделенные ноды со связями |
| `Ctrl + G` | Обернуть выделенные ноды в цветную группу (`GraphFrame`) |
| `Ctrl + S` | Сохранить и скомпилировать (`.gd` / `.cs` / `.cpp` / `.gdshader` / `.tscn`) |

---

## Проверка автотестами (Headless)

```powershell
godot --headless --audio-driver Dummy --path . --script res://tools/compile_all_graphs.gd
```

Проверяет за один прогон: все **10 VFX пресетов** (`.tscn`), все **34 шейдер-пресета** (все 5 типов `.gdshader` + `Solo Preview`), все **4 графа арены + 24 логических шаблона** (`GDScript.reload()`, C#, C++, `lint=0`), 3 живые `SceneTree`-симуляции и монтирование всех 3 вкладок `StudioShell`.

## Лицензия

[MIT](LICENSE)

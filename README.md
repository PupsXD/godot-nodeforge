# NodeForge Studio v4.1 for Godot 4

> **All-in-One Zero-Overhead Visual Creative Suite for Godot 4.x:**  
> **⚡ Logic Graphs** (`GDScript / C# / C++`) + **✨ Shader Studio** (`Studio Shader Ball -> .gdshader / .tres`) + **★ Particle VFX Studio** (`Live 3D GPUParticles3D -> .tscn`) + **⚙ Quick-Setup Tools**.

![NodeForge Shader Studio v4.0 — Studio Shader Ball](docs/screenshots/shader_ball_v4.png)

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

| ✨ Shader Studio v4.0 (Live Godot 4.8 — Studio Shader Ball) | ★ Particle VFX Studio (Live Godot 4.8 — GPUParticles3D) |
| :---: | :---: |
| ![Studio Shader Ball in Live Godot 4.8](docs/screenshots/live_godot_v4_shader.png) | ![Particle VFX Studio in Live Godot 4.8](docs/screenshots/vfx_studio.png) |

| ⚡ Logic Graphs (`Mode: Simple`) | Blender-Style `● Solo Preview` (0.18 мс) |
| :---: | :---: |
| ![Logic Graphs](docs/screenshots/logic_editor.png) | ![Solo Preview](docs/screenshots/live_godot_solo_preview.png) |

| Live Drag + Double-Click Wire Reroute | 3D Shader Showcase v4.1 (Refract, Potion, Cel, Nebula, Rune, Depth Foam) |
| :---: | :---: |
| ![Drag and Reroute](docs/screenshots/live_godot_reroute_drag.png) | ![3D Shader Showcase v4.1](docs/screenshots/shader_gallery_v41.png) |

---

## Что внутри (v4.0)

### 1. ⚡ Logic Graphs (`*.nfg.json` → `.gd` / `.cs` / `.cpp`)
- **90 Simple / 379 Pro нод** + живая интроспекция методов **Godot `ClassDB`**.
- **12 готовых шаблонов (`+ Template`):**
  - Камеры: `3rd-Person Orbit + Shake` (SpringArm), `3rd-Person Orbit + Sprint FOV Kick`, `Top-Down / Isometric Smooth`, `First-Person Look (FPS)`
  - Игроки: `3D Player: WASD + Sprint + Jump (2 Blocks!)`, `2D Player: Top-Down WASD + Sprint (2 Blocks!)`
  - Геймплей и Juice: `Juicy Collectible (VFX Burst + Shake)`, `Collectible Loot`, `Enemy AI: NavMesh Chaser`, `Interact / Raycast Gun`, `Health & Death System`, `Blank`
- **Game-Feel & Studio Bridge блоки:**
  - `★ VFX: Spawn Particle Burst` (спавнит `.tscn` из Particle VFX Studio + авто-очистка)
  - `★ Shader: Set Material Parameter` (крутит uniform-параметры шейдеров из логики)
  - `★ Juice: Scale Punch / Bounce` (мгновенный `Tween` squash & stretch)
  - `★ Juice: Damage Flash` (вспышка урона на меше)
  - `★ Camera: Smooth FOV Kick` (плавный FOV на спринт/дэш/прицел)
  - `★ UI: Smooth Health / Progress Bar` (плавная анимация шкал HP/XP)
- **Умный UX:** Smart Context Drop (провод в пустоту + автоподключение `Delta Time`), живой линтер + `Auto-Fix`, кнопка `Attach to Selected`, Undo/Redo (включая перетаскивание нод).

### 2. ✨ Shader Studio v4.1 (`*.nfs.json` → `.gdshader` + `.tres`)
- **62 ноды** с автоматической конвертацией типов (`Float ↔ Vec2 ↔ Vec3 ↔ Color` + `sampler2D`), **Screen-Space Refraction + RGB Chromatic Split**, **Depth-Buffer Shore/Contact Foam** (`hint_depth_texture`), **настоящим `void light()` Anime Cel-Shading** и **процедурным 3D-рельефом (`3D Bump Height`, Mikkelsen `dFdx/dFdy`)**.
- **22 готовых пресета (`+ Shader Preset`):**
  - **Новое в v4.1:** `Refractive Prism Glass / Ice Crystal`, `Caustic Ocean (Depth Shore Foam + Waves)`, `Magic Potion / Liquid Tank (Animated Fill + Wobble)`, `Anime / Stylized Cel-Shaded Toon (Real light()!)`, `Cosmic Nebula / Starfield Artifact`, `Sci-Fi Sonar / Energy Pulse Barrier`, `Ancient Glowing Rune Stone (3D Bump!)`.
  - **Классика v3.5–4.0:** `Forcefield Shield`, `Honeycomb Hex Shield`, `Swirling Portal Vortex`, `Molten Magma / Cracked Lava (3D Bump!)`, `Iridescent Cyber Armor / Holo Foil`, `Pulsing Energy Crystal`, `Triplanar Cyber Neon Grid`, `Hologram Scanlines`, `Dissolve Burn`, `Stylized Water`, `Stylized Fire / Plasma`, `World-Space Snow / Moss Top`, `Stylized Wind-Sway Foliage`, `Cyber Glitch Terminal`, `Blank`.
- **Pro 3D Material Preview Turntable:**
  - **7 мешей:** многосоставной **Studio Shader Ball** (внешняя сфера + орбитальное кольцо + внутреннее тёмно-хромовое ядро для проверки прозрачности и преломления!), `Sphere`, процедурный гранёный `Crystal`, `Torus`, `Cube`, `Capsule`, `Plane`.
  - **4 схемы света:** `Neon`, `Daylight`, `Sunset`, `Dark`.
  - **3 фона:** `Sky BG`, `Alpha Grid` (шахматная сетка для контроля прозрачности/Dissolve), `Void Black`.
  - Переключатели `Bloom`, `Wire`, `Spin`, `Rst`, орбита ЛКМ, зум колёсиком и живой счётчик строк GLSL + бейджи `3D Bump` / `Vertex FX` / `Cel Light` / `Refract` / `Depth FX`.
- **1-клик экспорт:** **`Save .gdshader`**, **`Save .tres Mat`** (готовый drag-and-drop `ShaderMaterial` с выставленными цветами/параметрами!) и **`Apply to Selected Mesh`**.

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

## Горячие клавиши

| Хоткей / Жест | Действие |
| :--- | :--- |
| **ПКМ по пустому полю** / `Shift + A` | Открыть поиск нод |
| **ПКМ по ноде** | Контекстное меню ноды (Solo / Duplicate / Disconnect / Group / Delete) |
| **Перетащить провод в пустоту** | Smart Context Drop (фильтрованное меню + авто-`Delta Time`) |
| **Двойной клик по проводу** | Вставить Reroute-точку (`•` / `▶`) |
| `F` | Вписать весь граф в окно (`Fit View`) |
| `Ctrl + Z` / `Ctrl + Y` | Undo / Redo (включая перемещение нод и групп) |
| `Ctrl + D` | Дублировать выделенные ноды со связями |
| `Ctrl + G` | Обернуть выделенные ноды в цветную группу (`GraphFrame`) |
| `Ctrl + S` | Сохранить и скомпилировать (`.gd` / `.gdshader` / `.tscn`) |

---

## Проверка автотестами (Headless)

```powershell
godot --headless --path . --script res://tools/compile_all_graphs.gd
```

Проверяет за один прогон: все **10 VFX пресетов** (`.tscn`), все **15 шейдер-пресетов** (`.gdshader` + `Solo Preview`), все **4 графа арены + 12 логических шаблонов** (`GDScript.reload()`, C#, C++, `lint=0`), 3 живые `SceneTree`-симуляции и монтирование всех 3 вкладок `StudioShell`.

## Лицензия

[MIT](LICENSE)

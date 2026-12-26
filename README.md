# 《烬城：末班撤离》 / ASHFALL: LAST EXIT

> 本作由 AI 助手「AI 自留地」与人类伙伴协作完成。公开仓库：<https://github.com/3140264517qqcom/ashen-last-exit>

> 零点四十，别回头。

第一人称 3D 恐怖末日逃杀。女性主角 **林栖**（28 岁，澜城地铁信号工程师）在灰潮爆发第 19 夜醒来，必须在 00:40「净化协议」启动前，穿过断电的归鸿站，接通信号中继，登上最后一班撤离列车——并决定，谁有资格坐在那班车上。

- 引擎：Godot 4.8（Forward+，Windows 64 位）
- 3D 制作：Blender 4.5.9 LTS（关卡、列车、角色、怪物、第一人称手部、主视觉与结局插画）
- 语言：简体中文
- 时长：首周目约 25–40 分钟；含 5 个主线结局 + 1 个失败结局与 1 条完整同伴支线
- 分发：Windows 单文件可执行程序，不联网、不安装

![标题画面](docs/screenshots/01_title.jpg)

## 核心特色

| 要求 | 本作的实现 |
|---|---|
| 恐怖末日逃杀 | 封锁区「澜城」、00:40 净化倒计时、断电地铁站、回响者追逐与死亡重试 |
| 主控为女性 | **林栖**，28 岁信号工程师；剧情、HUD、第一人称手套/红绳、主视觉与全部结局均以她为中心 |
| 3D 用 Blender | 全部 3D 场景、道具、三节编组列车、回响者、小满、林栖与第一人称手部均由 Blender 脚本建模并导出 `.glb`；`.blend` 源文件保存在 `../art_source/AshenLastExit/` |
| 突脸 | 配电室恢复供电后第一次突脸、中继室解谜后的第二次突脸、追逐被追上/超时的死亡突脸——3D 回响者直接贴到镜头前，配合专属尖叫、镜头震动与画面撕裂 |
| 解密环节 | 配电柜五回路合闸逻辑题、5×4 载波回路旋转接线题、两处四位密码键盘（药柜 `1907` / 发车台 `4013`）；全部线索都藏在可阅读的场景记录里 |
| 剧情 | 妹妹林遥失踪与「归鸿计划」真相；值班日志、寻人启事、公告、白板、便条、蜡笔画、录音与真相档案共 9 份记录 |
| 不同支线 | 小满支线（发现→取药→注射→是否带她同行）、真相支线（录音/终端/是否广播）、对周渡的信任选择 |
| 角色情感互动 | 与周渡的电台对话、与小满的对话/承诺/注射/同行，有小满跟随、对话与结局演出；周渡的坦白与自我救赎 |
| 选择影响结局 | 是否救下小满、是否带她上车、最后是否广播、是否让出座位——共同决定 5 个主线结局；失败另有 1 个结局 |

## 画面预览

| | |
|---|---|
| ![停电的信号调度室](docs/screenshots/03_signal_room.jpg) | ![恢复供电后的站厅](docs/screenshots/05_hall_power.jpg) |
| 信号调度室 / 应急供电 | 站厅 / 恢复照明后 |
| ![药房的小满](docs/screenshots/06_pharmacy_xiaoman.jpg) | ![配电柜谜题](docs/screenshots/07_breaker_puzzle.jpg) |
| 临时医务点与小满 | 主配电柜 · 应急回路谜题 |
| ![B2 站台](docs/screenshots/11_platform.jpg) | ![载波回路谜题](docs/screenshots/13_circuit_puzzle.jpg) |
| B2 站台层与归鸿号 | 中继终端 · 载波回路谜题 |
| ![追逐](docs/screenshots/15_chase.jpg) | ![最终抉择](docs/screenshots/17_finale_choice.jpg) |
| 回响者追逐 | 最终抉择（三人选项） |
| ![结局：长夜将尽](docs/screenshots/18_ending_dawn.jpg) | ![突脸瞬间（含剧透）](docs/screenshots/16_jumpscare.jpg) |
| 结局演出「长夜将尽」 | 回响者突脸（实机 3D） |

> 更多 24 张 1280×720 截图见 [docs/screenshots](docs/screenshots/)。

## 立即游玩

**直接运行（推荐）**

```
build\AshenLastExit.exe
```

工作区外的发布压缩包位于 `../dist/烬城_末班撤离_Windows版_v1.0.zip`，解压后双击 `AshenLastExit.exe` 即可。无需安装 Godot 或联网。首次运行可能需要几秒加载着色器。

**内容提示**：本作包含突然惊吓（Jump Scare）、闪烁画面、密集恐惧风格的菌丝/突脸、血液与死亡描写、窒息/封闭空间。建议佩戴耳机、在光线充足的环境游玩；对闪光或惊吓敏感者请谨慎。

### 操作

| 按键 | 功能 |
|---|---|
| `W A S D` / 方向键 | 移动 |
| 鼠标 | 视角 |
| `Shift` | 奔跑（追逐段必须使用） |
| `E` | 交互 / 拾取 / 阅读 / 推进对话 / 关闭记录 |
| `F` | 开关手电筒 |
| `Tab` | 打开/收起手记（目标、状态、已读记录） |
| `Esc` | 暂停 / 关闭当前面板 / 返回 |
| 鼠标左键、空格、回车 | 推进对话 / 点击选项 |
| `1–5` | 对话选项 / 配电柜回路切换 |
| 数字键、Backspace、Enter | 密码键盘输入 |

### 存档与档案

- 无需手动存档；追逐失败后可从「再次醒来」回到 B2 中继室门口重试。
- 已解锁的结局与音量/灵敏度/全屏设置写入 `%APPDATA%\Godot\app_userdata\烬城：末班撤离\ashes_meta.cfg`。
- 结局档案共 6 格：5 个主线结局 + 1 个失败结局；未解锁时会显示一句线索。

## 剧情与结局（无剧透）

- 五章流程：**醒来 → 恢复供电 → 药房与配电室 → 下到站台 → 最后三分钟**。
- 5 个主线结局：`长夜将尽`、`回声`、`灰烬同行`、`空座`、`无人作证`；失败结局：`留在零点`。
- 关键选择：
  1. 是否在药房帮助小满，是否为她打开药柜并注射稳定剂；
  2. 是否带小满一起下到 B2 站台；
  3. 最终是否把林遥的录音发向全城，以及是否把座位让给小满、自己留下。
- 完整无剧透提示与全分支文字攻略见 [docs/完整流程与结局攻略.md](docs/完整流程与结局攻略.md)（含全部密码与谜题答案，请先自行游玩）。

## 3D / Blender 资产说明

所有游戏内 3D 内容均为本作原创，由 Blender Python 脚本在 Blender 4.5.9 LTS 中建模/渲染：

| 文件 | 内容 |
|---|---|
| `assets/models/level_b1.glb` | B1 站厅、信号调度室、临时医务点、配电室、南侧通道与 B2 入口（约 7.5 MB，含墙面/地面/门框/灯具/管线/海报等） |
| `assets/models/level_b2.glb` | B2 站台层、信号中继室、轨道、长椅、售货机、立柱、菌丝群落等（约 6.0 MB） |
| `assets/models/train.glb` / `train_door.glb` | 三节编组「归鸿号」末班列车：车头大灯、挡风玻璃、LED 目的地牌、车窗、转向架、暖光门厅与可滑动车门 |
| `assets/models/echo.glb` | 回响者：可程序化摆姿的完整躯干/头/下颌/双臂/双腿/肘膝、菌丝冠、发光孢子囊与肋骨；70 余个独立网格 |
| `assets/models/xiaoman.glb` | 苏小满：雨衣、书包、绷带、兔子玩偶、可摆姿的头/双臂/双腿 |
| `assets/models/linqi.glb` | 林栖：橙色救援服、反光条、背包、手电、红绳手链（主视觉与结局渲染使用） |
| `assets/models/fp_hands.glb` | 第一人称右前臂、手套握持手电筒与红绳 |
| `assets/renders/title_bg.png` | Blender/Eevee 渲染的 1920×1080 主视觉（站台、归鸿号、林栖背影与远处的回响者） |
| `assets/renders/ending_dawn.png` `ending_echo.png` `ending_alone.png` | Blender/Eevee 渲染的 1600×900 结局插画 |

`.blend` 源文件：

- `../art_source/AshenLastExit/AshenLastExit_station.blend`
- `../art_source/AshenLastExit/AshenLastExit_characters.blend`
- `../art_source/AshenLastExit/AshenLastExit_keyart.blend`

重新生成资产（可选）：

```powershell
python tools/gen_textures.py                         # 贴图/标识/海报/贴花
& 'C:\Users\31402\AppData\Local\Programs\Blender\blender-4.5.9-windows-x64\blender.exe' `
  --background --factory-startup --python tools/build_level.py
& 'C:\...\blender.exe' --background --factory-startup --python tools/build_characters.py
python tools/gen_audio.py                            # 60 个合成 WAV
& 'C:\...\blender.exe' --background --factory-startup --python tools/render_keyart.py -- title
& 'C:\...\blender.exe' --background --factory-startup --python tools/render_keyart.py -- endings
& 'C:\...\blender.exe' --background --factory-startup --python tools/render_ending_door.py
```

> 说明：Blender 自带 Python 不含 Pillow，`gen_textures.py` 请先用系统 Python 运行；若手动重新生成，需重新执行一次 Godot 导入（`--headless --path . --import`）。
> 声明的「约 30 种贴图 / 60 个音效与音乐 / 8 个 GLB」均可在 `assets/` 下核对。

## 项目结构

```
AshenLastExit/
  project.godot / export_presets.cfg / scenes/main.tscn
  scripts/
    main.gd             主流程：世界/碰撞/灯光/音频/交互/章节状态/追逐/结局
    player.gd           第一人称控制器：WASD、奔跑、手电、手部摆动、脚步、镜头震动
    ui.gd               CanvasLayer：标题、HUD、记录、手记、暂停、设置、结局档案、终章
    dialogue_box.gd     打字机对话、底部电影字幕、分支选项卡
    puzzle_ui.gd        配电柜、载波回路旋转、密码键盘三种弹层
    echo_actor.gd       回响者程序化动画/摆姿
    companion_actor.gd  小满面包屑跟随/程序化行走/蹲姿
    story_data.gd       9 份记录、序章、结局文本
    ui_style.gd         色彩、字体、按钮、面板组件
  shaders/post_process.gdshader   胶片颗粒/暗角/危险红边/色散/撕裂/闪光
  assets/models, audio, textures, signs, decals, fonts, renders, ui
  docs/                 设计书、完整攻略、测试报告、美术与音频生产说明、精选截图
  tests/                自动化测试（26 项空间/移动测试、56 项全流程检查等）与开发截图
  tools/                可复现的资源生成脚本（Blender / 音频 / 贴图）
  build/AshenLastExit.exe
```

## 设计与制作文档

- [设计书 v1.0](docs/设计书.md)：世界观、角色、流程、谜题、分支/结局矩阵、恐怖节奏、UI/美术/技术架构
- [完整流程与结局攻略](docs/完整流程与结局攻略.md)：全密码、谜题步骤、五结局达成条件、失败重试
- [测试报告](docs/测试报告.md)：自动化测试结果、实机截图验收、性能与导出验证
- [美术与音频生产说明](docs/美术与音频生产说明.md)：Blender 管线、合成器设计、资产清单
- [字体授权说明](FONT_LICENSES.md)

## 开发与测试

引擎路径：`C:\Users\31402\AppData\Local\Programs\Godot\Godot_v4.8-stable_win64_console.exe`

```powershell
# 全流程逻辑（56 项检查）
& $godot --headless --path . --script res://tests/playthrough_test.gd
# 交互射线可达性 + 六处门洞/卷帘门移动测试（26 项）
& $godot --headless --path . --script res://tests/mechanics_test.gd
# 5 条主线结局路由 + 失败后重试 + 重新开始
& $godot --headless --path . --script res://tests/routing_test.gd
# 真实键盘输入（E/F/Tab/Esc/数字键）
& $godot --headless --path . --script res://tests/input_flow_test.gd
# 窗口模式：截图巡礼
& $godot --path . --resolution 1280x720 --script res://tests/shot_gameplay.gd
& $godot --path . --resolution 1280x720 --script res://tests/shot_ui.gd
& $godot --path . --resolution 1280x720 --script res://tests/shot_finale.gd
# 导出 Windows 单文件
& $godot --headless --path . --export-release "Windows Desktop" "build/AshenLastExit.exe"
```

测试脚本退出时 Godot 会报告对象/RID 泄漏（无头模式下不释放 GPU 资源所致），不影响测试结果；请以输出末尾的 `RESULT ... fails=0` 为准。

## 已知限制

- 仅提供 Windows 64 位版本与简体中文，无手柄/触屏/移动端适配，无配音（周渡的电台声与对话均为文字 + 合成音效）。
- 游戏为一次性流程，无章内手动存档；追逐失败可原地点重试，退出游戏后需重新开始。
- 3D 角色采用风格化低多边形造型（Blender 程序化建模），不是写实扫描模型；怪物与主角/小满使用硬边分段动画而非蒙皮骨骼。
- 全屏选项可在标题/暂停菜单设置中切换；更改分辨率由 1280×720 画布 UI 自动拉伸适配。
- 画面较暗是刻意设计；若显示器偏暗，建议提高主音量以外也适当提升显示器亮度。

## 字体与授权

- 游戏代码、关卡、模型、贴图、文字、合成音乐与音效均为本作原创生成。
- 字体：Noto Sans SC、Noto Serif SC、Source Han Serif SC（SIL Open Font License 1.1）；DejaVu Sans Mono（Bitstream Vera / DejaVu 许可）。详见 [FONT_LICENSES.md](FONT_LICENSES.md)。

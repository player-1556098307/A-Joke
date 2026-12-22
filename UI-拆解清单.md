# AJOKE 2.0 · 全部 UI 白模与设计进度

[全部白模](prototype/ui_map_prototype.html#overview)　·　[11 个主页面](prototype/ui_map_prototype.html#pages)　·　[本轮更新](prototype/ui_map_prototype.html#updates)　·　[UI 设计规范](UI-设计规范.md)　·　[试玩流程](试玩说明.md)

## 当前进度 · 2026-12-22

**M03 系统设置已接入 [B 版左侧目录](prototype/m03_settings_prototype.html?variant=B)，四个分类均已移除底部提示栏。** 现役清单从 93 项增至 95 项，保留原编号，新增 M08 封面主题、M09 退出游戏确认。四套主题、八张人物图和六层票券属于同一套界面，不按素材数量重复计数。

| 本轮条目 | Godot 实装进度 | 白模与实机 | 尚待复核 |
|---|---|---|---|
| M01 启动与进入 | 已实装 · 票根先退、人物和菜单依次显现，修复隐藏入口误触和悬停抢焦点 | [白模](prototype/ui_map_prototype.html#M01) · [首帧](prototype/review/M01.png) · [过渡录像](prototype/review/M01-entry.mp4) · [前后对照](prototype/review/M01-compare.mp4) | 真实冷启动、声音与实体设备 |
| M02 主菜单 | 已实装 · 保留双人半身布局，三模式底排，设置与退出在右下 | [白模](prototype/ui_map_prototype.html#M02) · [分区尺寸](prototype/m02_menu_prototype.html?variant=live) · [实机](prototype/review/M02.png) | 新字标的五处细节、大黑塔最新剪刀手仍待美术确认 |
| M03 系统设置 | 已实装 · 左侧目录、右侧票纸、按页恢复、外层背景联动 | [B 版交互稿](prototype/m03_settings_prototype.html?variant=B) · [白模](prototype/ui_map_prototype.html#M03) · [实机](prototype/review/M03.png) · [操作录像](prototype/review/M03.mp4) | 触屏真机与实体手柄 |
| M04 声音 | 已实装 · 音效开关、四条音量滑杆、四种试听 | [白模](prototype/ui_map_prototype.html#M04) · [实机](prototype/review/M04.png) | 设备中文合成语音 |
| M05 对战与显示 | 已实装 · 单机倒计时为零时显示「不限时」，保留速度与显示设置 | [白模](prototype/ui_map_prototype.html#M05) · [实机](prototype/review/M05.png) | 桌面全屏与窗口切换 |
| M06 联机房间 | 已实装 · 服务器地址和六项房间时限 | [白模](prototype/ui_map_prototype.html#M06) · [实机](prototype/review/M06.png) | 移动端软键盘 |
| M08 封面主题 | 已实装 · 上方实时预览，下方四选一，即选即存 | [白模](prototype/ui_map_prototype.html#M08) · [实机](prototype/review/M08.png) · [逆向阶梯](prototype/review/M08-stairs-B.png) | 触屏真机和实体手柄操作 |
| M09 退出游戏确认 | 已实装 · 桌面弹窗，取消优先，关闭后回到退出按钮 | [白模](prototype/ui_map_prototype.html#M09) · [实机](prototype/review/M09.png) | 仅限桌面，和对战内 B09 分开验收 |

本轮共 **8 项已实装、87 项保留结构白模**。进度指本轮新版设计覆盖范围。保留白模的条目中有许多已有可运行的功能，不能据此计算游戏开发完成率。H01–H04 只作历史索引。独立网页的主菜单和设置仍按原布局记录。

### M01 原生启动

- 使用 [1920×1080 启动图](assets/sky/menu/boot.png)，按比例铺满。构图源为 [入场券](prototype/review/M01.svg)、[云海底稿](prototype/review/M01-sky.png)和 M02 共用的 [AJOKE 字标](assets/sky/menu/ajoke.svg)。票面三个手势只作印记，不是按钮。
- 静态画面随加载显示。0.56 秒的动态段先将票底换成同一幅[无票云海](assets/sky/menu/boot_sky.png)，主票上收，双侧票根分离淡出后再显现人物和底部入口。对齐 M02 字标后纸面淡去。首次进入自动完成，简化特效跳过动态段，返回不重播。
- 入口隐藏时点击、触摸或确认只跳过，悬停不抢焦点。图文可辨后可首击直达。键盘与手柄首次方向输入仍会导航。独立网页维持原入口。
- **2026-12-22 入场复核**　首轮 96/100，因隐藏控件抢焦点退回。修复后第二轮 50 个检查点全部通过。与[原录像](prototype/review/M01.mp4)同配对、同背景的 60 Hz 录制中，150 毫秒窗口内全画面平均 Y′ 码值最大变化从 40.9 降至 29.4。复测 1600×720 下旧误触点 (350,561)，按住再松开保留主页，随后独立点击只进入一次选人。固定步进与模拟输入未覆盖真实冷启动耗时、音画同步和实体设备。

### M02 与 M08 共用的封面

| 分层 | 当前实现与约束 | 工程位置 |
|---|---|---|
| 背景 | A 鲸游云海有漂移云层、鲸、流星和星光。B 悬浮深海有波面折射、水母、远近鱼群和气泡。C 蚀日尖塔有星盘、黑色天体和红云。D 逆向阶梯的正梯通向暖门，右上方的支路连同扶手翻转至倒悬门廊 | [背景](ui/menu/cover_sky.gd) · [材质](ui/menu/surface.gdshader) |
| 左右角色 | 8 张独立透明图，启动抽两名不同角色，计左右顺序共 56 种。允许相同手势。换边整人翻转，保留肩、前臂和眼睑的关系。进入设置、换主题和回到首页不重抽 | [角色池](ui/menu/cover_cast.gd) · [关节与眨眼](ui/menu/cover_actor.gd) · [人物素材](assets/sky/menu/cast/) |
| 手势选稿 | 石头为迈特凯、鸣人、水门。剪刀为佐助、小樱、大黑塔。布为卫宫、奥伯龙。佐助用确认的图 1，奥伯龙用 B，水门用 A。大黑塔保留已确认的短前臂，手部使用待复核稿 | [左右角色分层](ui/menu/cover_actor.gd#L12) |
| 字标 | AJOKE 居中，A 钥匙孔、J 弯月、O 眼睛、K 剪刀、E 笑嘴。中上部留给字标，不压脸和手势 | [可编辑字标](assets/sky/menu/ajoke.svg) |
| 模式票券 | 从下到上为底影、票面、印刷纹样、徽记、双行文字、票根。热区固定，焦点与票面升降分离。整张可点，子层不拦截 | [票券](ui/mode_portal.gd#L26) · [热区](ui/mode_portal.gd#L82) |
| 系统入口 | 首页取消版本与提示，封面选择只在 M03 → M08。桌面有设置、退出，移动端只显示设置。主题保存在 `user://settings.cfg` 的 `display/menu_theme`，默认 A。M05 简化特效停用循环动画 | [菜单](scenes/main_menu.gd#L100) · [设置](scenes/settings.gd#L138) · [存储](core/settings_manager.gd#L40) |

**验证记录**　Godot 4.7.2，2026-12-21。检查过 1280×720、1920×1080、2560×1440、1920×1200 和 2520×1080 的布局。菜单与选人回归 274 项、设置及导航交互 40 项通过。另检查 56 种组合的前臂活动边界和重启恢复。手柄为模拟输入。M02、M03、M08、M09 截图使用同一组人物和主题。M01 的实机过渡单独录制。

**逆向阶梯复核 · 2026-12-22**　[冻结评分标准](prototype/review/M08-stairs-rubric.md) 共 50 个检查点。首轮 94/100，奥伯龙抬手遮住翻转处、两指贴梯梁、卷发贴倒门平台。第二轮将支路移至字标右下方，60 张画面评审为 100/100，无缺证及否决项。接入后复测的 51 张 Godot 画面与送审稿逐张一致，菜单与选人回归 276 项通过。此结论仅覆盖主题 D。[B 版设置外层](prototype/review/M08-stairs-B.png) 使用压暗的[云城远景](assets/sky/menu/stairs_sky.png)，[翻转梯桥](assets/sky/menu/stairs_route.png) 只出现在封面与预览中。

[早期四版布局](prototype/m02_menu_prototype.html?variant=all) 仅供追溯。旧布局 A–D 与现行背景主题 A–D 是两套不同的编号。

### M03 原生设置 · B 版

四个分类取消底部提示栏，票纸下半部留给控件。声音页在试听按钮内短暂显示静音或语音不可用状态。对战与显示页的倒计时设为零时直接显示「不限时」。封面主题同步更新设置页远景与上方动态预览，返回后保留封面配对。见[布局与交互](scenes/settings.gd)、[控件绘制](ui/menu/settings_style.gd)和[背景遮色](ui/menu/settings_veil.gdshader)。

**验证记录 · 2026-12-22**　Godot 4.7.2 已检查 960×540、1280×720、1920×1080、1600×720 和 960×720。菜单与选人回归通过 296 项。使用独立存档验证鼠标、键盘、模拟手柄和模拟触摸、按页恢复以及重启读取。录像为静音采集。


## 覆盖范围

按玩家能看到、能操作的内容拆分。一个页面可以同时承载多个控件和状态。弹窗类包含占用局部区域的阻断式确认。控件按家族计，重复角色、技能、资源和文案不另计。各条目的源码定位按当前工作区核对。已做实机检查的范围见上方验证记录。

| 主页面 | 页面内状态 | 弹窗与局部选择 | 共用控件 | 演出与反馈 | 现役合计 | 另列历史 |
|---:|---:|---:|---:|---:|---:|---:|
| 11 | 27 | 33 | 13 | 11 | 95 | 4 |

原生端共 16 个场景文件。11 个主场景之外，[game_ui](scenes/game_ui.tscn)、[dialogue_box](scenes/tower/dialogue_box.tscn)、[tower_floor_transition](scenes/tower/tower_floor_transition.tscn) 是嵌套界面，另两个为已下架战棋。运行时创建的祝福层、选择窗等也已纳入。网页单独按 [HTML](browser/index.html) 和 [JS](browser/game.js) 中的视图和弹窗映射。服务器、编辑器插件、测试场景、旧原型以及无独立画面的网络脚本不计为玩家页面。

### 三条路线

- **经典**　M02 主菜单 → C01 选人 → B01 战场 → A01 黑白配（五人以上）或 A02 猜拳 → A04 揭示 → A05 加赛或 A07 行动 → 视技能进入 A09–11 或 D 类 → 新回合 / R01 观战 / R04 结算。黑白配只有一人晋级时直接获得行动权。
- **联机**　M02 → N01 大厅 → N04 房间选人 → N06 准备与开始 → B01 → R04 → N01。合作房在原生转 T03，在网页沿用 N04。连接与恢复见 X02–05。
- **尖塔**　M02 → T01 组队 → T06 塔门（原生单人新开）→ T07 层间提示 → T08 战场 ↔ T10 对话 → T12 祝福 → T13 等待 → 下一层。续关从 T05 恢复，胜负终局走 T14。网页简化了剧情与过场。

### 继续推进

下一批建议先看 [C01 经典选人](prototype/ui_map_prototype.html#C01)，连看 [筛选 C02](prototype/ui_map_prototype.html#C02)、[角色与技能 C03](prototype/ui_map_prototype.html#C03)、[立绘 C04](prototype/ui_map_prototype.html#C04) 和 [演练 C05](prototype/ui_map_prototype.html#C05)。确认选人、查看详情、调整人数、开局和返回路径，再接 B01 → A02 → A07 → A09 → R04。第二遍补 A01、A05、A11、八人密度及取消路径。

以下勾选只表示整批设计评审已确认。某一处已实装或自动化检查通过，不代替整批签收。

## 分批推进

- [ ] **00 U · 公共控件与适配**（7 项，先行）　先统一位置、触控与遮挡规则。 用 960×540 排版，横屏 20∶9、4∶3 和触屏安全区均有可点的返回或取消。
- [ ] **01 M · 启动、主菜单与设置**（9 项，依赖 U）　原生 M01–M06、M08、M09 已实装。新版仅覆盖 Godot，独立网页仍走 M07。
- [ ] **02 C · 选人与角色资料**（5 项，依赖 U M）　先做一套角色列表与资料，给经典、房间、尖塔共用。 能完成选人、查看技能和立绘、返回列表、调整人数并开局。
- [ ] **03 B · 共用战场与状态**（11 项，依赖 U C）　站位、名牌、个人信息及顶栏先固定，给下方操作留空。 对照 2、4、8 人及尖塔敌我分组。减员、复活、回溯时遮挡关系正确。
- [ ] **04 A · 手势、技能与目标**（11 项，依赖 B）　在同一战场切换操作区，走通取得行动权到释放技能。 走通 4 人出拳、5 人以上黑白配、加赛、瞄准取消和生命支付。
- [ ] **05 R · 离场、结算与回看**（8 项，依赖 B A）　先闭合经典单局，再扩展角色特例。 从淘汰或胜利抵达正确结果，能重开、换人、返回或查看记录。
- [ ] **06 D · 角色特殊选择**（14 项，依赖 A）　用二选一、候选列表、多步选择和逐段分配组织 14 个事件。 每种事件都有明确决策人、目标、代价和结束条件。重复消息不能重复提交。
- [ ] **07 N · 联机大厅与房间**（9 项，依赖 M C B A R D）　沿用选人和座位，在相同空间区分房主、成员与 AI。 房主与成员可走完建房、加人、换位、准备、开战和回厅。网页保留房间码路径。
- [ ] **08 T · 慈悲尖塔**（14 项，依赖 C B A D N）　复用选人与战斗，补组队、存档、剧情、奖励及终局。 分别看单人、带 AI 和联机合作，覆盖续关、待选祝福、失败与通关。
- [ ] **09 X · 跨页面异常与反馈**（7 项，贯穿各批）　分散在各阶段处理，最后集中演练中断恢复。 加载、断线、托管、恢复失败、存档冲突都能看出当前状态和下一步。

### 共用结构与边界

| 共用部分 | 使用位置 | 单独检查 |
|---|---|---|
| C02 列表、C03 资料、C04 立绘 | C01、N04、T01 | 保留同一选中逻辑，底栏分别给人数、座位和队伍 |
| B02–05 战场信息、A 类操作区 | B01、T08 | 手势、等待、技能、瞄准只出现当前需要的一组。战报和说明分层 |
| U06 选择容器 | D01–06、D08 二选一，D07、D11–13 列表，D09、D14 多步，D10 逐段 | 限时决策与可选详情分开，网络重同步保留同一选择进度 |
| T09 对话 | T06、T07、T10 | 点击补全文本、继续、分支、跳过各自有命中范围 |
| R04 与 T14 结算 | 普通局与尖塔分支 | 原生统计深度不同，网页共用 R08 |
| X 类异常 | C、B、N、T 相关流程 | 和触发页一同排，不留到最后才补返回路径 |

### 端别口径

- 原生指 Windows、Android 的 Godot 客户端。网页指独立浏览器客户端。各行的适用栏优先标注独占端，否则说明使用场景，端差写在核对栏。
- 桌面有退出和全屏选项。独立网页有全屏入口，竖屏另有横放提醒。Godot 的封面主题和退出确认单列为 M08、M09。原生公开房间依赖匹配服务，网页通过房间码加入。
- 每批复核 16∶9、20∶9、4∶3，下方操作栏和滚动区同时看鼠标与触屏。当前表格描述功能范围，白模简图的尺寸是讨论用近似值。

## 逐项索引

### U · 公共控件与适配（7）

| 编号 | 形态 / 适用 | 功能 | 信息与图像占位 | 按钮与操作 | 需核对的状态 | 源码定位 |
|---|---|---|---|---|---|---|
| [U01](prototype/ui_map_prototype.html#U01) | 组件 / 全局 | 安全区与页面容器 | 全屏底图、内容安全区、上下操作带 | 横向扩展或加高，滚动区独立 | 960×540 基准，不能把四角操作裁掉 | [project.godot:40](project.godot#L40) · [sky_theme.gd:74](ui/sky_theme.gd#L74) · [game.js:40](browser/game.js#L40) |
| [U02](prototype/ui_map_prototype.html#U02) | 组件 / 全局 | 导航与按钮 | 标题、文字键、图标键、开关、页签和模式票券 | 返回、确认、切换。M02 的三张票券共用固定热区规则 | 底影、票面、印刷、徽记、双行文字和票根分层。检查悬停、按下、焦点及禁用 | [mode_portal.gd:26](ui/mode_portal.gd#L26) · [mode_portal.gd:82](ui/mode_portal.gd#L82) · [rail_button.gd:14](ui/menu/rail_button.gd#L14) · [sky_theme.gd:60](ui/sky_theme.gd#L60) · [sky_glyph.gd:1](ui/sky_glyph.gd#L1) · [game.css:1](browser/game.css#L1) |
| [U03](prototype/ui_map_prototype.html#U03) | 组件 / 全局 | 输入与数值调节 | 文本框、滑杆、步进器、选项 | 键入、提交、增减、选择、切换 | 空值、边界、输入焦点与触屏软键盘 | [settings.gd:192](scenes/settings.gd#L192) · [lobby.gd:29](scenes/net/lobby.gd#L29) · [game.js:141](browser/game.js#L141) |
| [U04](prototype/ui_map_prototype.html#U04) | 组件 / 全局 | 列表、卡片与滚动 | 卡图、角标、行文本、滚动条 | 点按、拖动、惯性、长按 | 头像、卡间隙、滚动条起拖均不误选 | [sky_roster.gd:154](ui/sky_roster.gd#L154) · [skill_card.gd:1](ui/skill_card.gd#L1) · [game.css:1](browser/game.css#L1) |
| [U05](prototype/ui_map_prototype.html#U05) | 组件 / 全局 | 头像、图标与插图槽 | 独立左右封面角色、头像、战斗小人、全身像、技能图、祝福图 | 按角色与技能归属取图 | 封面两侧独立取图，换边时整人翻转。战斗缺立绘或动作时保留头像，核对变身和同名技能 | [cover_actor.gd:12](ui/menu/cover_actor.gd#L12) · [cover_cast.gd:5](ui/menu/cover_cast.gd#L5) · [sky_actor.gd:1](ui/sky_actor.gd#L1) · [profile_art.gd:1](ui/profile_art.gd#L1) · [skill_art.gd:66](ui/skill_art.gd#L66) · [game.js:94](browser/game.js#L94) |
| [U06](prototype/ui_map_prototype.html#U06) | 组件 / 全局 | 弹窗与提示层 | 遮罩、标题、描述、列表、底部按钮、短提示 | 关闭、取消、确认或必须作答 | 可关闭窗口与强制作答分开。遮住底层点击，长文可滚动 | [main_menu.gd:115](scenes/main_menu.gd#L115) · [battle_choices.gd:7](ui/battle_choices.gd#L7) · [game_ui.gd:208](ui/game_ui.gd#L208) · [game.js:61](browser/game.js#L61) |
| [U07](prototype/ui_map_prototype.html#U07) | 反馈 / 全局 | 切场与简化动效 | 场景遮罩、过渡、可交互内容 | 切换场景或预览主题，支持简化特效 | 简化时停用背景和角色循环，并直接切换主题。遮罩不得拦截网络响应或把点击传给下一页 | [scene_manager.gd:24](core/scene_manager.gd#L24) · [cover_stage.gd:30](ui/menu/cover_stage.gd#L30) · [cover_sky.gd:44](ui/menu/cover_sky.gd#L44) · [game.js:76](browser/game.js#L76) |

### M · 启动、主菜单与设置（9）

| 编号 | 形态 / 适用 | 功能 | 信息与图像占位 | 按钮与操作 | 需核对的状态 | 源码定位 |
|---|---|---|---|---|---|---|
| [M01](prototype/ui_map_prototype.html#M01) | 反馈 / 原生 | 启动与进入 | 赛璐璐云海、金色日轮、斜向入场券、五字母 AJOKE 字标和石头剪刀布印记 | 自动进入 M02。入口隐藏时首击只跳过，显现后首击直达，方向输入可立即导航 | 简化特效跳过动态段。返回菜单不重播。独立网页直接到首页，恢复提示见 X05 | [project.godot:18](project.godot#L18) · [main_menu.gd:22](scenes/main_menu.gd#L22) · [main_menu.gd:193](scenes/main_menu.gd#L193) · [boot_ticket.gd:15](ui/menu/boot_ticket.gd#L15) · [boot_ticket.gdshader:9](ui/menu/boot_ticket.gdshader#L9) |
| [M02](prototype/ui_map_prototype.html#M02) | 页面 / 全局 | 主菜单 | Godot 动态背景、两侧独立半身角色、居中 AJOKE 字标、底部三张模式票券、右下系统按钮 | 经典对战 → C01，联机对战 → N01，慈悲尖塔 → T01，设置 → M03，桌面退出 → M09 | 启动抽取两名不同角色，返回和换主题都保留。背景只在 M08 切换。主菜单已移除提示与版本号。独立网页仍用左列、全屏和 M07 | [main_menu.gd:7](scenes/main_menu.gd#L7) · [main_menu.gd:100](scenes/main_menu.gd#L100) · [cover_stage.gd:15](ui/menu/cover_stage.gd#L15) · [cover_cast.gd:19](ui/menu/cover_cast.gd#L19) · [mode_portal.gd:26](ui/mode_portal.gd#L26) · [index.html:15](browser/index.html#L15) |
| [M03](prototype/ui_map_prototype.html#M03) | 页面 / 原生 | 系统设置 | 左侧返回与四类目录，右侧票纸含标题、恢复本页默认值和设置项 | 声音 M04、对战与显示 M05、联机房间 M06、封面主题 M08。返回 M02 | 默认打开声音。重置只影响当前页。返回键、Esc 或手柄 B 返回菜单，封面配对不变 | [settings.gd:21](scenes/settings.gd#L21) · [settings.gd:87](scenes/settings.gd#L87) · [settings.gd:309](scenes/settings.gd#L309) · [settings.gd:337](scenes/settings.gd#L337) |
| [M04](prototype/ui_map_prototype.html#M04) | 状态 / 原生 | 声音 | 游戏音效开关，音乐、音效、环境、语音滑杆及百分比 | 确认、聚气、护盾、语音试听 | 静音或语音不可用时在试听按钮内短暂反馈 | [settings.gd:234](scenes/settings.gd#L234) |
| [M05](prototype/ui_map_prototype.html#M05) | 状态 / 原生 | 对战与显示 | 单机倒计时、演出速度、AI 速度 | 慢中快、简化特效、桌面全屏 | 倒计时为零时显示不限时。本地演出速度不改变网络计时。简化特效也作用于 M02、M08 | [settings.gd:263](scenes/settings.gd#L263) · [cover_cast.gd:19](ui/menu/cover_cast.gd#L19) |
| [M06](prototype/ui_map_prototype.html#M06) | 状态 / 原生 | 联机房间默认值 | 服务器地址、六项时限 | 修改并保存建房默认值 | 地址留空用默认服务，房内调整见 N08 | [settings.gd:282](scenes/settings.gd#L282) · [room_turns.gd:8](core/net/room_turns.gd#L8) |
| [M07](prototype/ui_map_prototype.html#M07) | 弹窗 / 网页 | 网页设置 | 音乐、音效、速度、快捷键说明 | 切换全屏、完成或关闭 | 可从首页或战斗菜单打开，关闭回原页面 | [game.js:69](browser/game.js#L69) · [game.js:704](browser/game.js#L704) |
| [M08](prototype/ui_map_prototype.html#M08) | 状态 / 原生 | 封面主题 | 上方实时封面预览，下方依次为鲸游云海、悬浮深海、蚀日尖塔、逆向阶梯 | 选主题即预览并保存。恢复本页默认值回到鲸游云海，返回 M02 | 外层远景跟随主题，保留人物、手势与字标。验证连续切换、重启恢复、简化特效及返回路径 | [settings.gd:138](scenes/settings.gd#L138) · [settings.gd:309](scenes/settings.gd#L309) · [settings_manager.gd:40](core/settings_manager.gd#L40) · [cover_stage.gd:30](ui/menu/cover_stage.gd#L30) · [cover_sky.gd:5](ui/menu/cover_sky.gd#L5) |
| [M09](prototype/ui_map_prototype.html#M09) | 弹窗 / 桌面 | 退出游戏确认 | 全屏遮罩、居中确认框、取消和退出游戏两个按钮 | 默认聚焦取消。取消、Esc 或手柄 B 回 M02，确认后停音并退出 | 遮罩阻止底层触发，取消后焦点回退出。移动端和网页无该入口。对战中离开另见 B09 | [main_menu.gd:115](scenes/main_menu.gd#L115) · [main_menu.gd:147](scenes/main_menu.gd#L147) · [main_menu.gd:183](scenes/main_menu.gd#L183) · [sfx_manager.gd:138](core/sfx_manager.gd#L138) |

### C · 选人与角色资料（5）

| 编号 | 形态 / 适用 | 功能 | 信息与图像占位 | 按钮与操作 | 需核对的状态 | 源码定位 |
|---|---|---|---|---|---|---|
| [C01](prototype/ui_map_prototype.html#C01) | 页面 / 经典 | 经典选人 | 顶栏、左侧角色区、右侧资料区、底栏 | 返回、四人演练、选人、调整 AI、开始对战 | 未选人时开始禁用。开局人数等于自己加对手 | [character_select.gd:26](scenes/character_select.gd#L26) · [game.js:144](browser/game.js#L144) |
| [C02](prototype/ui_map_prototype.html#C02) | 组件 / 共用选人 | 角色筛选与列表 | 全部及 S/A/B/C，头像、等级、名字、职业、选中标记 | 切档、滑动、单选 | 19 名可选角色，四人演练只看指定角色。原生无对应角色的筛选禁用 | [sky_roster.gd:168](ui/sky_roster.gd#L168) · [character_select.gd:89](scenes/character_select.gd#L89) · [game.js:144](browser/game.js#L144) |
| [C03](prototype/ui_map_prototype.html#C03) | 组件 / 共用选人 | 人物资料与技能行 | Q 版、名称、职业、属性、技能图、费用、距离、说明 | 看动作、看技能、滚动详情 | 空态、长名、多技能、无动作图。原生可点小人预览 | [character_preview.gd:101](ui/character_preview.gd#L101) · [game.js:120](browser/game.js#L120) |
| [C04](prototype/ui_map_prototype.html#C04) | 状态 / 共用选人 | 全身立绘与形态 | 右栏立绘、人物名、基础属性 | 立绘、查看技能，原生迈特凯可切形态 | 无立绘隐藏入口，预览不改开局形态 | [profile_art.gd:18](ui/profile_art.gd#L18) · [character_preview.gd:89](ui/character_preview.gd#L89) · [game.js:120](browser/game.js#L120) |
| [C05](prototype/ui_map_prototype.html#C05) | 状态 / 经典 | 自由选择与四人演练 | 左下人数、右下开始键、固定阵容提示 | 自由选择 1–7 名 AI，固定模式四选一 | 固定阵容锁定三名 AI，切回自由选择后人数可调 | [character_select.gd:103](scenes/character_select.gd#L103) · [game.js:718](browser/game.js#L718) |

### B · 共用战场与状态（11）

| 编号 | 形态 / 适用 | 功能 | 信息与图像占位 | 按钮与操作 | 需核对的状态 | 源码定位 |
|---|---|---|---|---|---|---|
| [B01](prototype/ui_map_prototype.html#B01) | 页面 / 经典与联机 | 普通战场 | 连续场地、顶栏、中间座次、左下本人、右下操作 | 可查看场上角色，切换战报、速度、菜单 | 经典、混战、2 对 2 共用，尖塔用 T08 外层承载 | [main.gd:7](scenes/main.gd#L7) · [game_ui.tscn:1](scenes/game_ui.tscn#L1) · [battle_hud.gd:151](ui/battle_hud.gd#L151) · [game.js:230](browser/game.js#L230) |
| [B02](prototype/ui_map_prototype.html#B02) | 组件 / 共用战斗 | 回合与阶段栏 | 左上回合和模式，中央阶段和秒数，右上工具 | 倍速、战报、菜单 | 普通、加赛、反应、观战及楼层标题不能互相覆盖 | [battle_hud.gd:22](ui/battle_hud.gd#L22) · [game_ui.gd:888](ui/game_ui.gd#L888) · [game.js:233](browser/game.js#L233) |
| [B03](prototype/ui_map_prototype.html#B03) | 组件 / 共用战斗 | 战场角色与名牌 | 角色动作图、名字、我方标记、血量、气、状态、手势 | 点角色查看，瞄准时选择目标 | 2、4、8 人，长名、重复角色、阵营及残血 | [arena_unit.gd:33](ui/arena_unit.gd#L33) · [sky_arena.gd:108](ui/sky_arena.gd#L108) · [game.js:270](browser/game.js#L270) |
| [B04](prototype/ui_map_prototype.html#B04) | 状态 / 共用战斗 | 状态与资源标记 | 名牌旁状态、层数、思考与已选标记 | 详情查看持续时间、距离、附加状态 | 麻痹、击飞、免疫、护盾、分身、钟、门、燃烧、标记、延迟伤害、托管等可叠加 | [arena_unit.gd:211](ui/arena_unit.gd#L211) · [game.js:267](browser/game.js#L267) |
| [B05](prototype/ui_map_prototype.html#B05) | 组件 / 共用战斗 | 本人信息 | 左下本人头像、名字、生命或气、控制方式键 | 切换操作方式，离场后换观战入口 | 不能压住聚气与技能栏，网页本人信息较简 | [battle_trim.gd:1](ui/battle_trim.gd#L1) · [battle_hud.gd:134](ui/battle_hud.gd#L134) · [game.js:434](browser/game.js#L434) |
| [B06](prototype/ui_map_prototype.html#B06) | 弹窗 / 共用战斗 | 角色详情 | 状态摘要、技能图文、距离和消耗 | 点选查看，关闭回战场 | 原生可悬停或固定查看，网页含尖塔祝福。瞄准时点击走选目标 | [game_ui.gd:422](ui/game_ui.gd#L422) · [game.js:461](browser/game.js#L461) |
| [B07](prototype/ui_map_prototype.html#B07) | 弹窗 / 共用战斗 | 操作方式与接管 | 当前模式、可选方式、简述 | 手动、自动出拳、半自动、全自动、取回操作 | 竞技联机只开放前两项，被托管时可取回 | [game_ui.gd:270](ui/game_ui.gd#L270) · [game.js:767](browser/game.js#L767) |
| [B08](prototype/ui_map_prototype.html#B08) | 弹窗 / 共用战斗 | 战报 | 原生左侧抽屉、角色筛选、记录列表，网页弹窗 | 展开、筛选、滚动、收起 | 原生按角色筛选，网页倒序列表。空记录、长记录均可返回 | [battle_hud.gd:111](ui/battle_hud.gd#L111) · [game_ui.gd:409](ui/game_ui.gd#L409) · [game.js:215](browser/game.js#L215) |
| [B09](prototype/ui_map_prototype.html#B09) | 弹窗 / 共用战斗 | 对战菜单与离开 | 离开后果、继续、确认退出 | 继续游戏、回主菜单，网页可进入设置 | 普通丢失进度、联机托管、尖塔续关分别说明，不暗示联机暂停 | [game_ui.gd:345](ui/game_ui.gd#L345) · [game.js:704](browser/game.js#L704) |
| [B10](prototype/ui_map_prototype.html#B10) | 反馈 / 共用战斗 | 站位与场地切换 | 脚下位置、日间、暮色、星夜、塔内礼堂与月蚀 | 随减员、换位、复活、回溯变化 | 不重排规则距离。核对两人终盘、恢复名单、简化特效 | [sky_arena.gd:83](ui/sky_arena.gd#L83) · [battle_court.gd:1](ui/battle_court.gd#L1) · [game.js:270](browser/game.js#L270) |
| [B11](prototype/ui_map_prototype.html#B11) | 反馈 / 共用战斗 | 战斗演出 | 动作帧、技能特写、伤害与治疗数字、退场 | 跟随技能、命中、聚气、受击和变身 | 查看多目标与连续命中。原生有专门特写层，网页按自身演出呈现 | [skill_cutin.gd:1](ui/skill_cutin.gd#L1) · [arena_fx.gd:1](ui/arena_fx.gd#L1) · [sky_arena.gd:249](ui/sky_arena.gd#L249) · [game.js:315](browser/game.js#L315) |

### A · 手势、技能与目标（11）

| 编号 | 形态 / 适用 | 功能 | 信息与图像占位 | 按钮与操作 | 需核对的状态 | 源码定位 |
|---|---|---|---|---|---|---|
| [A01](prototype/ui_map_prototype.html#A01) | 状态 / 共用战斗 | 手心手背 | 操作区两枚手势图、键位、规则、倒计时 | 手心、手背，按键 1 或 2 | 五人及以上先黑白配，人数相等或全同重选，单人晋级直接行动 | [game_ui.gd:308](ui/game_ui.gd#L308) · [game_ui.gd:1686](ui/game_ui.gd#L1686) · [game.js:416](browser/game.js#L416) |
| [A02](prototype/ui_map_prototype.html#A02) | 状态 / 共用战斗 | 常规猜拳 | 石头、剪刀、布三枚图标及克制提示 | 点手势或用 1、2、3 | 三个选项权重一致。提交前不要展现他人选择 | [game_ui.gd:994](ui/game_ui.gd#L994) · [battle_orb.gd:1](ui/battle_orb.gd#L1) · [game.js:416](browser/game.js#L416) |
| [A03](prototype/ui_map_prototype.html#A03) | 状态 / 共用战斗 | 已选与等待 | 阶段文本、剩余时间、角色已决定标记 | 等待其他人，自动出拳时收起输入 | 不可重复提交，等待期间不暴露手势 | [game_ui.gd:567](ui/game_ui.gd#L567) · [game.js:409](browser/game.js#L409) |
| [A04](prototype/ui_map_prototype.html#A04) | 反馈 / 共用战斗 | 揭示与胜负 | 各角色手势、胜出标记、候选人高亮 | 结算后转重选、加赛或胜者行动 | 平局、单胜、多人胜、非参与者的显示互斥 | [game_ui.gd:1252](ui/game_ui.gd#L1252) · [sky_arena.gd:230](ui/sky_arena.gd#L230) · [game.js:350](browser/game.js#L350) |
| [A05](prototype/ui_map_prototype.html#A05) | 状态 / 共用战斗 | 加赛 | 复用三枚手势、加赛标签和候选人 | 仅晋级者可选，其他人等待 | 同回合可连续加赛，默认联机窗口 6 秒 | [game_ui.gd:1665](ui/game_ui.gd#L1665) · [game.js:417](browser/game.js#L417) |
| [A06](prototype/ui_map_prototype.html#A06) | 状态 / 共用战斗 | 准备、等待和结束 | 阶段栏、当前行动者、底部等待提示 | 自动推进或打开 D 类决策 | 准备投影、夜幕、等待胜者及回合末选择无重叠输入 | [game_ui.gd:1076](ui/game_ui.gd#L1076) · [game.js:425](browser/game.js#L425) |
| [A07](prototype/ui_map_prototype.html#A07) | 状态 / 共用战斗 | 行动栏与聚气 | 右下技能卡列、费用、聚气、限制提示 | 点技能或聚气，原生支持空格 | 气不足、击飞、禁用、限定已用、派生技能、开门提示 | [game_ui.gd:1272](ui/game_ui.gd#L1272) · [game.js:425](browser/game.js#L425) |
| [A08](prototype/ui_map_prototype.html#A08) | 弹窗 / 共用战斗 | 技能详情 | 插图、技能名、消耗、范围、效果、不可用原因 | 长按或查看卡片详情，关闭 | 查看不施放，禁用卡也能解释原因 | [game_ui.gd:712](ui/game_ui.gd#L712) · [skill_card.gd:1](ui/skill_card.gd#L1) · [game.js:796](browser/game.js#L796) |
| [A09](prototype/ui_map_prototype.html#A09) | 状态 / 共用战斗 | 选择目标 | 合法目标轮廓、指向、技能摘要、取消区 | 点场上角色，取消瞄准 | 普通单体选中即发，非法目标说明原因。检查聚气与技能区已让位 | [game_ui.gd:762](ui/game_ui.gd#L762) · [sky_arena.gd:175](ui/sky_arena.gd#L175) · [game.js:449](browser/game.js#L449) |
| [A10](prototype/ui_map_prototype.html#A10) | 状态 / 共用战斗 | 群体与无目标技能 | 全体影响范围或自身提示 | 无需点人，按规则直接释放或确认 | 原生可标出受影响队友。无目标技能不显示多余选人 | [game_ui.gd:818](ui/game_ui.gd#L818) · [action_rules.gd:1](core/action_rules.gd#L1) · [game.js:449](browser/game.js#L449) |
| [A11](prototype/ui_map_prototype.html#A11) | 弹窗 / 共用战斗 | 高代价确认 | 技能名、目标、气与生命代价 | 确认释放或取消，原生单体可改选 | 大招、限定、生命支付只确认一次。原生底栏，网页弹窗 | [game_ui.gd:1381](ui/game_ui.gd#L1381) · [action_rules.gd:1](core/action_rules.gd#L1) · [game.js:454](browser/game.js#L454) |

### R · 离场、结算与回看（8）

| 编号 | 形态 / 适用 | 功能 | 信息与图像占位 | 按钮与操作 | 需核对的状态 | 源码定位 |
|---|---|---|---|---|---|---|
| [R01](prototype/ui_map_prototype.html#R01) | 状态 / 经典联机 | 离场与观战 | 场上存活人数、原本人操作区 | 继续看战斗，打开观战选择 | 原生非尖塔离场后可观战，网页提供应援入口 | [game_ui.gd:1553](ui/game_ui.gd#L1553) · [game.js:769](browser/game.js#L769) |
| [R02](prototype/ui_map_prototype.html#R02) | 弹窗 / 原生 | 预测与观战选项 | 存活者列表、选定对象、观战按钮 | 预测谁赢、取消、继续观战，单机可立即结算或原阵容重开 | 预测只记录本局，能在结算中查看结果 | [game_ui.gd:1579](ui/game_ui.gd#L1579) · [game_over.gd:152](scenes/game_over.gd#L152) |
| [R03](prototype/ui_map_prototype.html#R03) | 弹窗 / 联机与网页 | 观战应援 | 固定短语、发送反馈 | 选择短语或关闭 | 原生联机含冷却，网页离场入口与原生不同 | [game_ui.gd:1592](ui/game_ui.gd#L1592) · [game.js:769](browser/game.js#L769) |
| [R04](prototype/ui_map_prototype.html#R04) | 页面 / 经典联机 | 普通结算 | 结果标题、回合和加赛、胜者、成员、操作区 | 主菜单，单机换人或再战，联机回大厅 | 胜负、平局、队伍、提前结算、无记录，网页见 R08 | [game_over.gd:32](scenes/game_over.gd#L32) · [game.js:536](browser/game.js#L536) |
| [R05](prototype/ui_map_prototype.html#R05) | 状态 / 原生 | 战斗统计 | 左侧成员、右侧数据、全员比较 | 切换成员、上一人、下一人 | 胜出、伤害、承伤、抵挡、治疗、技能、聚气、解锁与离场 | [game_over.gd:217](scenes/game_over.gd#L217) |
| [R06](prototype/ui_map_prototype.html#R06) | 状态 / 原生 | 逐回合回放 | 手势与胜者、行动、状态快照、进度 | 列表或播放、首末回合、前后、自动和暂停、速度 | 记录为空、含加赛、播放到末尾均可返回 | [game_over.gd:271](scenes/game_over.gd#L271) |
| [R07](prototype/ui_map_prototype.html#R07) | 状态 / 原生 | 技能记录 | 图标、出手者、目标、回合、效果 | 时间线或按角色，滚动查看 | 无施放记录要有空态 | [game_over.gd:366](scenes/game_over.gd#L366) |
| [R08](prototype/ui_map_prototype.html#R08) | 状态 / 网页 | 网页结算摘要 | 模式摘要、成员胜场、伤害、承伤、治疗 | 战报、返回主菜单、再来一局或回大厅 | 普通与尖塔复用简表，不沿用原生回放三个页签 | [game.js:536](browser/game.js#L536) |

### D · 角色特殊选择（14）

| 编号 | 形态 / 适用 | 功能 | 信息与图像占位 | 按钮与操作 | 需核对的状态 | 源码定位 |
|---|---|---|---|---|---|---|
| [D01](prototype/ui_map_prototype.html#D01) | 弹窗 / 共用战斗 | 招架 | 二选一，角色、技能图、钟数量 | 招架或跳过 | 消耗 1 钟，显示减伤与反击条件 | [game_ui.gd:1974](ui/game_ui.gd#L1974) · [game.js:482](browser/game.js#L482) |
| [D02](prototype/ui_map_prototype.html#D02) | 弹窗 / 共用战斗 | 宇智波的荣耀 | 二选一，原行动者与费用 | 释放荣耀或跳过 | 说明行动权转移和原行动者后果 | [game_ui.gd:1786](ui/game_ui.gd#L1786) · [game.js:482](browser/game.js#L482) |
| [D03](prototype/ui_map_prototype.html#D03) | 弹窗 / 共用战斗 | 别天神 · 夺舍 | 二选一，接管对象 | 接管或放弃 | 与回溯分开，不能只写别天神 | [game_ui.gd:1054](ui/game_ui.gd#L1054) · [game.js:483](browser/game.js#L483) |
| [D04](prototype/ui_map_prototype.html#D04) | 弹窗 / 共用战斗 | 幻影瞬身 | 二选一，气与幻影数量 | 闪避或承受 | 明确两种资源同时消耗 | [game_ui.gd:2521](ui/game_ui.gd#L2521) · [game.js:484](browser/game.js#L484) |
| [D05](prototype/ui_map_prototype.html#D05) | 弹窗 / 共用战斗 | 别天神 · 回溯 | 二选一，上一回合范围 | 回溯或跳过 | 恢复后的站位、存活状态与光景要同步 | [game_ui.gd:2569](ui/game_ui.gd#L2569) · [game.js:484](browser/game.js#L484) |
| [D06](prototype/ui_map_prototype.html#D06) | 弹窗 / 共用战斗 | 夜之帷幕 | 准备阶段二选一，收益与本回合伤害代价 | 开启夜幕或保持进攻 | 超时保持进攻，旧窗口不能带到下一次 | [game_ui.gd:2754](ui/game_ui.gd#L2754) · [game.js:485](browser/game.js#L485) |
| [D07](prototype/ui_map_prototype.html#D07) | 弹窗 / 共用战斗 | 飞雷神迎击 | 反应列表，换位候选、攻击者、资源 | 选人换位、可用时闪避或跳过 | 按标记条件显示闪避，后续可接 D08 | [game_ui.gd:2048](ui/game_ui.gd#L2048) · [game.js:494](browser/game.js#L494) |
| [D08](prototype/ui_map_prototype.html#D08) | 弹窗 / 共用战斗 | 螺旋丸反击 | 二选一，攻击者与剩余气 | 消耗 2 气反击或放弃 | 闪避和反击分开决策 | [game_ui.gd:2121](ui/game_ui.gd#L2121) · [game.js:483](browser/game.js#L483) |
| [D09](prototype/ui_map_prototype.html#D09) | 弹窗 / 共用战斗 | 投影 | 原生先角色后技能，网页合并为角色及技能列表 | 跳过、选择、返回上一步 | 空技能列表、同名技能归属、复制后行动卡 | [game_ui.gd:2181](ui/game_ui.gd#L2181) · [game.js:509](browser/game.js#L509) |
| [D10](prototype/ui_map_prototype.html#D10) | 弹窗 / 共用战斗 | 日影舞 | 四段目标、段号、已选进度 | 选人、跳过、撤回、剩余段重复 | 允许重复，首段不可撤回，第四段后提交一次 | [game_ui.gd:2615](ui/game_ui.gd#L2615) · [game.js:502](browser/game.js#L502) |
| [D11](prototype/ui_map_prototype.html#D11) | 弹窗 / 共用战斗 | 日晕舞 | 三选一，目标剩余生命与追击说明 | 打满或在一、二段后接九十九 | 与日影舞的四段分配分开 | [game_ui.gd:2678](ui/game_ui.gd#L2678) · [game.js:499](browser/game.js#L499) |
| [D12](prototype/ui_map_prototype.html#D12) | 弹窗 / 共用战斗 | 梦之终结 | 结束阶段目标列表 | 选一人获得下次伤害翻倍 | 自己可选，与夜幕开启是不同时间点 | [game_ui.gd:2794](ui/game_ui.gd#L2794) · [game.js:519](browser/game.js#L519) |
| [D13](prototype/ui_map_prototype.html#D13) | 弹窗 / 共用战斗 | 湖之加护 | 结束阶段目标列表 | 选一人获得 1 气 | 自己可选，显示受益者 | [game_ui.gd:2819](ui/game_ui.gd#L2819) · [game.js:519](browser/game.js#L519) |
| [D14](prototype/ui_map_prototype.html#D14) | 弹窗 / 共用战斗 | 圣剑锻造 | 指定角色、免费技能、必要时再选目标 | 由锻造发起者决定，原生可退一步，网页列组合 | 区分决策者、施放者和受击者，处理无需目标的技能 | [game_ui.gd:2847](ui/game_ui.gd#L2847) · [game.js:514](browser/game.js#L514) |

### N · 联机大厅与房间（9）

| 编号 | 形态 / 适用 | 功能 | 信息与图像占位 | 按钮与操作 | 需核对的状态 | 源码定位 |
|---|---|---|---|---|---|---|
| [N01](prototype/ui_map_prototype.html#N01) | 页面 / 联机 | 联机大厅 | 顶部返回与昵称、建房、直连、房间列表或插图 | 更改昵称、建房、按码加入 | 原生可配服务器地址，网页只有房间码路径且可建合作房 | [lobby.gd:29](scenes/net/lobby.gd#L29) · [game.js:129](browser/game.js#L129) |
| [N02](prototype/ui_map_prototype.html#N02) | 状态 / 联机 | 建房与直连 | 模式键及图标、人数步进器、房间码输入 | 自由混战 2–8 人、2 对 2、六位码加入 | 输入不全、加入失败、正在连接，原生合作建房在 T01 | [lobby.gd:153](scenes/net/lobby.gd#L153) · [lobby.gd:224](scenes/net/lobby.gd#L224) · [game.js:738](browser/game.js#L738) |
| [N03](prototype/ui_map_prototype.html#N03) | 状态 / 原生 | 公开房间浏览 | 右侧搜索、筛选、刷新、房间行、分页、空态图 | 搜索名或码、切模式、加入、翻页 | 需匹配服务，未连接、无匹配、已满、对战中、可加入 | [lobby.gd:161](scenes/net/lobby.gd#L161) |
| [N04](prototype/ui_map_prototype.html#N04) | 页面 / 联机 | 等待室与选人 | 顶栏离开、模式、房间码、时限、聊天，中部 C02–04，底部座位 | 复制码、选人、准备、开局 | 连接时禁用。原生尖塔房转 T03，网页沿用房间 | [room.gd:58](scenes/net/room.gd#L58) · [game.js:144](browser/game.js#L144) |
| [N05](prototype/ui_map_prototype.html#N05) | 组件 / 联机 | 房间席位 | 人数、阵营或座号、头像、昵称、角色、状态 | 查看成员，房主点两席换位 | 空位、房主、待定、就绪、AI、重连、待交换，上限八人 | [room.gd:203](scenes/net/room.gd#L203) · [game.js:176](browser/game.js#L176) |
| [N06](prototype/ui_map_prototype.html#N06) | 状态 / 联机 | 房主与成员 | 顶栏主按钮与底部状态文字 | 房主加 AI 或开始，成员准备或取消，重选取消准备 | 混战至少两人，2 对 2 需四席，核对成员准备状态 | [room.gd:162](scenes/net/room.gd#L162) · [game.js:154](browser/game.js#L154) |
| [N07](prototype/ui_map_prototype.html#N07) | 弹窗 / 联机 | 管理 AI | 被操作的座位与姓名 | 调整站位、移除、关闭 | 只有房主可改动，满员不再添加 | [room.gd:224](scenes/net/room.gd#L224) · [game.js:759](browser/game.js#L759) |
| [N08](prototype/ui_map_prototype.html#N08) | 弹窗 / 联机 | 房内时限 | 六行时限与秒数 | 房主调整并应用，成员只读 | 默认猜拳 10、加赛 6、行动 20、反应 5、选择 12、祝福 25 秒，范围 3–120 秒 | [room.gd:277](scenes/net/room.gd#L277) · [room_turns.gd:8](core/net/room_turns.gd#L8) · [game.js:187](browser/game.js#L187) |
| [N09](prototype/ui_map_prototype.html#N09) | 弹窗 / 联机 | 房间聊天 | 历史消息、输入框、发送键、未读反馈 | 输入后回车或发送，关闭 | 未打开时的来信和长消息，区别于观战应援 | [room.gd:301](scenes/net/room.gd#L301) · [game.js:192](browser/game.js#L192) |

### T · 慈悲尖塔（14）

| 编号 | 形态 / 适用 | 功能 | 信息与图像占位 | 按钮与操作 | 需核对的状态 | 源码定位 |
|---|---|---|---|---|---|---|
| [T01](prototype/ui_map_prototype.html#T01) | 页面 / 尖塔 | 尖塔组队 | 返回、继续、建房、加入、开始，中部 C02–04，队伍区 | 选择角色，单人或带队闯关 | 无档隐藏继续，有档切换 T05，原生主操作在顶部，网页在底部 | [tower_select.gd:80](scenes/tower/tower_select.gd#L80) · [game.js:144](browser/game.js#L144) |
| [T02](prototype/ui_map_prototype.html#T02) | 状态 / 尖塔 | 本地编队 | 三个席位、选中位、个人与 AI 标识 | 选槽、改角色、增减 AI、换位 | 1–3 人，不移除本人。网页另弹出队友列表 | [tower_select.gd:403](scenes/tower/tower_select.gd#L403) · [game.js:730](browser/game.js#L730) |
| [T03](prototype/ui_map_prototype.html#T03) | 状态 / 联机尖塔 | 尖塔合作房 | 房间码、离开、三席、网络状态 | 复制、选角、房主加减 AI 与换位、发起挑战 | 原生房主选角后可开始，未选队员随机，网页使用 N04 | [tower_select.gd:513](scenes/tower/tower_select.gd#L513) · [game.js:144](browser/game.js#L144) |
| [T04](prototype/ui_map_prototype.html#T04) | 弹窗 / 原生 | 尖塔加入房间 | 六位码输入、取消与加入 | 提交、取消连接、离房 | 六位码校验，进普通房间转 N04。网页经 N01 加入 | [tower_select.gd:271](scenes/tower/tower_select.gd#L271) · [tower_select.gd:343](scenes/tower/tower_select.gd#L343) |
| [T05](prototype/ui_map_prototype.html#T05) | 弹窗 / 尖塔 | 读档与覆盖确认 | 继续按钮、当前层、覆盖警告 | 继续挑战、确认新开、取消 | 原生可恢复待选奖励，网页按本层入口恢复。联机房与单人存档区分 | [tower_select.gd:191](scenes/tower/tower_select.gd#L191) · [tower_select.gd:593](scenes/tower/tower_select.gd#L593) · [game.js:733](browser/game.js#L733) |
| [T06](prototype/ui_map_prototype.html#T06) | 页面 / 原生 | 塔门与神官 | 全屏背景、神官立绘、底部对白与选项 | 推进、跳过、进入尖塔、返回组队 | 首次与死亡后文案不同。新开单人经过塔门，续关与联机另走 | [tower_gate.gd:38](scenes/tower/tower_gate.gd#L38) · [tower_select.gd:615](scenes/tower/tower_select.gd#L615) |
| [T07](prototype/ui_map_prototype.html#T07) | 反馈 / 原生 | 楼层过渡 | 楼层、守层者、副标题、可选神官与对白 | 无对白时点击加速，有对白时推进 | 首层、换层、精英与首领。网页使用楼层提示 | [tower_floor_transition.gd:60](scenes/tower/tower_floor_transition.gd#L60) · [game.js:604](browser/game.js#L604) |
| [T08](prototype/ui_map_prototype.html#T08) | 页面 / 尖塔 | 尖塔战场 | B01 共用战场、敌我分组、楼层、塔内背景、祝福入口 | 出拳、行动、反应、查看祝福 | 普通、精英、16 层双阶段首领。联机不能等本地演出再开计时 | [tower_battle.gd:58](scenes/tower/tower_battle.gd#L58) · [tower_manager.gd:1](scenes/tower/tower_manager.gd#L1) · [game.js:270](browser/game.js#L270) |
| [T09](prototype/ui_map_prototype.html#T09) | 组件 / 原生 | 剧情对话框 | 说话者、立绘、打字文本、分支按钮、跳过 | 显示全文、推进、选择分支、跳过 | 塔门、层间、战中与战后复用，分支不被普通点击跳过 | [dialogue_box.gd:168](scenes/tower/dialogue_box.gd#L168) · [dialogue_box.gd:211](scenes/tower/dialogue_box.gd#L211) |
| [T10](prototype/ui_map_prototype.html#T10) | 状态 / 原生 | 战斗叙事与转阶段 | 战场上层对白与立绘 | 低血量、阵亡、宙斯转阶段、离场和通关对白 | 本地叙事结束恢复原阶段。联机等待与本地对白分开 | [tower_battle.gd:547](scenes/tower/tower_battle.gd#L547) · [tower_battle.gd:732](scenes/tower/tower_battle.gd#L732) |
| [T11](prototype/ui_map_prototype.html#T11) | 弹窗 / 尖塔 | 已有祝福 | 原生祝福按钮、浮窗、分角色图文与消耗状态 | 展开或收起，网页点角色看祝福 | 无祝福时隐藏入口，对话、过渡和选择奖励时收起 | [tower_battle.gd:433](scenes/tower/tower_battle.gd#L433) · [game.js:461](browser/game.js#L461) |
| [T12](prototype/ui_map_prototype.html#T12) | 弹窗 / 尖塔 | 层末祝福三选一 | 标题、受益者、层数、三张插图、名称和效果 | 整卡点选，逐人结算或等待队友 | 普通、精英、唯一角标。原生独立奖励层，网页弹窗，防止连点 | [tower_reward_ui.gd:45](scenes/tower/tower_reward_ui.gd#L45) · [blessing_card.gd:1](ui/blessing_card.gd#L1) · [game.js:524](browser/game.js#L524) |
| [T13](prototype/ui_map_prototype.html#T13) | 状态 / 尖塔 | 通层等待与分发 | 已通关提示、当前受益者、等待遮罩 | AI 代选或等待其他玩家完成 | 正在选、已领、队友未领、超时和重进，本人只选一次 | [tower_battle.gd:295](scenes/tower/tower_battle.gd#L295) · [tower_battle.gd:608](scenes/tower/tower_battle.gd#L608) · [game.js:614](browser/game.js#L614) |
| [T14](prototype/ui_map_prototype.html#T14) | 页面 / 尖塔 | 尖塔结算 | 胜负插图、层数进度、累计阵亡、队伍数据、守层者 | 重新组队或返回主菜单 | 胜利、失败、单人、联机。网页复用 R08，联机可回大厅 | [tower_result.gd:10](scenes/tower/tower_result.gd#L10) · [game.js:536](browser/game.js#L536) |

### X · 跨页面异常与反馈（7）

| 编号 | 形态 / 适用 | 功能 | 信息与图像占位 | 按钮与操作 | 需核对的状态 | 源码定位 |
|---|---|---|---|---|---|---|
| [X01](prototype/ui_map_prototype.html#X01) | 反馈 / 全局 | 资源准备与横竖屏 | 加载文案、失败提示、竖屏横放提示 | 等待加载，失败后重试 | 网页角色资源按需加载，原生启动与场景切换不虚构进度条 | [index.html:30](browser/index.html#L30) · [game.js:145](browser/game.js#L145) · [game.js:648](browser/game.js#L648) |
| [X02](prototype/ui_map_prototype.html#X02) | 反馈 / 联机 | 连接与房间异常 | 房间状态、失败原因、重试或取消入口 | 连接中取消、失败重试、返回大厅 | 原生房间断开清座位并停用操作，网页另用连接弹窗 | [room.gd:349](scenes/net/room.gd#L349) · [tower_select.gd:292](scenes/tower/tower_select.gd#L292) · [game.js:638](browser/game.js#L638) |
| [X03](prototype/ui_map_prototype.html#X03) | 反馈 / 共用战斗 | 断线、托管与重同步 | 托管标识、恢复提示或等待罩、原决策 | 恢复席位，取回手动操作，重显有效选择 | 尖塔有等待遮罩，网页单人也走服务器。不能重复领取或重复作答 | [tower_battle.gd:252](scenes/tower/tower_battle.gd#L252) · [game_ui.gd:1023](ui/game_ui.gd#L1023) · [game.js:656](browser/game.js#L656) |
| [X04](prototype/ui_map_prototype.html#X04) | 弹窗 / 联机 | 无法恢复对局 | 原因与退出入口 | 原生确认或取消回主菜单，网页按凭据提供重连 | 已过期、房间不存在、重连耗尽，不可卡在等待态 | [native_match_connection.gd:16](scenes/net/native_match_connection.gd#L16) · [game.js:567](browser/game.js#L567) · [game.js:666](browser/game.js#L666) |
| [X05](prototype/ui_map_prototype.html#X05) | 弹窗 / 网页 | 打开网页时恢复 | 发现未结束的对局提示 | 重新连接或返回主菜单 | 有会话凭据才出现，和尖塔单人存档分开 | [game.js:841](browser/game.js#L841) |
| [X06](prototype/ui_map_prototype.html#X06) | 反馈 / 尖塔 | 存档异常与冲突 | 存档失败文字、被其他页面接管提示 | 提示后留在当前流程或返回主菜单 | 原生检查空间，网页处理存档失败和跨标签冲突 | [tower_battle.gd:202](scenes/tower/tower_battle.gd#L202) · [game.js:564](browser/game.js#L564) · [game.js:610](browser/game.js#L610) |
| [X07](prototype/ui_map_prototype.html#X07) | 反馈 / 全局 | 轻提示与错误回执 | 状态行、短提示、未读标记 | 复制结果、输入无效、网络错误、全屏失败 | 不能吞掉当前输入或盖住下一步按钮 | [room.gd:328](scenes/net/room.gd#L328) · [tower_select.gd:381](scenes/tower/tower_select.gd#L381) · [game.js:47](browser/game.js#L47) |

### H · 历史模块与非入口（4）

| 编号 | 形态 / 适用 | 功能 | 信息与图像占位 | 按钮与操作 | 需核对的状态 | 源码定位 |
|---|---|---|---|---|---|---|
| [H01](prototype/ui_map_prototype.html#H01) | 归档 / 冬木战棋 | 地图与导航 | 棋盘、地形、城镇、单位、昼夜、目标和状态 | 缩放、拖动、定位、查看单位和地格 | 已排除导出，仅做历史索引 | [hgw_battle.gd:298](scenes/hgw/hgw_battle.gd#L298) · [board_gestures.gd:1](ui/board_gestures.gd#L1) · [city_art.gd:1](ui/city_art.gd#L1) · [export_presets.cfg:16](export_presets.cfg#L16) |
| [H02](prototype/ui_map_prototype.html#H02) | 归档 / 冬木战棋 | 开场、行动、交战与结束 | 开局介绍、卡槽、指令、瞄准、猜拳窗、技能图、战报与结算 | 移动、选敌、攻击、取消、再战或退出 | 独立战棋交互，不混入 A 类 | [hgw_battle.gd:580](scenes/hgw/hgw_battle.gd#L580) · [rps_modal.gd:1](scenes/hgw/rps_modal.gd#L1) |
| [H03](prototype/ui_map_prototype.html#H03) | 归档 / 圣杯大逃杀 | 选组、棋盘与观战 | 开局角色、战场、顶部信息、队伍、跟随定位 | 选组、缩放、全图、定位、倍速 | 旧模式，不作为主菜单入口 | [hgw2_battle.gd:142](scenes/hgw2/hgw2_battle.gd#L142) |
| [H04](prototype/ui_map_prototype.html#H04) | 归档 / 圣杯大逃杀 | 行动、升级与结算 | 动作页签、落点、地格说明、升级弹窗、事件条、结算 | 移动、攻击、技能、待机、结束回合、返回 | 单独登记历史状态，不纳入本轮联机 | [hgw2_battle.gd:382](scenes/hgw2/hgw2_battle.gd#L382) · [hgw2_battle.gd:623](scenes/hgw2/hgw2_battle.gd#L623) |

## 后续验证入口

- 入口与选人　[模式](tests/active_modes_test.tscn)、[滚动](tests/roster_scroll_test.tscn)。
- 战斗与特殊选择　[战场输入](tests/arena_input_test.tscn)、[场地](tests/battle_court_test.tscn)、[弹窗](tests/ui_popup_smoke_test.tscn)、[控制方式](tests/battle_control_test.tscn)。
- 联机　[房间生命周期](tests/room_lifecycle_test.tscn)、[时限](tests/room_turns_test.tscn)、[网页版](tests/browser_rooms.mjs)。
- 尖塔　[组队](tests/tower_select_test.tscn)、[存档](tests/tower_checkpoint_test.tscn)、[祝福](tests/blessing_card_test.tscn)、[同步](tests/tower_sync_test.tscn)、[通关流程](tests/tower_run_flow_test.tscn)。

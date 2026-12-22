# 多元宇宙交汇 · 游戏界面规范

适用于经典对战、联机房间和慈悲尖塔。界面以 960 × 540 横屏逻辑像素为基准，向两侧或上下扩展，使用安全区内的有效尺寸布局。查看[设计进度与编号](UI-拆解清单.md)或[全部结构白模](prototype/ui_map_prototype.html#overview)。

## 原生启动、主菜单与封面主题

- [M01 启动与进入](prototype/ui_map_prototype.html#M01) 使用青蓝天空、暖白云层和金色日轮，中央为朱红票根、象牙票纸及三枚手势印记。明亮配色只用于启动页。以 960 × 540 为构图基准，票根打孔线距中心各 248 个单位，字标与主菜单共用原稿。
- [启动过渡](ui/menu/boot_ticket.gd) 共 0.56 秒。票纸上收时，票根沿打孔线分开并在人物露面前淡出，底部入口最后显现。字标对齐后纸面淡出。入口隐藏期间，点击、触摸与确认只跳过，鼠标悬停不改焦点。入口可辨后首击直达，方向键和手柄方向输入可随时接管。简化特效直接进入，返回主页不重播。见[实机录像](prototype/review/M01-entry.mp4)和[同屏对照](prototype/review/M01-compare.mp4)。

- [M02 主菜单](prototype/ui_map_prototype.html#M02) 使用两侧半身对峙、中央 AJOKE 字标和底部横排三张票券。构成主义几何与赛璐璐人物用于封面。默认底色为墨青 `#10232A`，票纸为 `#FAE9C9`，选中面为朱红 `#BB361E`。底影、票面、印刷、徽记、文字和票根分层，子层不接收点击。
- [M03 设置](prototype/m03_settings_prototype.html?variant=B) 采用 B 版。左侧目录用朱红票签标明当前分类，右侧象牙色票纸上方是分类标题和「恢复本页默认值」，其余区域留给控件。四页都取消底部提示栏。静音或语音不可用时在对应试听按钮内短暂反馈，单机倒计时为零时直接显示「不限时」。
- [M08 封面主题](prototype/ui_map_prototype.html#M08) 在票纸上方实时预览，下方四选一。设置页的外层背景只使用压暗的主题远景，四个分类共用。更换主题即保存并同步更新内外层，角色和字标只在封面中显示。返回主菜单沿用同一对角色。
- 角色是八张独立透明图，手臂、眼睑和身体共享换边方向。先核对肩、肘、腕和掌背，再试两侧配对。简化特效时停用循环与换景过渡。桌面 [M09 退出确认](prototype/ui_map_prototype.html#M09) 默认选中取消，遮罩拦截下层输入。
- 独立网页保留原有布局和 [M07 网页设置](prototype/ui_map_prototype.html#M07)。下文的星图材质、金色主操作和组件规范仍用于选人、房间、战斗等原有页面。

## 视觉参考如何落地

| 设计原则 | 落地位置 | 验收方法 |
| --- | --- | --- |
| 视觉层级与邻近原则 | 同一目标的头像、名字、阵营和生命放在一起。主要行动用金色，筛选用带下划线的页签，返回与取消用文字操作。[NN/g 邻近原则](https://www.nngroup.com/articles/gestalt-proximity/) | 一眼能区分选人、选筛选条件和确认出战。不要同时出现两个同等强度的出战按钮。 |
| 渐进披露 | 选人先给 Q 版、属性和技能。立绘单独展开，长按技能看详情，战报按需打开。[NN/g 渐进披露](https://www.nngroup.com/articles/progressive-disclosure/) | 关闭立绘后继续看原来的技能位置。战报关闭时让出战场。 |
| 关联的导航层级 | 参考[《碧蓝幻想 Relink》菜单](https://relink.granbluefantasy.jp/en/manual/detail?s=main_menu)中导航与角色资料的关系。主入口用拳头、电话和尖塔徽记区分模式，子页面复用星图材质与切角。 | 只保留经典、联机、尖塔。房间中的座位按钮要能从外观辨认玩家、AI、空位和可执行的操作。 |
| 战况驱动的场景变化 | 借鉴[任天堂的 Stage Morph](https://www.nintendo.com/my/switch/aaab/index.html)和[云顶之弈对战局作出反馈的棋盘](https://teamfighttactics.leagueoflegends.com/en-us/news/game-updates/tft-fates-pass-and-more/)。统一透视，光线从离场一侧扫过，存活角色移动至新站位。 | 不出现独立台座、中央机械连杆或大圆盘。屏幕转换时角色和操作栏保持可见。 |
| 环境与操作分层 | 参考 [Riot 对棋盘场景与特效的设计说明](https://teamfighttactics.leagueoflegends.com/en-us/news/dev/tft-reckoning-arenas-from-concept-to-life/)。远景集中在顶部和边缘，使用低对比度地面、脚下接触阴影和高对比度名牌。 | 八人时姓名、生命条、手势按钮没有交叠。瞄准时保留合法目标标记和连线。 |

以上链接用于研究交互和构图。场景、徽章、祝福插画与双面手势图标由本项目重新制作。

## 材质与排版

| 用途 | 规则 |
| --- | --- |
| 深色基底 | 夜蓝 `#0B1730` 与墨蓝 `#122440`。星图从右上角进入并逐渐隐去，正文范围压低反差。 |
| 主操作 | 香槟金 `#F4CE86`，亮边从左上入光，切角双线形成斜面。按下时加深并缩至约 97%。 |
| 正文与辅助 | 象牙白 `#FFF8E9`，雾蓝 `#B8CBE4`。标题使用衬线体，长说明使用无衬线体。随包包含字体子集与其 OFL 文件。 |
| 状态 | 青绿 `#7CE7D8` 表示友方或资源，珊瑚色 `#FF9F92` 提示风险。重要状态同时包含文字、轮廓或符号。 |
| 赛璐璐祝福 | 插图按冷暖与轮廓区分功能，卡框使用深墨线和分面色块。普通为蓝银，精英为酒红与金色，唯一效果单独放角标。卡片下半部保留浅色说明区。 |
| 手心手背 | 白色掌纹配暖色日芒，深蓝手背配月牙。图下仍写名称，底部说明少数方晋级规则。揭示前不向其他客户端发送选择内容。 |

界面通用样式由 [SkyTheme](ui/sky_theme.gd) 与 [StarStyle](ui/star_style.gd) 集中定义，使用 Godot 的 [StyleBox](https://docs.godotengine.org/en/stable/classes/class_stylebox.html) 接口。牌面、角色卡和手势具有各自的命中区与视觉反馈。

## 动效与交互

- 打开弹窗约 140 毫秒，遮罩接收背景点击。普通页面约 240 毫秒斜向淡入，场景切换不阻挡网络同步。按下与松开的过渡使用三次缓出，参考 [Godot Tween](https://docs.godotengine.org/en/stable/classes/class_tween.html)。
- 三张祝福依次间隔 50 毫秒显现，全部可见后同时开放点选。整张卡都能点，结算一次即关闭。简化特效模式直接显示。
- 正常演出速度下，重排站位约 620 毫秒。四人场的示例为日间、黄昏、星夜。尖塔从紫色礼堂切到红色月蚀。回溯恢复存活名单和天色，同一帧多个角色退场只过渡一次。换位按实际座次调整，保留原环形距离规则。
- 角色列表在卡片内按下即可起拖。纵向滑动达到 8 个逻辑像素后只滚动，快速松手有短暂惯性，重新触碰时可停止。检查卡片、间隙及滚动条三种起点。参见 [Godot ScrollContainer](https://docs.godotengine.org/en/stable/classes/class_scrollcontainer.html)。
- 角色图集按注册表 ID 与技能归属取图。投影、同名普攻和变身应能区分。没有专属动作帧的角色保留自身头像。先核对发型、服装、颜色和主饰物，再看 1 倍尺寸的小图能否辨认。

## 回归点

优先运行 `tests/roster_scroll_test.tscn`、`tests/active_modes_test.tscn`、`tests/arena_input_test.tscn`、`tests/battle_court_test.tscn`、`tests/blessing_card_test.tscn` 与 `tests/tower_sync_test.tscn`。三种标准比例为 16∶9、20∶9 和 4∶3。另在 Android 端用真实触摸事件检查拖动误选、返回、自动接管和祝福换层。

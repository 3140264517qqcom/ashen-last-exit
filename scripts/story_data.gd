class_name StoryData
extends RefCounted

## All story-facing text for 烬城：末班撤离.

const TIMER_START_SECONDS := 2760.0  # 46 minutes until the 00:40 purification deadline
const TOTAL_NOTES := 9

const NOTES := {
	"signal_log": {
		"title": "值班日志 · 第 19 日",
		"eyebrow": "B1-03 信号调度室 / 手写",
		"tag": "调度台",
		"body": "[color=#8c9d97]23:10[/color]　全站转入应急供电。站台层还压着最后一批候车的人。周渡说，上头已经放弃澜城了。\n\n[color=#8c9d97]23:40[/color]　配电室的老陈把主配电柜改成了人工旁路。规程我抄在下面：\n\n　　· 卷帘门只认[b]闸机 G[/b] 和[b]应急广播 B[/b] 两路电；\n　　· [color=#ff9148]先合 G，后合 B[/color]，反了会触发相序闭锁；\n　　· 照明 L 与排风 V 不能同时合闸；\n　　· 屏蔽门电源 S 必须保持断开。\n\n　　合闸之前，先把不需要的回路一个个切掉。别嫌麻烦。会死人的。\n\n[color=#8c9d97]23:52[/color]　林遥还是没消息。她的寻人启事，我贴在了墙上。\n　　　　如果我也没能走出去——至少把灯留给后来的人。",
	},
	"missing_poster": {
		"title": "寻人启事 · 林遥",
		"eyebrow": "贴在信号调度室北墙 / 已卷边",
		"tag": "北墙",
		"body": "林遥，19 岁，澜城医学院护理系学生。\n最后出现地点：归鸿站 B1 临时医务点。\n她左腕系着一根红绳，和我的是同一对。\n\n她总说，姐姐修的是地铁的信号灯，是给后来的人看的。\n\n第十九天，我把她的寻人启事贴满了整座车站。\n\n——林栖",
	},
	"evac_poster": {
		"title": "最后一班撤离通告",
		"eyebrow": "市政交通联合应急中心 / 第 19 日",
		"tag": "站厅",
		"body": "「归鸿号」末班列车将于 [color=#ff9148]00:40[/color] 由归鸿站 B2 站台发出，开往北岸。\n仅开放 [color=#ff9148]第十三号车门[/color]。请携带随身药品与身份证明。\n列车不等人。车门关闭后不再开启。\n\n[color=#8c9d97]——通告最下面，像是有人用红笔补了一行小字：[/color]\n「别全信广播。别在站台停太久。」",
	},
	"quarantine_poster": {
		"title": "净化协议 D-19",
		"eyebrow": "澜城防疫联合指挥部 / 盖章公告",
		"tag": "站厅北墙",
		"body": "封城第 19 日 [color=#e8543e]凌晨 00:40[/color]，本区将执行终末消杀。\n\n请所有居民留在室内，紧闭门窗。\n不要靠近窗户。不要回应敲门声。不要相信未佩戴徽章的人。\n\n撤离列车仅限持有效通行证者登车，[b]每户限一人[/b]。\n\n[color=#8c9d97]公告右下角盖着一枚猩红的章：已核准。[/color]",
	},
	"whiteboard": {
		"title": "临时医务点观察记录",
		"eyebrow": "药房白板 / 蓝色马克笔",
		"tag": "药房",
		"body": "封城第 [color=#ff9148]19[/color] 日\n[color=#ff9148]07[/color] 床　苏小满　11 岁\n今日换药：稳定剂 1 支\n\n[color=#7bd3c9]药柜取药码 ＝ 封城日数 ＋ 观察床号[/color]\n\n小满，别出声。妈妈天亮前回来。\n\n[color=#8c9d97]——「19」被反复描过很多遍，字迹有些发抖。[/color]",
	},
	"nurse_note": {
		"title": "压在药盒下的便条",
		"eyebrow": "药房柜台 / 折了三折",
		"tag": "药房",
		"body": "小满：\n\n妈妈去站厅找药了。要是天亮还没回来，你就把门锁好，别给任何人开。\n\n要是有一个穿橙色救援服的姐姐经过——跟着她走。能救一个是一个。\n\n妈妈对不起你。你要活下去。\n\n[color=#8c9d97]——墨迹在「活下去」三个字上洇开了。[/color]",
	},
	"drawing": {
		"title": "蜡笔画 · 太阳下面",
		"eyebrow": "塞在药房床垫下 / 折了两道",
		"tag": "药房病床",
		"body": "画上是一个歪歪扭扭的太阳，和三个手拉手的人。\n一个短头发的，一个长头发的，还有一个穿橙色衣服的。\n\n背面用铅笔写着：\n[color=#ff9148]「妈妈，小满，还有穿橙色衣服的姐姐。」[/color]\n\n——画纸上有几处被水洇开的痕迹。",
	},
	"yao_recording": {
		"title": "林遥的录音",
		"eyebrow": "中继室 · 磁带录音机 / 磁带编号 07",
		"tag": "中继室",
		"body": "[color=#8c9d97]（沙沙声）[/color]\n\n「姐，如果你听见这段话，说明你还在站里。\n\n他们说我血里的抗体能做稳定剂。可他们没说过，第一批打针的人，全都变成了『回响者』。\n\n我大概也快了吧。手已经开始不听使唤了。\n\n别来找我。你总说，信号灯是给后来的人看的——那就把灯点亮。替我把真相发出去。\n\n……姐，天亮了就往前走。别回头。」",
	},
	"truth_archive": {
		"title": "真相档案 · 归鸿计划 07",
		"eyebrow": "中继终端解锁 / 自动抄录",
		"tag": "中继终端",
		"body": "归鸿计划：以志愿者林遥的抗体培养「稳定剂」。\n副作用：受试者神经系统被灰潮真菌接管，成为「回响者」。\n项目负责人顾岚在暴露后失踪，对外宣称「原因不明」。\n\n防疫联合指挥部决定：[color=#e8543e]00:40 执行净化协议[/color]，封闭澜城全部出口。\n\n归鸿号是唯一仍可启动的撤离载具。\n发信端最高权限仍开放：全城应急频段。\n\n[color=#8c9d97]——周渡，通讯站值班员[/color]",
	},
}

const NOTE_ORDER := ["signal_log", "missing_poster", "evac_poster", "quarantine_poster", "whiteboard", "nurse_note", "drawing", "yao_recording", "truth_archive"]

const INTRO_SLIDES := [
	{"eyebrow": "ASHFALL // 封城第 19 日 23:54", "title": "澜城 · 归鸿站", "body": "灰潮爆发的第十九天。整座城市被划为净化区。", "accent": "teal"},
	{"eyebrow": "应急通告 // 最后撤离", "title": "00:40", "body": "最后一班撤离列车，将从归鸿站 B2 站台发出。", "accent": "amber"},
	{"eyebrow": "林栖 / 28 岁 / 信号工程师", "title": "「林遥，你在哪？」", "body": "妹妹失联的第七天。你在她的寻人启事下面，睡着了。", "accent": "bone"},
	{"eyebrow": "CH 07 // 应急频段", "title": "「……林栖？能听见吗？」", "body": "调度台上的应急电台，自己亮了。", "accent": "amber"},
]

const ENDINGS := {
	"dawn": {
		"index": 1,
		"tag": "ENDING 01",
		"title": "长夜将尽",
		"english": "DAWN",
		"image": "res://assets/renders/ending_dawn.png",
		"music": "ending_dawn.wav",
		"tint": Color(1, 0.93, 0.84),
		"summary": "让真相传出去，并带小满一起离开。",
		"hint": "让真相传出去，并带小满一起上车。",
		"body": "[color=#ffb36b]归鸿号驶出隧道时，东边的天刚刚泛白。[/color]\n\n林遥的录音切进了全城的应急频段。三分钟后，那个沉默了十九天的频道第一次回了话：\n\n「净化协议，暂缓执行。」\n\n周渡没有等到天亮。通讯站的信号在清晨五点十一分中断，最后一句只有四个字：\n\n「他们听见了。」\n\n小满靠在你的肩上睡着了。车窗外，灰烬落在铁轨上，像一场终于肯停的雪。\n\n——长夜将尽。你替后来的人，把灯点亮了。",
	},
	"echo": {
		"index": 2,
		"tag": "ENDING 02",
		"title": "回声",
		"english": "THE SIGNAL STAYS",
		"image": "res://assets/renders/ending_echo.png",
		"music": "ending_echo.wav",
		"tint": Color(1.0, 0.86, 0.72),
		"summary": "把广播坚持到天亮，把座位留给小满。",
		"hint": "把小满送上列车，自己留在发信端。",
		"body": "你把小满推上车厢，退回了站台。\n\n她隔着车窗拍打玻璃，嘴里喊着你听不见的名字。你朝她笑了笑，把手按在中继台上。\n\n[color=#ffb36b]「这里是归鸿站，应急频段 CH 07。」[/color]\n\n「如果你还能听见——请不要相信广播里让你留下的声音。请记住林遥，记住所有没能上车的人。」\n\n零点四十分，净化协议准时落下。可你留下的声音没有被烧掉。\n\n此后每一个打开收音机的人，都会在整点听见同一个女人的声音，为他们指路。\n\n——她成了回声。",
	},
	"ash": {
		"index": 3,
		"tag": "ENDING 03",
		"title": "灰烬同行",
		"english": "ASHES TOGETHER",
		"image": "res://assets/renders/ending_alone.png",
		"music": "ending_echo.wav",
		"tint": Color(1.0, 0.8, 0.62),
		"summary": "不问真相，带着小满立刻发车。",
		"hint": "带小满上车，然后立刻发车。",
		"body": "你拉下牵引杆。归鸿号在零点四十分准时离站。\n\n没有真相，没有回头路。小满缩在靠窗的座位上，问：\n\n「栖栖姐，后面那些灯，是有人在等车吗？」\n\n你没有回答。后视镜里，归鸿站的灯一盏接一盏熄灭，像一座城慢慢闭上眼睛。\n\n你们活下来了。带着灰烬、沉默，和彼此。\n\n[color=#ffb36b]——有些夜晚不值得被歌颂，但天亮以后，你们还在。[/color]",
	},
	"alone": {
		"index": 4,
		"tag": "ENDING 04",
		"title": "空座",
		"english": "EMPTY SEAT",
		"image": "res://assets/renders/ending_alone.png",
		"music": "ending_echo.wav",
		"tint": Color(0.88, 0.93, 0.96),
		"summary": "不问真相，一个人立刻发车。",
		"hint": "不带小满、不发广播，立刻离开。",
		"body": "你拉下牵引杆。车门合拢时，你下意识回头看了一眼空荡荡的站台。\n\n归鸿号在零点四十分准时离站。车厢里只亮着一排灯，和一张没有人坐的椅子。\n\n广播里，防疫指挥部开始倒数「净化协议」。你关掉了车厢里的喇叭，把额头抵在冰凉的车窗上。\n\n你活下来了。\n\n可你总梦见药房的灯没有关，梦见那个问「你会回来吗」的声音，一遍又一遍。",
	},
	"witness": {
		"index": 5,
		"tag": "ENDING 05",
		"title": "无人作证",
		"english": "THE ONLY WITNESS",
		"image": "res://assets/renders/ending_alone.png",
		"music": "ending_echo.wav",
		"tint": Color(0.9, 0.94, 1.0),
		"summary": "把真相传出去，但最后只剩你一个人。",
		"hint": "把真相传出去，但不要带小满一起离开。",
		"body": "你拉下牵引杆，按下了广播键。\n\n[color=#ffb36b]「这里是归鸿站，应急频段 CH 07。」[/color]\n\n林遥的录音传遍了全城。周渡在通讯站替你把信号推到了最远，然后，那道声音再也没有回来。\n\n列车离站时，站台上没有人在等你，也没有人要你等。你带着真相活了下来，成为唯一的证人。\n\n——天会亮的。只是从今往后，每一次天亮，你都会想起那些没能坐在你身边的人。",
	},
	"caught": {
		"index": 0,
		"tag": "END // 失败",
		"title": "留在零点",
		"english": "ECHOED AT ZERO",
		"image": "res://assets/renders/ending_echo.png",
		"music": "ending_echo.wav",
		"tint": Color(0.82, 0.87, 0.9),
		"summary": "被回响者追上，或让净化倒计时归零。",
		"hint": "在站台层被回响者追上；或让倒计时走到 00:40。",
		"body": "你听见自己的名字，从它的喉咙里被念了出来。\n\n那不是人类的语言。可你听懂了。\n\n灰白色的菌丝覆上来，盖住了手电筒最后一点光。归鸿站的灯还亮着。零点四十的列车，照常离站。\n\n[color=#e8543e]——第 20 夜，你成了站台上新的回声。[/color]",
	},
	"timeout": {
		"index": 0,
		"tag": "END // 失败",
		"title": "零点四十",
		"english": "PURGED AT ZERO",
		"image": "res://assets/renders/ending_echo.png",
		"music": "ending_echo.wav",
		"tint": Color(0.95, 0.76, 0.64),
		"summary": "净化倒计时归零。",
		"hint": "",
		"body": "00:40:00。\n\n整座归鸿站的灯同时熄灭。通风口里涌进来的不是风，是灰白色的孢子；广播里只剩下防疫指挥部冰冷的循环提示音。\n\n你听见列车在站台尽头鸣笛。车门没有为你打开。\n\n[color=#e8543e]——归鸿号在零点四十分准时离站。你没能成为那个上车的人。[/color]",
	},
}

const ENDING_ORDER := ["dawn", "echo", "ash", "alone", "witness", "caught"]
const ARCHIVE_ORDER := ["dawn", "echo", "ash", "alone", "witness", "caught"]


static func note(id: String) -> Dictionary:
	return NOTES.get(id, {"title": id, "eyebrow": "", "tag": "", "body": ""})

extends RefCounted

# 对应 Obsidian《第一部短局参数》《真结局收集》。空场景只展示进度。
const MAIN := 7
const TEMPLE := 8
const BOOK := {
	1: {"name":"奥尔良","item":"焦黑的百合","stages":["初入奥尔良","龙之巢穴","邪龙的终结"],"seconds":[30,45,90],"hp":[800,1200,1600],"scene":"res://scenes/main.tscn"},
	2: {"name":"七丘之城","item":"破损的桂冠","stages":["通往罗马的石道","联合帝国的剧场","首领战"],"seconds":[30,45,90],"hp":[338,405,607],"scene":""},
	3: {"name":"俄刻阿诺斯","item":"归航的星盘","stages":["海盗的封锁线","迷宫的出口","首领战"],"seconds":[30,45,90],"hp":[375,450,675],"scene":""},
	4: {"name":"伦敦","item":"雾都的怀表","stages":["无人街区","地下魔雾炉","首领战"],"seconds":[30,45,90],"hp":[413,495,742],"scene":""},
	5: {"name":"合众国","item":"裂纹的铜星","stages":["野战医院","东西两线","首领战"],"seconds":[30,45,90],"hp":[450,540,810],"scene":""},
	6: {"name":"卡美洛","item":"圆桌的缺角","stages":["圣拔之夜","山民的烽火","首领战"],"seconds":[30,45,90],"hp":[495,594,891],"scene":""},
	7: {"name":"巴比伦尼亚","item":"初海的泥板","stages":["乌鲁克北壁","黑泥侵城","首领战"],"seconds":[30,45,90],"hp":[540,648,972],"scene":""},
	8: {"name":"时间神殿","item":"止时的指环","stages":["七座战场","通往玉座","首领战"],"seconds":[30,45,90],"hp":[900,1080,1620],"scene":""},
}
var cleared: Array[int] = []
var tokens: Array[int] = []
var normal_end := false
var hidden_end := false
var last_ending := ""
var first_clear := false
var first_kill := false

func unlocked(id: int) -> bool:
	if id == TEMPLE:
		return missing().is_empty()
	return id == 1 or (id >= 2 and id <= MAIN and id - 1 in cleared)

func playable(id: int) -> bool:
	return unlocked(id) and BOOK[id].scene != "" and ResourceLoader.exists(BOOK[id].scene)

func missing() -> Array[int]:
	var result: Array[int] = []
	for id in range(1, MAIN+1):
		if id not in tokens:
			result.append(id)
	return result

func collect(id: int) -> bool:
	if id < 1 or id > MAIN or id in tokens:
		return false
	tokens.append(id)
	return true

func finish(id: int, killed: bool) -> bool:
	last_ending = ""
	first_clear = false
	first_kill = false
	if not unlocked(id) or (id == TEMPLE and not killed):
		return false
	first_clear = id not in cleared
	if first_clear:
		cleared.append(id)
	if killed and id <= MAIN:
		first_kill = collect(id)
	if id == MAIN and not normal_end:
		normal_end = true
		last_ending = "NORMAL_END"
	elif id == TEMPLE and not hidden_end:
		first_kill = true
		hidden_end = true
		last_ending = "HIDDEN_END"
	return true

func store_progress(file: ConfigFile) -> void:
	file.set_value("story","version",2)
	file.set_value("story","chapter_two",1 in cleared)
	file.set_value("story","items",tokens.duplicate())
	for id in range(1,TEMPLE+1):
		file.set_value("story","CH%02d_CLEAR" % id, id in cleared)
		if id <= MAIN:
			file.set_value("story","KEY_%02d" % id, id in tokens)
	file.set_value("story","NORMAL_END",normal_end)
	file.set_value("story","HIDDEN_END",hidden_end)
	file.set_value("story","MEM_08",hidden_end)

func restore(file: ConfigFile) -> void:
	cleared.clear()
	tokens.clear()
	last_ending = ""
	first_clear = false
	first_kill = false
	var legacy: Variant = file.get_value("story","items",[])
	for id in range(1,MAIN+1):
		if file.get_value("story","KEY_%02d" % id,false) or (legacy is Array and id in legacy):
			collect(id)
		if unlocked(id) and (file.get_value("story","CH%02d_CLEAR" % id,false) or id in tokens or (id == 1 and file.get_value("story","chapter_two",false))):
			cleared.append(id)
	normal_end = MAIN in cleared
	hidden_end = unlocked(TEMPLE) and normal_end and file.get_value("story","HIDDEN_END",false)
	if hidden_end:
		cleared.append(TEMPLE)

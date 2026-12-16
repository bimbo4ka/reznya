extends RefCounted

const Campaign := preload("res://scripts/pink_step/campaign.gd")
const PROFILE := "user://pink_step.cfg"
const PERKS := {
	"coda": ["КОДА","Один раз за бой полная шкала спасает от гибели.","СПАСЕНИЕ"],
	"loop": ["ПЕТЛЯ","Кураж длится 6 секунд вместо 4.","КУРАЖ"],
	"echo": ["ЭХО", "Окно комбо длиннее на 2 секунды.", "КОМБО"],
	"tempo": ["ТЕМП", "Между атаками проходит на 25% меньше времени.", "СКОРОСТЬ"],
	"encore": ["НА БИС", "Каждое убийство со второй цели в комбо возвращает патрон.", "ПАТРОНЫ"],
	"duet": ["ДУЭТ", "Выстрел пробивает первую цель и может задеть вторую.", "ВЫСТРЕЛ"],
	"velvet": ["БАРХАТ", "После добивания шок проходит сразу. Получи 2 деления куража.", "ЗДОРОВЬЕ"],
	"tip": ["ЧАЕВЫЕ", "За ближний бой, бросок и добивание платят вдвое больше.", "ДЕНЬГИ"],
	"vinyl": ["ВИНИЛ", "Бросок сразу выводит из боя обычного охранника.", "БРОСОК"],
	"solo": ["СОЛО", "За 3 цели без ран удвой бонус. Рана сжигает ставку.", "БОНУС"],
}
const DUOS := {
	"daily":["velvet","duet"], "sport":["tempo","echo"], "stage":["echo","encore"],
	"biker":["vinyl","tip"], "business":["tip","solo"], "black":["solo","tempo"]
}
const RARE := ["coda","loop"]
const AWARDS := [
	["ТИШИНА","Вернись без ранений."],
	["ОДНИМ ДЫХАНИЕМ","Серия из 10 целей."],
	["МАСТЕР-КОПИЯ","Спаси запись и собери обе улики."],
	["БЕЗ СВЕТА","Заверши «Затмение»."],
	["ОБЕ СТОРОНЫ","Собери три кассеты за вылазку."],
	["ХОРЕОГРАФ","Получи третью выплату по «Хореографии»."]
]
const MIXES := [
	["Обычная смена","Знакомые маршруты охраны. Обычные условия.",0],
	["Затмение","Свет погас. На карте видна только ближайшая охрана.",700],
	["Демо сестры","Собери три розовые кассеты, отмеченные кругами на карте.",900],
	["Генеральная","Включи два пульта. Ещё четверо противников получают броню.",1200]
]
const WAGER := 300
var mix := 0
var tapes := 0
var consoles := 0
var trophies := 0
var earned_badges := 0
var wins := [0,0,0,0]
var recording := false
var saved_demo := false
var rescue_used := false
var paid_mix := 0
var wager_armed := false
var wager_live := false
var fail_streak := 0
var lost_wager := false
var wager_return := 0
var tier := 0
var repeat_style := 0
var entered := false
# Only the completed ending belongs to the archive. A new attempt starts undecided.
var pills_taken := false
var pills_flushed := false
var last_ending := ""

func choose_pills(flush:=false) -> bool:
	if entered or settled or pills_taken or pills_flushed or (flush and chapter!=Campaign.COUNT):
		return false
	pills_taken = not flush
	pills_flushed = flush
	return true

func ending_choice() -> String:
	return "flushed" if pills_flushed else "taken" if pills_taken else ""

func selected_mix(index: int) -> void:
	mix = posmod(index,MIXES.size())
	_save()

func toggle_bet() -> void:
	if not entered and (wallet>=WAGER or wager_armed):
		wager_armed = not wager_armed

func matched(id: String) -> bool:
	return id in DUOS[look]

func job_level(index: int) -> int:
	return mini(2,wins[index])

func job_fee(index: int) -> int:
	return JOBS[index][2]+job_level(index)*250

func job_text(index: int) -> String:
	var level := job_level(index)
	if level==0:
		return JOBS[index][1]
	match index:
		1: return "Без ранений." if level==1 else "Без ранений, время боя до 65 с."
		2: return "Смени приём в серии не менее %d раз."%(5+level)
		3: return "Спаси запись и забери обе улики за %d с боя."%(90 if level==1 else 65)
	return JOBS[index][1]

const REROLL_COST := 150
const LOOKS := {
	"daily":["ПОВСЕДНЕВНЫЙ","1E1C24","C81D25",0,"Рин, 20 лет, студентка. Её пальто на каждый день. Обычный разгон и торможение."],
	"sport":["СПОРТИВНЫЙ","28BCA7","FFEFDD",1250,"Быстрее разгон и торможение. У промаха дольше восстановление."],
	"stage":["СЦЕНИЧЕСКИЙ","BB59EC","FFE4AA",1800,"Вдвое больше за смену приёма. Серия короче на секунду."],
	"biker":["БАЙКЕРСКИЙ","55556A","FF673B",2200,"Сильный удар быстрее на 30%. Скорость ниже на 8%."],
	"business":["ДЕЛОВОЙ","F4E5DC","CE184D",2700,"Оплата за цель выше на 50%. Для ранга S нужно ещё 450 очков."],
	"black":["ТРАУРНЫЙ","39334B","FF3358",3200,"С одним сердцем атаки быстрее на 40%. Шок длится дольше."]
}
const JOBS := [
	["Свободный заход","Без дополнительного условия.",0],
	["Чистая запись","Заверши вылазку с одним ранением или меньше.",650],
	["Хореография","Смени приём в серии не менее пяти раз.",750],
	["Оригинал","Спаси запись и забери обе улики.",800]
]
var look := "daily"
var owned := PackedStringArray(["daily"])
var job := 0
var paid_job := 0
var papers := false
var finds := 0
var visits := 0
var moves := 0
var last_style := ""
var used := {}
var charge := 0
var rush := 0.0
var shows := 0
var redraws := 0

func price() -> int:
	return REROLL_COST*(1+redraws*2)

func wear(id: String) -> bool:
	if id not in LOOKS:
		return false
	if id not in owned:
		var cost: int = LOOKS[id][3]
		if wallet<cost:
			return false
		wallet -= cost
		owned.append(id)
	look = id
	_save()
	return true

func contract(index: int) -> void:
	job = clampi(index,0,JOBS.size()-1)
	_save()

func found(index: int) -> void:
	finds |= 1<<((chapter-1)*2+index)
	_save()

func activate() -> bool:
	if pills_flushed or charge<8 or rush>0 or settled:
		return false
	charge = 0
	rush = 6.0 if "loop" in perks else 4.0
	shows += 1
	return true

func rhythm(n:=1) -> void:
	if not pills_flushed and rush<=0 and not settled:
		charge = mini(8,charge+n)

var wallet := 0
# Completed chapters, high scores and evidence are independent. Money,
# clothes, contracts and the one-use reward travel with the heroine.
var chapter := 1
var records := [0,0,0,0,0,0]
const GRADES := ["D","C","B","A","A+","S"]
var ranks := ["","","","","",""]
var cleared := 0
var best_times := [0,0,0,0,0,0] # Milliseconds of active combat.
var record: int:
	get: return records[chapter-1]
	set(value): records[chapter-1] = value
var best_rank: String:
	get: return ranks[chapter-1]
	set(value): ranks[chapter-1] = value
var terminals := 0
var beat_kills := 0

func choose(number: int) -> void:
	if not entered and number>=1 and number<=Campaign.COUNT:
		if number!=chapter:
			pills_taken = false
			pills_flushed = false
		chapter = number
		_save()

func completed(number: int) -> bool:
	return (cleared & (1 << (number-1))) != 0

func has_page(number: int,index: int) -> bool:
	return (finds & (1 << ((number-1)*2+index))) != 0

func pages() -> int:
	var total := 0
	for bit in Campaign.COUNT*2:
		total += (finds >> bit) & 1
	return total

func full_archive() -> bool:
	return pages()==Campaign.COUNT*2 and next_stop()==0

func next_stop() -> int:
	for number in range(1,Campaign.COUNT+1):
		if not completed(number):
			return number
	return 0

var save_path: String
var save_failed := false
var kills := 0
var elapsed := 0.0
var combo := 0
var peak := 0
var remaining := 0.0
var wounds := 0
var earned := 0
var banked := 0
var next_perk := ""
var mono := false
var stake := 0
var needed := 0
var doubled := 0
var points := 0
var clues := 0
var perks: Array[String] = []
var offers: Array[String] = []
var settled := false
var new_record := false

func _init(path: String = PROFILE) -> void:
	save_path = path
	if path.is_empty() or not FileAccess.file_exists(path):
		return
	var profile := ConfigFile.new()
	if profile.load(path) != OK:
		save_failed = true
		return
	wallet = maxi(0, int(profile.get_value("pink", "wallet", 0)))
	fail_streak = maxi(0,int(profile.get_value("pink","fail_streak",0)))
	lost_wager = bool(profile.get_value("pink","lost_wager",false))
	record = maxi(0, int(profile.get_value("pink", "score", 0)))
	best_rank = str(profile.get_value("pink", "rank", ""))

	var saved_looks = profile.get_value("pink","owned",owned)
	for id in LOOKS:
		if id in saved_looks and id not in owned:
			owned.append(id)
	var previous := str(profile.get_value("pink","look","daily"))
	if previous in owned:
		look = previous
	job = clampi(int(profile.get_value("pink","job",0)),0,JOBS.size()-1)
	finds = int(profile.get_value("pink","clues",0))
	visits = int(profile.get_value("pink","visits",0))
	# Older builds saved only the score, rank and wallet after a victory.
	cleared = int(profile.get_value("campaign","cleared",int(record>0 or visits>0))) & 63
	for n in range(1,Campaign.COUNT+1):
		best_times[n-1] = maxi(0,int(profile.get_value("campaign","time_ms_%d"%n,0)))
		if n==1:
			continue
		records[n-1] = maxi(0,int(profile.get_value("campaign","score_%d"%n,0)))
		ranks[n-1] = str(profile.get_value("campaign","rank_%d"%n,""))
	chapter = clampi(int(profile.get_value("campaign","chapter",1)),1,Campaign.COUNT)
	last_ending = str(profile.get_value("campaign","ending",""))
	if last_ending not in ["taken","flushed"]:
		last_ending = ""
	mix = clampi(int(profile.get_value("pink","mix",0)),0,MIXES.size()-1)
	trophies = int(profile.get_value("pink","trophies",0))
	saved_demo = bool(profile.get_value("pink","demo",false))
	recording = bool(profile.get_value("pink","recording",false))
	for i in range(1,4):
		wins[i] = maxi(0,int(profile.get_value("pink","wins_%d"%i,0)))
	mono = bool(profile.get_value("pink", "mono", false))
	var saved := str(profile.get_value("pink", "next_perk", ""))
	if saved in PERKS:
		next_perk = saved

func record_failure() -> void:
	if settled:
		return
	fail_streak += 1
	lost_wager = lost_wager or wager_live
	_save()

func _save() -> void:
	if save_path.is_empty() or save_failed:
		return
	var profile := ConfigFile.new()
	profile.set_value("pink","mix",mix)
	profile.set_value("pink","fail_streak",fail_streak)
	profile.set_value("pink","lost_wager",lost_wager)
	profile.set_value("pink","trophies",trophies)
	profile.set_value("pink","demo",saved_demo)
	profile.set_value("pink","recording",recording)
	for i in range(1,4):
		profile.set_value("pink","wins_%d"%i,wins[i])
	profile.set_value("pink","owned",owned)
	profile.set_value("pink","look",look)
	profile.set_value("pink","job",job)
	profile.set_value("pink","clues",finds)
	profile.set_value("pink","visits",visits)
	profile.set_value("pink", "wallet", wallet)
	profile.set_value("pink", "score", records[0])
	profile.set_value("pink", "rank", ranks[0])
	profile.set_value("campaign","chapter",chapter)
	profile.set_value("campaign","cleared",cleared)
	profile.set_value("campaign","ending",last_ending)
	for n in range(1,Campaign.COUNT+1):
		profile.set_value("campaign","time_ms_%d"%n,best_times[n-1])
		if n==1:
			continue
		profile.set_value("campaign","score_%d"%n,records[n-1])
		profile.set_value("campaign","rank_%d"%n,ranks[n-1])
	profile.set_value("pink", "mono", mono)
	profile.set_value("pink", "next_perk", next_perk)
	save_failed = profile.save(save_path) != OK

func toggle_palette() -> void:
	mono = not mono
	_save()

# The one-shot reward is only consumed when the entrance actually opens.
func enter() -> void:
	if entered:
		return
	entered = true
	if wager_armed and wallet>=WAGER:
		wager_live = true
		wallet -= WAGER
	wager_armed = false
	if next_perk in PERKS and perks.is_empty():
		if matched(next_perk):
			rhythm(4)
		perks.append(next_perk)
		next_perk = ""
	if pills_taken:
		rhythm(3)
	if wager_live or not perks.is_empty():
		_save()

func window() -> float:
	return (5.5 if "echo" in perks else 3.5) - (1.0 if look=="stage" else 0.0)

func tick(delta: float) -> void:
	elapsed += delta
	rush = maxf(0.0,rush-delta)
	remaining = maxf(0, remaining - delta)
	if remaining <= 0:
		combo = 0

func register_kill(style: String, boss: bool) -> int:
	if settled:
		return 0
	var before := wallet
	combo += 1
	peak = maxi(peak, combo)
	remaining = window()
	kills += 1
	var fee := 200 if boss else 50
	if look=="business":
		fee = fee*3/2
	if style != "gun" and "tip" in perks:
		fee *= 2
	wallet += fee
	earned += fee
	var swap := combo>1 and last_style!=style
	repeat_style = repeat_style+1 if last_style==style else 1
	var value := 100+40*mini(combo-1,6)-mini(65,maxi(0,repeat_style-3)*18)
	if swap:
		moves += 1
		value += 180 if look=="stage" else 90
	if style in ["desk","wall","chain"]:
		value += 75
	if style not in used:
		value += 85
		used[style] = true
	last_style = style
	points += value*2 if rush>0 else value
	rhythm(2 if swap or style in ["finish","desk","wall"] else 1)
	var bonus := 10 * mini(8, combo)
	if style in ["finish","desk","wall"] and "velvet" in perks:
		rhythm(2)
	if "solo" in perks:
		if needed == 0:
			needed = 3
		stake += bonus
		needed -= 1
		if needed == 0:
			_credit(stake * 2)
			doubled += 1
			stake = 0
	else:
		_credit(bonus)
	_save()
	return wallet - before

func _credit(value: int) -> void:
	wallet += value
	banked += value
	earned += value

func _draw_perks() -> void:
	var pool := PERKS.keys().filter(func(id): return id not in perks and id not in RARE)
	pool.shuffle()
	# Показываем как можно больше новых вариантов при смене набора.
	var old := offers.duplicate()
	offers.clear()
	for id in pool:
		if id not in old:
			offers.append(id)
	for id in old:
		offers.append(id)
	offers.resize(3)
	# An S or a complete demo guarantees a rare on the first deal.
	var rare := RARE.filter(func(id): return id not in perks and id not in old)
	if not rare.is_empty() and ((redraws==0 and (rank_letter()=="S" or tapes==3)) or randf()<0.20):
		offers[2] = rare.pick_random()

func reroll() -> bool:
	if wallet < price() or offers.is_empty():
		return false
	wallet -= price()
	redraws += 1
	_draw_perks()
	_save()
	return true

func pick(index: int) -> void:
	if not settled or index < 0 or index >= offers.size():
		return
	next_perk = offers[index]
	offers.clear()
	_save()

func wounded() -> int:
	var lost := stake
	wounds += 1
	combo = 0
	remaining = 0
	needed = 0
	stake = 0
	return lost

func clear_stage() -> void:
	rush = 0.0
	_credit(stake)
	stake = 0
	needed = 0
	_save()

func s_goal() -> int:
	return Campaign.GOALS[chapter-1] + (450 if look=="business" else 0)

func a_goal() -> int:
	return 3500+(chapter-1)*300

func b_goal() -> int:
	return 2600+(chapter-1)*200

func c_goal() -> int:
	return 2000+(chapter-1)*160

func plus_goal() -> int:
	return (a_goal()+s_goal())/2

func score() -> int:
	return points + peak * 75 + clues * 150 + maxi(0, 500 - wounds * 100) + maxi(0, 600 - int(elapsed) * 5)

func rank_letter() -> String:
	var result := score()
	if result >= s_goal() and (moves>=3 or wounds==0):
		return "S"
	if result>=plus_goal() and (moves>=1 or wounds==0):
		return "A+"
	if result>=a_goal():
		return "A"
	if result>=b_goal():
		return "B"
	return "C" if result>=c_goal() else "D"

func job_complete() -> bool:
	var level := tier if settled else job_level(job)
	match job:
		1: return wounds<=(1 if level==0 else 0) and (level<2 or elapsed<=65.0)
		2: return moves>=5+level
		3: return papers and clues==2 and (level==0 or elapsed<=(90.0 if level==1 else 65.0))
	return true

func finish() -> void:
	if settled:
		return
	fail_streak = 0
	lost_wager = false
	tier = job_level(job)
	settled = true
	if chapter==Campaign.COUNT:
		last_ending = ending_choice()
	visits += 1
	cleared |= 1 << (chapter-1)
	if job>0 and job_complete():
		paid_job = job_fee(job)
		wins[job] += 1
	if mix==1 or (mix==2 and tapes==3) or (mix==3 and consoles==2):
		paid_mix = MIXES[mix][2]
	if wager_live and rank_letter() in ["A","A+","S"]:
		wager_return = WAGER*2
	var extra := paid_job+paid_mix+wager_return
	wallet += extra
	earned += extra-(WAGER if wager_live else 0)
	recording = recording or (papers and chapter==1)
	saved_demo = saved_demo or tapes==3
	var goals := [wounds==0,peak>=10,papers and clues==2,mix==1,tapes==3,wins[2]>=3]
	for i in goals.size():
		if goals[i] and (trophies&(1<<i))==0:
			earned_badges |= 1<<i
	trophies |= earned_badges
	_draw_perks()
	# A higher score can still be an A when a player repeats one move.
	# Preserve the best grade and fastest valid clear independently.
	var ms := roundi(elapsed*1000.0)
	if ms>0 and (not best_times[chapter-1] or ms<best_times[chapter-1]):
		best_times[chapter-1] = ms
	if best_rank.is_empty() or GRADES.find(rank_letter())>GRADES.find(best_rank):
		best_rank = rank_letter()
		new_record = true
	if score() > record:
		record = score()
		new_record = true
	_save()

extends SceneTree

const Run := preload("res://scripts/pink_step/run.gd")
var failures := 0

func check(condition: bool, label: String) -> void:
	if not condition:
		push_error(label)
		failures += 1

func medicine() -> void:
	var plain := Run.new("")
	check(not plain.choose_pills(true),"sink is only available in the final chapter")
	plain.enter()
	check(not plain.pills_taken and not plain.choose_pills(),"a dose is optional and cannot be taken in combat")
	for perk in ["","tempo"]:
		var dose := Run.new("")
		dose.next_perk = perk
		check(dose.choose_pills() and not dose.choose_pills(),"one choice per attempt")
		dose.enter()
		dose.enter()
		check(dose.pills_taken and dose.perks.size()==int(not perk.is_empty()),"keep choice and consume perk once")
	var last := Run.new("")
	last.choose(6)
	check(last.choose_pills() and not last.choose_pills(true),"taking and flushing are exclusive")
	last.choose(4)
	check(not last.pills_taken and not last.pills_flushed,"do not carry the choice to another chapter")
	last.choose(6)
	check(last.choose_pills(true) and not last.choose_pills(),"no dose after flushing")
	last.choose(6)
	last.next_perk = "tempo"
	last.enter()
	last.register_kill("finish",false)
	check(last.pills_flushed and last.score()==100,"story choice does not modify points")

func _initialize() -> void:
	medicine()
	check(not Run.PERKS.has("velvet") and not Run.PERKS.has("coda"),"no healing or extra lives")
	var path := "user://run_test_%d_%d.cfg"%[OS.get_process_id(),Time.get_ticks_usec()]
	var round_one := Run.new(path)
	for i in 16:
		round_one.register_kill("gun",i==15)
		check(round_one.offers.is_empty() and round_one.next_perk=="","No mid-fight interruptions")
	round_one.clear_stage()
	check(round_one.banked==1000 and round_one.wallet==1950,"Base pay + all series")
	round_one.finish()
	check(round_one.offers.size()==3,"Only the win screen deals cards")
	var first_set := round_one.offers.duplicate()
	check(round_one.price()==150 and round_one.reroll() and round_one.wallet==1800 and round_one.price()==450,"Reroll debit")
	for id in round_one.offers:
		check(id not in first_set,"New options")
	var pick := round_one.offers[1]
	round_one.pick(1)
	round_one.pick(2)
	round_one.toggle_palette()
	check(round_one.next_perk==pick and round_one.offers.is_empty() and not round_one.reroll(),"Only one pick")
	var run := Run.new(path)
	check(run.mono and run.next_perk==pick and run.wallet==1800 and run.record==round_one.score() and run.best_rank==round_one.rank_letter(),"Profile reload")
	run.enter()
	check(run.perks==[pick] and Run.new(path).next_perk=="","One attempt only")
	var risk := Run.new("")
	risk.next_perk = "solo"
	risk.enter()
	for i in 2:
		risk.register_kill("gun",false)
	check(risk.wounded()==30 and risk.wallet==100 and risk.stake==0 and risk.combo==0,"Lose only bonus")
	for i in 3:
		risk.register_kill("gun",false)
	check(risk.doubled==1 and risk.needed==0 and risk.stake==0 and risk.banked==120 and risk.wallet==370,"Double without interruption")
	risk.tick(6.0)
	check(risk.combo==0 and risk.peak==3,"Combo timer")
	risk.register_kill("gun",false)
	risk.clear_stage()
	check(risk.wallet==430 and risk.stake==0,"Partial bonus paid on clear")
	for score in [1999,2000,2599,2600,3499,3500,5049,5050,6599,6600]:
		var test := Run.new("")
		test.points = score
		var expected := "S" if score>=6600 else "A+" if score>=5050 else "A" if score>=3500 else "B" if score>=2600 else "C" if score>=2000 else "D"
		check(test.rank_letter()==expected,"Rank at %d"%score)
	var skilled := Run.new("")
	skilled.points = 6700
	skilled.wounded()
	check(skilled.rank_letter()=="S","grade depends only on combo points")
	var dance := Run.new("")
	dance.look = "stage"
	dance.contract(2)
	for method in ["gun","melee","gun","finish","gun","throw"]:
		dance.register_kill(method,false)
	check(dance.peak==6 and dance.job_complete() and dance.window()==3.5 and dance.points==2100,"combo contract")
	dance.tick(3.49)
	check(dance.combo==6,"combo lasts for the whole window")
	dance.tick(0.02)
	check(dance.combo==0 and dance.score()==2100,"timeout resets only the streak")
	var original := Run.new("")
	original.contract(3)
	original.clues = 2
	check(not original.job_complete(),"Finding notes alone does not fulfil the recording contract")
	original.papers = true
	original.finish()
	check(original.wallet==1100 and original.paid_job==800,"Recording and notes contract")
	var business := Run.new("")
	business.look = "business"
	business.contract(1)
	business.register_kill("gun",false)
	business.register_kill("gun",true)
	business.wounded()
	business.wounded()
	business.finish()
	check(business.wallet==405 and business.s_goal()==7050 and business.paid_job==0,"Business suit and failed contract")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var timed := Run.new("")
	timed.job = 1
	for level in 3:
		timed.wins[1] = level
		timed.elapsed = [120.0,90.0,65.0][level]
		check(timed.job_complete(),"time limit inclusive")
		timed.elapsed += 0.1
		check(not timed.job_complete(),"overtime")
	if not failures:
		print("PASS post-win perk, palette, payouts, rerolls, failed and successful stake, combo, all rank boundaries, profile reload")
	quit(int(failures!=0))

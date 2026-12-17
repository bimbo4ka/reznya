extends SceneTree
const Run := preload("res://scripts/pink_step/run.gd")
const Campaign := preload("res://scripts/pink_step/campaign.gd")
var failures := 0
var path := ""

func _initialize() -> void:
	verify.call_deferred()

func check(ok: bool,what: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ",what)

func verify() -> void:
	var expected_ids := [
		["pink_contract","pink_notebook"], ["afterglow_log","afterglow_warning"],
		["starlight_writeoff","starlight_sheet"], ["aurelia_coat","aurelia_bid"],
		["prism_take","prism_log"], ["crown_packet","crown_order"]
	]
	for i in expected_ids.size():
		var clues := Campaign.notes(i+1)
		check(clues.map(func(page): return page.id)==expected_ids[i],"saved clue order for chapter %d"%(i+1))
	path = "user://migration_%d_%d.cfg"%[OS.get_process_id(),Time.get_ticks_usec()]
	var old := ConfigFile.new()
	old.set_value("pink","wallet",11030)
	old.set_value("pink","score",4255)
	old.set_value("pink","rank","A")
	old.set_value("pink","mono",false)
	old.set_value("pink","next_perk","")
	check(old.save(path)==OK,"create old format")
	var r := Run.new(path)
	check(not r.pills_taken and not r.pills_flushed and r.last_ending=="","legacy profile defaults to neutral")
	check(r.fail_streak==0 and not r.lost_wager,"legacy failure defaults")
	r.wager_live = true
	r.record_failure()
	r = Run.new(path)
	r.record_failure()
	r = Run.new(path)
	check(r.fail_streak==2 and r.lost_wager,"failed wager survives subsequent attempts")
	check(not r.save_failed and r.wallet==11030 and r.chapter==1 and r.completed(1) and r.next_stop()==2,"legacy progress")
	check(r.record==4255 and r.best_rank=="A" and r.best_times[0]==0 and r.pages()==0,"legacy score")
	r.found(0)
	r.found(1)
	r.found(0)
	r.toggle_palette()
	check(r.wear("sport") and r.wallet==9780 and r.pages()==2,"outfit and clues")
	r.choose(9)
	check(r.chapter==1,"invalid level")
	var ids := {}
	var last_wallet := r.wallet
	var reward := ""
	for n in range(1,Campaign.COUNT+1):
		for clue in Campaign.notes(n):
			check(clue.id not in ids and not clue.title.is_empty() and not clue.body.is_empty(),"unique document")
			ids[clue.id] = true
		if n==1:
			continue
		r = Run.new(path)
		r.choose(n)
		r = Run.new(path)
		check(not r.save_failed and r.chapter==n and r.wallet==last_wallet and r.mono and r.look=="sport","shared progression %d"%n)
		check(r.next_stop()==n and not r.completed(n) and not r.record and not r.has_page(n,0),"independent chapter %d"%n)
		check(r.next_perk==reward and not r.entered and r.perks.is_empty(),"bonus in corridor")
		r.toggle_bet()
		r.enter()
		r.enter()
		check(r.next_perk.is_empty() and (reward.is_empty() or r.perks==[reward]) and r.wallet==last_wallet-300,"single debit on entry")
		r.choose(1)
		check(r.chapter==n and Run.new(path).next_perk.is_empty(),"lock in combat")
		for i in 16+n:
			r.register_kill("gun" if i%2 else "melee",i==15+n)
			check(r.offers.is_empty() and not r.settled,"no interruption during combat")
		for k in 2:
			r.found(k)
			r.clues += 1
		r.papers = true
		r.elapsed = 33.125+n
		r.points = r.s_goal()
		r.clear_stage()
		r.finish()
		last_wallet = r.wallet
		var saved := Run.new(path)
		check(saved.fail_streak==0 and not saved.lost_wager,"victory clears failure history")
		r.finish()
		check(r.wallet==last_wallet and r.wager_return==600 and r.offers.size()==3 and r.best_rank=="S","post-win award once %d"%n)
		check(r.pages()==2*n and r.full_archive()==(n==6) and r.visits==n-1,"archive progression")
		reward = r.offers[0]
		r.pick(0)
		r.pick(1)
		check(r.next_perk==reward and r.offers.is_empty(),"one post-win pick")
	r = Run.new(path)
	check(r.full_archive() and r.next_stop()==0 and r.cleared==63 and r.finds==4095 and r.wallet==last_wallet,"full completion after reload")
	check(not r.recording and r.records[0]==4255 and r.ranks[0]=="A","preserve Pink Step")
	for i in range(1,6):
		check(r.ranks[i]=="S" and r.records[i]==Campaign.GOALS[i] and r.best_times[i]==34125+i*1000,"individual records")
	r.choose(3)
	var old_top := r.record
	r.wounded()
	r.points = 54000
	r.elapsed = 79.0
	r.finish()
	r = Run.new(path)
	check(r.best_rank=="S" and r.record>old_top and r.best_times[2]==36125,"best grade and time survive slower higher score A")
	r.elapsed = 24.007
	r.finish()
	r = Run.new(path)
	check(r.best_times[2]==24007 and r.best_rank=="S" and r.record>old_top,"new time survives reload")
	var cfg := ConfigFile.new()
	check(cfg.load(path)==OK,"read new format")
	cfg.set_value("campaign","chapter",800)
	cfg.set_value("campaign","ending","unknown")
	cfg.set_value("pink","wallet",-63)
	cfg.set_value("pink","next_perk","unknown")
	cfg.save(path)
	r = Run.new(path)
	check(r.chapter==6 and r.wallet==0 and r.next_perk.is_empty(),"invalid inputs")
	check(r.last_ending=="","unrecognized ending falls back to the neutral scene")
	for ending in ["flushed","taken",""]:
		var finale := Run.new(path)
		finale.choose(6)
		if ending!="":
			check(finale.choose_pills(ending=="flushed"),"choose "+ending)
		finale.enter()
		finale.finish()
		var reloaded := Run.new(path)
		check(not reloaded.pills_taken and not reloaded.pills_flushed and reloaded.last_ending==ending,"archive only the completed ending")
	if failures==0:
		print("PASS legacy migration, 6 independent records, 12 clues, shared rewards, one-shot bonuses, wagers and endings")
	quit(int(failures>0))

func _finalize() -> void:
	if path and FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

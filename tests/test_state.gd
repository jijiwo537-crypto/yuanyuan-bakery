extends SceneTree

var checks = 0
var failures = 0

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: ",message)

func _initialize() -> void:
	var s = BakeryState.new()
	s.save_path = "user://unit_test_only.json"
	check(s.level() == 1,"initial level")
	check(s.review_stars(0,4,4,0) == 3,"all attended and satisfied guests guarantee three stars")
	check(s.review_stars(0,4,3,1) < 3,"missed guest prevents care-based three stars")
	check(s.day_goals()[2] < 100,"early shift revenue goal stays reachable")
	check(s.bake(0).is_empty(),"basic bake starts")
	check(s.data.coins == 278,"ingredients deducted once")
	check(not s.bake(0).is_empty() and s.data.coins == 278,"double bake refused")
	check(not s.tick(2),"job does not finish early")
	check(s.tick(3) and s.data.stock[0] == 3,"completion grants one dessert")
	check(not s.tick(10) and s.data.stock[0] == 3,"completion cannot duplicate")
	check(s.serve(0).coins == s.price_of(0) and s.data.stock[0] == 2,"serve consumes and pays")
	s.serve(1)
	s.serve(2)
	check(s.level() == 2 and s.data.stars == 6,"XP unlocks recipe; orders no longer hand out diamonds")
	s.data.stock = s.empty_stock()
	check(s.serve(0).is_empty(),"missing inventory cannot be sold")
	check(not s.bake(2).is_empty(),"locked recipe refused")
	check(not s.bake(-1).is_empty(),"invalid recipe refused")
	s.data.coins = 0
	check(s.bake(0).is_empty() and s.data.coins == 0,"free rescue prevents soft lock")
	s.tick(20)
	s.data.coins = 10000
	check(int(BakeryState.new().data.minis) == 0,"a new shop has no helper until the first day closes")
	var reset_state = BakeryState.new()
	reset_state.save_path = "user://reset_helper_test_only.json"
	reset_state.save_game()
	var reloaded = BakeryState.new()
	reloaded.save_path = reset_state.save_path
	check(reloaded.load_game() and int(reloaded.data.minis) == 0 and not reloaded.data.staff,"a reset save reloads without the helper on day one")
	for path in [reset_state.save_path,reset_state.save_path+".bak"]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	# The first day's closing brings her (main.gd end_day).
	s.data.minis = 1
	s.data.staff = true
	check(not s.upgrade("minis").is_empty(),"the helper is not hired twice")
	var before = s.data.coins
	check(not s.upgrade("staff").is_empty() and s.data.coins == before,"staff not hired twice")
	for i in range(5): check(s.upgrade("oven").is_empty(),"oven upgrade %d" % i)
	check(not s.upgrade("oven").is_empty(),"oven cap")
	check(BakeryState.new().data.orders.size() == 8 and int(BakeryState.new().data.expansion) == 5,"every seat is open from the start")
	var coins_fixed = int(s.data.coins)
	check(not s.upgrade("expansion").is_empty() and not s.upgrade("decor").is_empty() and int(s.data.coins) == coins_fixed,"seats and income cannot be upgraded")
	check(not s.upgrade("unknown").is_empty(),"unknown upgrade refused")
	var counts = [0,0,0,0,0]
	for i in range(100000): counts[s.rarity_from_roll((i+0.5)/100000.0)] += 1
	check(counts == [55000,27000,12000,5500,500],"all configured rarity weights match distribution")
	check(s.rarity_from_roll(0.0,2) == 2,"epic pity conditional lower boundary")
	check(s.rarity_from_roll(0.999999,3) == 4,"legend pity still includes prism")
	s.data.stars = 0
	check(s.draw().is_empty(),"draw does not issue without currency")
	s.data.stars = 999
	s.data.pity_epic = 19
	check(s.draw().rarity >= 2 and s.data.pity_epic == 0,"20th draw epic guarantee")
	s.data.pity_legend = 59
	check(s.draw().rarity >= 3 and s.data.pity_legend == 0,"60th draw legend guarantee")
	# The legend guarantee can roll the top tier too; start this check clean.
	s.data.menu.erase("prism")
	s.data.pity_prism = 149
	var prize = s.draw()
	check(prize.rarity == 4 and s.data.pity_prism == 0,"150th draw prism guarantee")
	check(prize.prize == "recipe" and s.owns(s.recipe_index("prism")),"top prize puts the starry cake on the menu")
	s.data.pity_prism = 199
	before = s.data.stars
	var again = s.draw()
	check(again.prize == "gems" and s.data.stars == before-3+20,"top prize pays diamonds once the cake is owned")
	s.data.menu.erase("prism")
	# Dishes come from the shop now: bought and starred up with coins.
	var prism = s.recipe_index("prism")
	s.data.coins = 0
	check(not s.buy_recipe(prism).is_empty(),"cannot buy without coins")
	s.data.xp = 100000
	s.data.coins = 100000
	check(s.buy_recipe(prism).is_empty() and s.owns(prism) and s.menu_stars(prism) == 1,"bought dish joins the menu")
	var coins_before = s.data.coins
	var c1 = s.star_cost(prism)
	check(s.star_up(prism).is_empty() and s.menu_stars(prism) == 2 and s.data.coins == coins_before-c1,"star up costs coins")
	check(s.price_of(prism) == int(round(128*BakeryState.ECONOMY*BakeryState.WEB_PAY*1.1)),"menu star raises dish price")
	for k in range(3): s.star_up(prism)
	check(s.menu_stars(prism) == 5 and s.star_cost(prism) == -1 and not s.star_up(prism).is_empty(),"stars cap at five")
	s.save_game()
	var fresh_state = BakeryState.new()
	check(fresh_state.unlocked_recipes().size() == 3 and not fresh_state.bake(fresh_state.recipe_index("donut")).is_empty(),"new shop starts with three starter dishes")
	var loaded = BakeryState.new()
	loaded.save_path = s.save_path
	check(loaded.load_game() and int(loaded.data.menu.prism) == 5,"reveal reward survives relaunch")
	s.data.day_claimed = ""
	check(s.claim_daily() and not s.claim_daily(),"daily reward once per UTC day")
	s.data.last_seen = int(Time.get_unix_time_from_system())-12*3600
	s.data.coins = 500
	s.data.oven = 0
	s.data.decor = 0
	var f = FileAccess.open(s.save_path,FileAccess.WRITE)
	f.store_string(JSON.stringify(s.data)); f.close()
	var before_load = int(s.data.coins)
	check(loaded.load_game() and loaded.offline_reward == 0 and int(loaded.data.coins) == before_load,"no idle income while away")
	loaded.data.last_seen = int(Time.get_unix_time_from_system())+3600
	f = FileAccess.open(s.save_path,FileAccess.WRITE)
	f.store_string(JSON.stringify(loaded.data)); f.close()
	check(loaded.load_game() and loaded.offline_reward == 0,"future clock gives no offline windfall")
	check(loaded.valid_save(loaded.data),"roundtrip schema valid")
	var broken = loaded.data.duplicate(true)
	broken.stock = [-1,0,0]
	check(not loaded.valid_save(broken),"negative stock rejected")
	broken = loaded.data.duplicate(true)
	broken.orders = [99,0,0,0,0,0,0,0]
	check(not loaded.valid_save(broken),"bad recipe ID rejected")
	loaded.save_game()
	f = FileAccess.open(s.save_path,FileAccess.WRITE)
	f.store_string("invalid"); f.close()
	check(loaded.load_game(),"corrupt save recovers from backup")
	s.fresh()
	check(s.pickup(0) and s.data.stock[0] == 1 and s.data.cargo == [0],"pickup reserves inventory")
	var delivered = s.deliver(0)
	check(delivered.coins == s.price_of(0) and s.data.cargo.is_empty(),"delivery pays once and consumes tray")
	check(s.deliver(0).is_empty(),"empty tray cannot pay twice")
	s.pickup(0)
	s.data.quality = 6
	delivered = s.deliver(1)
	check(delivered.tip == int(6*BakeryState.ECONOMY*BakeryState.WEB_PAY),"mixing quality tip")
	s.tick_service(23)
	check(s.data.combo == 0,"combo expires after inactivity")
	# Day one seats at most two guests, so make sure seat 0 has one.
	s.data.guests[0] = 0
	s.data.patience[0] = 0.1
	check(s.tick_service(1).has(0) and s.data.lost == 1,"impatient guest departs without awarding income")
	s.data.shift_served = 6
	check(s.claim_shift() and not s.claim_shift(),"opening goal pays exactly once")
	for path in [s.save_path,s.save_path+".bak",s.save_path+".tmp"]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	print("STATE TESTS: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

class_name BakeryState
extends RefCounted

const SAVE_PATH = "user://bakery_v1.json"
var save_path = SAVE_PATH
var catalog: Dictionary
var data: Dictionary
var rng = RandomNumberGenerator.new()
var offline_reward = 0
var save_error = ""
## Chapters, side quests, daily/weekly tasks and check-in (data/quests.json).
var progress: Progress

func _init() -> void:
	catalog = JSON.parse_string(FileAccess.get_file_as_string("res://data/catalog.json"))
	rng.randomize()
	fresh()
	progress = Progress.new(self)

func fresh() -> void:
	data = {"version":1,"coins":280,"stars":6,"xp":0,"served":0,"stock":[],"job":{},"staff":false,"oven":0,"decor":0,"expansion":MAX_EXPANSION,"orders":[0,0,0,0,0,0,0,0],"guests":[0,1,2,-1,-1,-1,-1,-1],"collection":{},"equipped":"","menu":{},"draws":0,"pity_epic":0,"pity_legend":0,"pity_prism":0,"history":[],"last_seen":int(Time.get_unix_time_from_system()),"sound":true,"haptics":true,"motion":true,"day_claimed":"","tutorial":false}
	data.stock = empty_stock()
	data.stock[0] = 2
	data.merge({"cargo":[],"combo":0,"combo_remaining":0.0,"best_combo":0,"shift_served":0,"shift_claimed":false,"quality":0,"patience":[100.0,100.0,100.0,100.0,100.0,100.0,100.0,100.0],"lost":0})
	data.merge({"day":1,"whisk":0,"piping":0,"affection":{},"best_day_stars":{}})
	data.merge({"achievements":{},"perfects":0,"cleaned":0,"three_stars":0,"upgrades":0,"minis":0,"visits":{}})
	# No employee on the first day: the helper joins when it closes.
	data.staff = false
	data.menu = starter_menu()

## [id, title, description, stat, goal, diamonds, secret]. Secret ones show
## as「？？？」until earned. "feat:x" stats are moments the game records as
## they happen (see feat()), so they can only be earned by doing them.
const ACHIEVEMENTS = [
	["first_serve","第一位客人","送出第一份甜點","served",1,2,false],
	["serve_50","人氣小店","累計款待 50 位客人","served",50,3,false],
	["serve_200","甜點達人","累計款待 200 位客人","served",200,6,false],
	["serve_1000","小鎮的味道","累計款待 1000 位客人","served",1000,15,false],
	["perfect_10","完美主義","製作時拿到 30 次 PERFECT","perfects",30,3,false],
	["perfect_50","匠人之手","製作時拿到 50 次 PERFECT","perfects",50,6,false],
	["perfect_chain","完美三連","連續 3 份甜點每一步都是 PERFECT","feat:perfect_chain",3,5,false],
	["close_call","千鈞一髮","在客人快要等不下去時及時送上甜點","feat:close_call",1,3,false],
	["clean_day","零失誤","一天款待至少 8 位客人，而且沒有任何客人失望離開","feat:clean_day",1,5,false],
	["big_day","大豐收","單日營收達到 250 金幣","feat:best_day",250,6,false],
	["rush_6","午間戰神","在一次午間尖峰中送出 6 份甜點","feat:rush_best",6,5,false],
	["full_house","大家都來了","同一天款待過全部 7 位客人","feat:full_house",1,6,false],
	["vip_10","貴賓之友","款待 10 位貴賓","feat:vip",10,5,false],
	["days_3","開店三天","完成 3 天營業","days",3,2,false],
	["days_30","老字號","完成 30 天營業","days",30,10,false],
	["three_star","三星好評","單日拿到三顆星","three_stars",1,3,false],
	["three_star_10","口碑名店","累計 10 天拿到三顆星","three_stars",10,8,false],
	["clean_20","整潔小店","收拾 50 張桌子","cleaned",50,2,false],
	["heart_3","好朋友","任一位客人好感度達到 Lv.3","heart",3,3,false],
	["heart_8","摯友","任一位客人好感度達到 Lv.8","heart",8,8,false],
	["friends_all","社交達人","全部 7 位客人的好感度都達到 Lv.3","friends",7,12,false],
	["story_1","第一個故事","完成任一位客人的特別故事","feat:stories",1,3,false],
	["story_all","故事收藏家","完成全部客人的特別故事","story_all",1,20,false],
	["streak_7","七天之約","連續簽到 7 天","feat:streak",7,6,false],
	["upgrade_5","用心經營","完成 5 次購買或升級","upgrades",5,3,false],
	["rich","小富翁","同時擁有 1000 金幣","coins",1000,4,false],
	["gems_50","閃閃發光","同時擁有 50 顆鑽石","gems",50,5,false],
	["menu_8","豐盛菜單","菜單上有 8 道料理","menu",8,3,false],
	["menu_30","甜點百科","菜單上有 30 道料理","menu",30,10,false],
	["menu_all","全餐大師","菜單上有全部料理","menu_all",1,25,false],
	["donuts","甜甜圈全家福","四種口味的甜甜圈都在菜單上","donuts",4,4,false],
	["floats","昭和汽水屋","三種奶油汽水都在菜單上","floats",3,4,false],
	["star_5","招牌料理","任一道料理升到 ★5","menu_star",5,6,false],
	["star_5x3","三大招牌","3 道料理都升到 ★5","stars5",3,12,false],
	["rainbow","星夜主廚","把永恆星夜蛋糕放上菜單","rainbow",1,10,false],
	["lucky","好運爆棚","從驚喜盒開出傳說以上的獎品","feat:lucky",1,5,false],
	["orange_pancake","鬆餅貓","讓橘子吃到鬆餅","feat:orange_pancake",1,3,true],
	["laide_rain","雨天的約會","在下雨天款待萊得","feat:laide_rain",1,3,true],
	["riceball_bun","紅豆小孩","讓飯糰吃到紅豆麵包","feat:riceball_bun",1,3,true],
	["night_owl","夜貓子","在深夜 0 點到 4 點之間打開小店","feat:night_owl",1,3,true],
	# Long goals: none of these can land during the first chapter.
	["serve_500","人氣名店","累計款待 500 位客人","served",500,10,false],
	["perfect_200","職人魂","製作時拿到 200 次 PERFECT","perfects",200,10,false],
	["perfect_chain_10","十全十美","連續 10 份甜點每一步都是 PERFECT","feat:perfect_chain",10,12,false],
	["days_60","日日好時光","完成 60 天營業","days",60,15,false],
	["three_star_30","星光閃耀","累計 30 天拿到三顆星","three_stars",30,12,false],
	["clean_150","一塵不染","收拾 150 張桌子","cleaned",150,6,false],
	["rush_10","尖峰王者","在一次午間尖峰中送出 10 份甜點","feat:rush_best",10,10,false],
	["vip_50","貴賓滿堂","款待 50 位貴賓","feat:vip",50,12,false],
	["rich_5000","大富翁","同時擁有 5000 金幣","coins",5000,10,false],
	["gems_150","鑽石收藏家","同時擁有 150 顆鑽石","gems",150,10,false],
	["big_day_500","超級豐收","單日營收達到 500 金幣","feat:best_day",500,12,false],
	["early_bird","早起的圓圓","在早上 7 點前完成簽到","feat:early_bird",1,3,true],
]

## Records a moment for the "feat:" achievements. mode "max" keeps the best,
## "add" counts, "set" overwrites.
static var STORY_IDS: Array = []

func feat(name: String, value: int = 1, mode: String = "max") -> void:
	if not data.has("feats") or not data.feats is Dictionary: data.feats = {}
	var old = int(data.feats.get(name,0))
	match mode:
		"add": data.feats[name] = old+value
		"set": data.feats[name] = value
		_: data.feats[name] = maxi(old,value)

func owns_id(id: String) -> bool:
	return owns(recipe_index(id))

func achievement_value(stat: String) -> int:
	if stat.begins_with("feat:"):
		return int(data.get("feats",{}).get(stat.substr(5),0)) if data.get("feats",{}) is Dictionary else 0
	match stat:
		"gems": return int(data.stars)
		"friends":
			var n = 0
			for c in catalog.characters:
				if affection_level(str(c.id)) >= 3: n += 1
			return n
		"story_all":
			if STORY_IDS.is_empty():
				for e in JSON.parse_string(FileAccess.get_file_as_string("res://data/story.json")).events: STORY_IDS.append(str(e.id))
			var done = data.get("story",{}).get("done",{}) if data.get("story",{}) is Dictionary else {}
			for id in STORY_IDS:
				if not done.has(id): return 0
			return 1
		"donuts":
			var n = 0
			for id in ["donut","donut_plain","donut_choco","donut_milk"]: if owns_id(id): n += 1
			return n
		"floats":
			var n = 0
			for id in ["soda_blue","soda_melon","coffee_float"]: if owns_id(id): n += 1
			return n
		"stars5":
			var n = 0
			for i in range(catalog.recipes.size()): if menu_stars(i) >= MAX_MENU_STARS: n += 1
			return n
		"served": return int(data.served)
		"combo": return int(data.best_combo)
		"perfects": return int(data.get("perfects",0))
		"days": return int(data.day)-1
		"three_stars": return int(data.get("three_stars",0))
		"cleaned": return int(data.get("cleaned",0))
		"heart":
			var best = 1
			for id in data.affection: best = maxi(best,affection_level(id))
			return best
		"draws": return int(data.draws)
		"rainbow": return 1 if owns(recipe_index("prism")) else 0
		"menu": return menu_count()
		"menu_all": return 1 if menu_count() >= catalog.recipes.size() else 0
		"menu_star":
			var best = 0
			for i in range(catalog.recipes.size()): best = maxi(best,menu_stars(i))
			return best
		"upgrades": return int(data.get("upgrades",0))
		"coins": return int(data.coins)
	return 0

## Unlocks anything newly reached, pays its stars, and returns the new ones.
func check_achievements() -> Array:
	var fresh_unlocks = []
	if not data.achievements is Dictionary: data.achievements = {}
	for a in ACHIEVEMENTS:
		if data.achievements.has(a[0]): continue
		if achievement_value(a[3]) >= int(a[4]):
			data.achievements[a[0]] = int(Time.get_unix_time_from_system())
			data.stars += int(a[5])
			fresh_unlocks.append(a)
	return fresh_unlocks

func empty_stock() -> Array:
	var out = []
	out.resize(catalog.recipes.size())
	out.fill(0)
	return out

func stock_total() -> int:
	var total = 0
	for n in data.stock: total += int(n)
	return total

# ------------------------------------------------------------ menu
## The menu is what the shop can serve. Three starters are always on it; every
## other dish comes from the capsule machine. Drawing a dish again raises its
## star rank (each ★ above the first adds 10% to its price, up to ★5).
const MAX_MENU_STARS = 5

func starter_menu() -> Dictionary:
	var out = {}
	for r in catalog.recipes:
		if r.get("starter",false): out[str(r.id)] = 1
	return out

func recipe_index(id: String) -> int:
	for i in range(catalog.recipes.size()):
		if str(catalog.recipes[i].id) == id: return i
	return -1

func owns(index: int) -> bool:
	if index < 0 or index >= catalog.recipes.size(): return false
	if not data.has("menu") or not data.menu is Dictionary: data.menu = starter_menu()
	return int(data.menu.get(str(catalog.recipes[index].id),0)) > 0

func menu_count() -> int:
	var n = 0
	for i in range(catalog.recipes.size()): if owns(i): n += 1
	return n

func menu_stars(index: int) -> int:
	if not owns(index): return 0
	return mini(MAX_MENU_STARS,int(data.menu.get(str(catalog.recipes[index].id),0)))

## What a guest pays: coins are earned slowly on purpose (ECONOMY), and each
## menu star adds 10%.
const ECONOMY = 0.6
## Guests pay and tip 20% less than the catalogue price; the day's coin goals
## shrink with it, so stars stay as reachable as before.
const WEB_PAY = 0.8
func price_of(index: int) -> int:
	return maxi(1,int(round(float(recipe(index).price)*ECONOMY*WEB_PAY*(1.0+0.1*float(maxi(0,menu_stars(index)-1))))))

## Recipes on the shop's menu.
func unlocked_recipes() -> Array:
	var out = []
	for i in range(catalog.recipes.size()):
		if owns(i): out.append(i)
	return out

## Today's featured dish (main picks it each morning): ordered more often.
var featured = -1

## Favourite dishes per guest: when one is on the menu, they ask for it
## about half the time (otherwise they order like anyone else).
const FAVOURITES = {
	"orange": ["鬆餅"],
	"laide": ["葡萄果凍","抹茶"],
	"riceball": ["紅豆麵包","麵包","厚片"],
}
const FAVOURITE_CHANCE = {"orange":0.45,"laide":0.45,"riceball":0.6}

func random_order(guest: int = -1) -> int:
	var options = unlocked_recipes()
	if options.is_empty(): return 0
	if guest >= 0 and guest < catalog.characters.size():
		var kind = str(catalog.characters[guest].kind)
		if FAVOURITES.has(kind) and rng.randf() < FAVOURITE_CHANCE[kind]:
			var liked = options.filter(func(i):
				for word in FAVOURITES[kind]:
					if str(catalog.recipes[i].name).contains(word): return true
				return false)
			# The first word is the top favourite: weighted three times.
			for i in liked.duplicate():
				if str(catalog.recipes[i].name).contains(FAVOURITES[kind][0]): liked.append_array([i,i])
			if not liked.is_empty():
				var fav = liked[rng.randi_range(0,liked.size()-1)]
				ordered_today[fav] = true
				return fav
	if options.is_empty(): return 0
	var pick: int
	var fresh_ones = options.filter(func(i): return not ordered_today.has(i))
	if fresh_ones.is_empty():
		ordered_today.clear()
		fresh_ones = options
	if featured >= 0 and fresh_ones.has(featured) and rng.randf() < 0.3: pick = featured
	else: pick = fresh_ones[rng.randi_range(0,fresh_ones.size()-1)]
	ordered_today[pick] = true
	return pick

func level() -> int:
	return 1 + int(sqrt(float(data.xp) / 24.0))

func next_xp() -> int:
	return level() * level() * 24

func recipe(index: int) -> Dictionary:
	return catalog.recipes[index]

func bake(index: int) -> String:
	if index < 0 or index >= catalog.recipes.size(): return "找不到這份食譜"
	var r = recipe(index)
	if not data.job.is_empty(): return "烤箱正在忙碌中"
	if not owns(index): return "這道料理還不在菜單上"
	# A free basic batch prevents a permanent economic dead end.
	var rescue = index == 0 and data.coins < 2 and stock_total() == 0
	if data.coins < int(r.cost) and not rescue: return "金幣不足，先送出現有的甜點吧"
	data.coins -= 0 if rescue else int(r.cost)
	data.job = {"recipe":index,"remaining":float(r.seconds) * pow(0.82, data.oven),"total":float(r.seconds) * pow(0.82, data.oven)}
	return ""

func tick(delta: float) -> bool:
	if data.job.is_empty(): return false
	data.job.remaining -= delta
	if data.job.remaining <= 0.0:
		data.stock[int(data.job.recipe)] += 1
		data.job = {}
		return true
	return false

## Patience drains this many points per second (100 = full patience).
var patience_rate = 1.0/1.8

func tick_service(delta: float) -> Array:
	data.combo_remaining = maxf(0,float(data.combo_remaining)-delta)
	if data.combo_remaining <= 0: data.combo = 0
	var lost_slots = []
	# Seats left empty (that guest was still on screen) are offered again.
	refill_timer += delta
	if refill_timer >= 2.0:
		refill_timer = 0.0
		for i in range(data.guests.size()):
			if int(data.guests[i]) >= 0: continue
			var who = pick_guest()
			if who < 0: break
			data.guests[i] = who
			data.orders[i] = random_order(who)
			data.patience[i] = 100.0
	for i in range(data.patience.size()):
		if int(data.guests[i]) < 0: continue
		data.patience[i] -= delta*patience_rate
		if data.patience[i] <= 0:
			data.patience[i] = 100.0
			data.guests[i] = -1
			data.guests[i] = pick_guest()
			data.orders[i] = 0
			data.combo = 0
			data.lost += 1
			lost_slots.append(i)
	return lost_slots

func claim_shift() -> bool:
	if data.shift_claimed or data.shift_served < 6: return false
	data.shift_claimed = true
	data.coins += 50
	data.stars += 3
	return true

## Each guest visits at most twice a day; once everyone has been, seats
## stay empty. Guests already sitting somewhere are not picked again.
const MAX_VISITS = 3

func begin_day() -> void:
	data.visits = {}
	ordered_today.clear()
	for i in range(data.guests.size()): data.guests[i] = -1
	for i in range(data.guests.size()):
		data.guests[i] = pick_guest()
		data.patience[i] = 100.0
		# Every seat orders afresh (a new save starts with all seats on pudding).
		data.orders[i] = random_order(int(data.guests[i]))

## Dishes ordered so far today. New orders prefer the rest of the menu, so a
## day (the first, tutorial day included) goes through different dishes
## before anything repeats.
var ordered_today := {}

## Character kinds already visible somewhere (eating, leaving, strolling
## outside). The world keeps this up to date so nobody appears twice.
var busy_kinds: Array = []
var refill_timer = 0.0

## Day one is a gentle start: at most two guests in the shop at once.
func guest_cap() -> int:
	return 2 if int(data.get("day",1)) <= 1 else 999

func seated_count() -> int:
	var n = 0
	for g in data.guests: if int(g) >= 0: n += 1
	return n

func pick_guest() -> int:
	if seated_count() >= guest_cap(): return -1
	if not data.has("visits") or not data.visits is Dictionary: data.visits = {}
	var options = []
	for i in range(catalog.characters.size()):
		var id = str(catalog.characters[i].id)
		if int(data.visits.get(id,0)) >= MAX_VISITS: continue
		if data.guests.has(i) or data.guests.has(float(i)): continue
		if busy_kinds.has(str(catalog.characters[i].kind)): continue
		options.append(i)
	if options.is_empty(): return -1
	var pick = options[rng.randi_range(0,options.size()-1)]
	var key = str(catalog.characters[pick].id)
	data.visits[key] = int(data.visits.get(key,0))+1
	return pick

func serve(slot: int) -> Dictionary:
	if slot < 0 or slot >= data.orders.size() or int(data.guests[slot]) < 0: return {}
	var index = int(data.orders[slot])
	if int(data.stock[index]) <= 0: return {}
	data.stock[index] -= 1
	return complete_order(slot, false)

func pickup(index: int) -> bool:
	if index < 0 or index >= data.stock.size() or data.cargo.size() >= 3 or data.stock[index] <= 0: return false
	data.stock[index] -= 1
	data.cargo.append(index)
	return true

func deliver(slot: int) -> Dictionary:
	if slot < 0 or slot >= data.orders.size() or int(data.guests[slot]) < 0: return {}
	var found = data.cargo.find(int(data.orders[slot]))
	if found < 0: return {}
	data.cargo.remove_at(found)
	return complete_order(slot)

func complete_order(slot: int, manual: bool = true) -> Dictionary:
	var index = int(data.orders[slot])
	var guest_id = str(catalog.characters[int(data.guests[slot]) % catalog.characters.size()].id)
	var heart_before = affection_level(guest_id)
	if manual:
		data.combo = mini(99,data.combo+1)
		data.combo_remaining = combo_window()
		data.best_combo = maxi(data.best_combo,data.combo)
		data.affection[guest_id] = int(data.affection.get(guest_id,0)) + (2 if int(data.quality) >= 6 else 1)
	var earned = price_of(index) + data.decor * 2
	var tip = int((data.quality + (affection_level(guest_id)-1)*2)*ECONOMY*WEB_PAY) if manual else 0
	if manual: data.quality = 0
	earned += tip
	data.coins += earned
	if progress:
		progress.record("serve")
		progress.record("earn",earned)
		if tip > 0: progress.record("tip",tip)
		if manual: progress.record("combo",int(data.combo))
		if affection_level(guest_id) > heart_before: progress.record("heart")
	data.xp += 8 + index * 5
	data.served += 1
	data.shift_served += 1
	# Diamonds are rare: they come from check-ins, quests, achievements,
	# VIPs, stories and perfect days, not from every few orders.
	data.guests[slot] = -1
	data.guests[slot] = pick_guest()
	data.orders[slot] = random_order(int(data.guests[slot]))
	if slot < data.patience.size(): data.patience[slot] = 100.0
	return {"coins":earned,"slot":slot,"tip":tip,"combo":data.combo,"guest":guest_id,"affection":int(data.affection.get(guest_id,0)),"heart_level":affection_level(guest_id),"heart_up":affection_level(guest_id) > heart_before}

## Seconds a combo survives between deliveries.
func combo_window() -> float:
	return 22.0 if patience_rate < 1.0 else 10.0

func affection_level(id: String) -> int:
	return 1 + int(data.affection.get(id,0)) / 5

## Hands-on baking: the mini-game already happened, so the dessert is ready now.
func craft(index: int, quality: int) -> String:
	if index < 0 or index >= catalog.recipes.size(): return "找不到這份食譜"
	var r = recipe(index)
	if not owns(index): return "這道料理還不在菜單上"
	var rescue = index == 0 and data.coins < 2 and stock_total() == 0
	if data.coins < int(r.cost) and not rescue: return "金幣不足"
	data.coins -= 0 if rescue else int(r.cost)
	data.stock[index] += 1
	data.quality = mini(9,int(data.quality)+quality)
	if progress: progress.record("bake")
	return ""

## Coins needed today for one, two and three stars.
func day_goals(seconds: float = 120.0) -> Array:
	var d = int(data.day)
	var base = int((40 + d*6 + int(data.expansion)*8)*seconds/120.0*ECONOMY*WEB_PAY)
	return [base,int(base*1.45),int(base*1.85)]

func review_stars(earned: int, arrived: int, served_count: int, missed: int, seconds: float = 120.0) -> int:
	var stars = 0
	for goal in day_goals(seconds):
		if earned >= int(goal): stars += 1
	if arrived >= 3 and served_count >= arrived and missed == 0: return 3
	return stars

## Every sixth and seventh day is a weekend: a longer, busier shift.
func is_holiday(day: int = -1) -> bool:
	if day < 0: day = int(data.day)
	return (day-1)%7 >= 5

## Which work station makes this recipe: drinks at the bar, anything baked at
## the oven, and cold or piped desserts at the decorating counter.
func station(index: int) -> String:
	var r = recipe(clampi(index,0,catalog.recipes.size()-1))
	if str(r.get("kind","")).begins_with("drink"): return "bar"
	for verb in r.get("steps",["whisk","bake"]):
		if verb in HEAT_STEPS: return "oven"
	return "prep"

## Steps that cook with heat happen at the oven station.
const HEAT_STEPS = ["bake","toast","waffle","fry","griddle","crepe","oven"]

func steps_for(index: int) -> Array:
	var r = recipe(clampi(index,0,catalog.recipes.size()-1))
	return r.get("steps",["whisk","oven"])

## Every seat is open from the start; seats and income are not upgrades.
const MAX_EXPANSION = 5
const FIXED = ["decor","expansion"]

## Older saves bought seats one by one: open them all.
func fill_seats() -> void:
	data.expansion = MAX_EXPANSION
	while data.orders.size() < 3+MAX_EXPANSION:
		data.orders.append(random_order() if not catalog.is_empty() else 0)
		data.guests.append(-1)
	if not data.has("patience") or not data.patience is Array: data.patience = []
	while data.patience.size() < data.orders.size(): data.patience.append(100.0)

func upgrade_cost(kind: String) -> int:
	match kind:
		"staff": return 160
		"oven": return 90 * (int(data.oven) + 1)
		"decor": return 110 * (int(data.decor) + 1)
		"expansion": return 250 * (int(data.expansion) + 1)
		"whisk": return 70 * (int(data.whisk) + 1)
		"piping": return 80 * (int(data.piping) + 1)
		"minis": return 400
	return 999999

## Diamonds an upgrade also needs (they are the rare resource).
func upgrade_gems(kind: String) -> int:
	match kind:
		"minis": return 5
		"expansion": return 2*(int(data.expansion)+1)
	return 0

func upgrade(kind: String) -> String:
	if kind in FIXED: return "座位與收入不能升級"
	if kind not in ["staff","oven","whisk","piping","minis"]: return "無效的升級"
	var gems = upgrade_gems(kind)
	if kind == "minis":
		if int(data.minis) >= 1: return "員工已經到店囉"
		var c = upgrade_cost(kind)
		if data.coins < c: return "還差 %d 金幣" % (c - data.coins)
		if data.stars < gems: return "還差 %d 顆鑽石" % (gems - data.stars)
		data.coins -= c
		data.stars -= gems
		data.minis = int(data.minis)+1
		data.staff = true
		data.upgrades = int(data.get("upgrades",0))+1
		if progress: progress.record("upgrade")
		return ""
	if kind == "staff" and data.staff: return "小幫手已經到店囉"
	if kind != "staff" and int(data[kind]) >= 5: return "已達最高等級"
	var cost = upgrade_cost(kind)
	if data.coins < cost: return "還差 %d 金幣" % (cost - data.coins)
	if data.stars < gems: return "還差 %d 顆鑽石" % (gems - data.stars)
	data.coins -= cost
	data.stars -= gems
	data.upgrades = int(data.get("upgrades",0))+1
	if kind == "staff": data.staff = true
	else: data[kind] += 1
	if progress: progress.record("upgrade")
	return ""

func minimum_rarity() -> int:
	if data.pity_prism >= 149: return 4
	if data.pity_legend >= 59: return 3
	if data.pity_epic >= 19: return 2
	return 0

## Starting tier of a chest before the taps (see draw()).
const DRAW_BASE = [0.86,0.10,0.026,0.012,0.002]
const TAP_CHANCE = 0.3

## Chance of ending on each tier (start tier, then three 30% taps).
func draw_odds() -> Array:
	var taps = [pow(1.0-TAP_CHANCE,3),3*TAP_CHANCE*pow(1.0-TAP_CHANCE,2),3*TAP_CHANCE*TAP_CHANCE*(1.0-TAP_CHANCE),pow(TAP_CHANCE,3)]
	var out = [0.0,0.0,0.0,0.0,0.0]
	for b in range(5):
		for k in range(4): out[mini(4,b+k)] += float(DRAW_BASE[b])*taps[k]
	return out

func rarity_from_weights(roll: float, weights: Array) -> int:
	var target = clampf(roll,0.0,0.999999)
	for i in range(weights.size()):
		target -= float(weights[i])
		if target < 0.0: return i
	return weights.size()-1

func rarity_from_roll(roll: float, minimum: int = 0) -> int:
	var total = 0.0
	for i in range(minimum, catalog.rarities.size()): total += float(catalog.rarities[i].weight)
	var target = clampf(roll, 0.0, 0.999999999) * total
	for i in range(minimum, catalog.rarities.size()):
		target -= float(catalog.rarities[i].weight)
		if target < 0.0: return i
	return catalog.rarities.size() - 1

## Opens a surprise box (3 diamonds). The prize depends on the tier rolled:
##   日常 a bag of coins · 珍藏 more coins or experience · 夢幻 a free star for a
##   dish on the menu · 傳說 a new recipe · 星夜 永恆星夜蛋糕.
## When a tier has nothing left to give (every dish starred, every recipe
## owned) it pays diamonds instead. The prize is applied and saved before the
## show plays, so quitting mid-animation can neither lose nor reroll it.
func draw() -> Dictionary:
	if data.stars < 3: return {}
	data.stars -= 3
	# The chest starts at a rolled tier and each of the three taps has a 30%
	# chance to raise it one tier (never more than one per tap). The whole
	# path is decided here, applied and saved before the show replays it.
	var base = rarity_from_weights(rng.randf(), DRAW_BASE)
	var steps: Array = []
	for i in range(3): steps.append(rng.randf() < TAP_CHANCE)
	var ups = steps.count(true)
	var floor_tier = minimum_rarity()
	# Pity: lift the starting tier so base + taps reaches the guaranteed tier.
	if base+ups < floor_tier: base = floor_tier-ups
	base = mini(base,4)
	var rarity = mini(4,base+ups)
	var lv = level()
	var out = {"rarity":rarity,"id":"box","base":base,"steps":steps}
	match rarity:
		0:
			var n = 30+lv*8
			data.coins += n
			out.merge({"prize":"coins","amount":n,"name":"一袋金幣","description":"叮叮噹噹，%d 金幣！" % n})
		1:
			if rng.randf() < 0.5:
				var n = 90+lv*16
				data.coins += n
				out.merge({"prize":"coins","amount":n,"name":"一大袋金幣","description":"沉甸甸的 %d 金幣！" % n})
			else:
				var n = 40+lv*8
				data.xp += n
				out.merge({"prize":"xp","amount":n,"name":"經驗糖果","description":"小店經驗 +%d" % n})
		2:
			var options = []
			for i in range(catalog.recipes.size()):
				if owns(i) and menu_stars(i) < MAX_MENU_STARS: options.append(i)
			if options.is_empty():
				data.stars += 4
				out.merge({"prize":"gems","amount":4,"name":"一把鑽石","description":"鑽石 +4"})
			else:
				var i: int = options[rng.randi_range(0,options.size()-1)]
				var id = str(recipe(i).id)
				data.menu[id] = int(data.menu[id])+1
				out.merge({"prize":"ticket","recipe":i,"stars":menu_stars(i),"name":"%s 升星券" % recipe(i).name,"description":"「%s」升到 ★%d，售價提高！" % [recipe(i).name,menu_stars(i)]})
		3:
			var options = []
			for i in range(catalog.recipes.size()):
				if not owns(i) and int(recipe(i).get("rarity",0)) < 4: options.append(i)
			if options.is_empty():
				data.stars += 8
				out.merge({"prize":"gems","amount":8,"name":"一把鑽石","description":"鑽石 +8"})
			else:
				var i: int = options[rng.randi_range(0,options.size()-1)]
				data.menu[str(recipe(i).id)] = 1
				out.merge({"prize":"recipe","recipe":i,"stars":1,"name":str(recipe(i).name),"description":"新食譜！%s" % str(recipe(i).get("desc",""))})
			if progress: feat("lucky")
		_:
			var prism = recipe_index("prism")
			if owns(prism):
				data.stars += 20
				out.merge({"prize":"gems","amount":20,"name":"星夜寶石","description":"鑽石 +20"})
			else:
				data.menu["prism"] = 1
				out.merge({"prize":"recipe","recipe":prism,"stars":1,"name":str(recipe(prism).name),"description":"傳說中的蛋糕放上菜單了！"})
			feat("lucky")
	data.draws += 1
	if progress: progress.record("draw")
	data.pity_epic = 0 if rarity >= 2 else data.pity_epic + 1
	data.pity_legend = 0 if rarity >= 3 else data.pity_legend + 1
	data.pity_prism = 0 if rarity >= 4 else data.pity_prism + 1
	data.history.push_front({"id":str(out.get("prize","")),"rarity":rarity,"time":int(Time.get_unix_time_from_system())})
	if data.history.size() > 100: data.history.resize(100)
	save_game()
	return out

# ------------------------------------------------------------ menu shop
## Coins to add a dish to the menu.
func buy_cost(index: int) -> int:
	return int(ceil(float(recipe(index).price)*9.0/10.0))*10

## Coins for the next star (★1 → ★2 ...), or -1 when already ★5.
func star_cost(index: int) -> int:
	var stars = menu_stars(index)
	if stars >= MAX_MENU_STARS: return -1
	return int(ceil(buy_cost(index)*0.6*stars/10.0))*10

## Diamonds for the rarest dishes and for the top two stars.
func buy_gems(index: int) -> int:
	return [0,0,0,3,10][clampi(int(recipe(index).get("rarity",0)),0,4)]

func star_gems(index: int) -> int:
	var stars = menu_stars(index)
	return 0 if stars < 3 or stars >= MAX_MENU_STARS else (stars-2)*2

func buy_recipe(index: int) -> String:
	if index < 0 or index >= catalog.recipes.size(): return "找不到這道料理"
	if owns(index): return "已經在菜單上了"
	if level() < int(recipe(index).get("level",1)): return "小店 Lv.%d 才能購買" % int(recipe(index).get("level",1))
	var cost = buy_cost(index)
	var gems = buy_gems(index)
	if data.coins < cost: return "還差 %d 金幣" % (cost - data.coins)
	if data.stars < gems: return "還差 %d 顆鑽石" % (gems - data.stars)
	data.coins -= cost
	data.stars -= gems
	data.menu[str(recipe(index).id)] = 1
	data.upgrades = int(data.get("upgrades",0))+1
	if progress: progress.record("upgrade")
	return ""

func star_up(index: int) -> String:
	if not owns(index): return "還沒有這道料理"
	var cost = star_cost(index)
	if cost < 0: return "已經是 ★5 了"
	var gems = star_gems(index)
	if data.coins < cost: return "還差 %d 金幣" % (cost - data.coins)
	if data.stars < gems: return "還差 %d 顆鑽石" % (gems - data.stars)
	data.coins -= cost
	data.stars -= gems
	var id = str(recipe(index).id)
	data.menu[id] = int(data.menu[id]) + 1
	data.upgrades = int(data.get("upgrades",0))+1
	if progress: progress.record("upgrade")
	return ""

func claim_daily() -> bool:
	var today = Time.get_date_string_from_system(true)
	if data.day_claimed == today: return false
	data.day_claimed = today
	data.stars += 3
	save_game()
	return true

## Saves now and waits for the disk (closing, going to the background, tests).
func save_game(path: String = "") -> bool:
	if path.is_empty(): path = save_path
	finish_saves()
	data.last_seen = int(Time.get_unix_time_from_system())
	return write_save(JSON.stringify(data),path)

func write_save(text: String, path: String) -> bool:
	var file = FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		save_error = "進度暫時沒有存好，稍後會再試一次"
		return false
	file.store_string(text)
	file.close()
	if FileAccess.file_exists(path):
		DirAccess.copy_absolute(path, path + ".bak")
	var result = DirAccess.rename_absolute(path + ".tmp", path)
	save_error = "" if result == OK else "進度暫時沒有存好，稍後會再試一次"
	return result == OK

## Saves during play without holding up the frame: the game is copied to
## text here and written to disk on a worker thread (writing, backing up and
## renaming the file took several milliseconds, a dropped frame on a phone).
## A save asked for while one is still writing is written right after it.
var _save_task = -1
var _queued_save = ""
func save_soon() -> void:
	data.last_seen = int(Time.get_unix_time_from_system())
	_queued_save = JSON.stringify(data)
	pump_saves()

## Starts the queued save once the previous one is done; main calls it each frame.
func pump_saves() -> void:
	if _queued_save.is_empty(): return
	if _save_task >= 0:
		if not WorkerThreadPool.is_task_completed(_save_task): return
		WorkerThreadPool.wait_for_task_completion(_save_task)
		_save_task = -1
	var text = _queued_save
	_queued_save = ""
	var path = save_path
	_save_task = WorkerThreadPool.add_task(func(): write_save(text,path))

func finish_saves() -> void:
	if _save_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_save_task)
		_save_task = -1
	if not _queued_save.is_empty():
		var text = _queued_save
		_queued_save = ""
		write_save(text,save_path)

func valid_save(value: Variant) -> bool:
	if not value is Dictionary: return false
	for key in ["version","coins","stars","xp","served","stock","job","staff","oven","decor","expansion","orders","guests","collection","history","last_seen","draws","pity_epic","pity_legend","pity_prism"]:
		if not value.has(key): return false
	if value.version != 1: return false
	if not value.staff is bool: return false
	for key in ["sound","haptics","motion","tutorial","shift_claimed"]:
		if value.has(key) and not value[key] is bool: return false
	for key in ["combo","combo_remaining","best_combo","shift_served","quality","lost"]:
		if value.has(key) and (not (value[key] is float or value[key] is int) or value[key] < 0): return false
	for key in ["equipped","day_claimed"]:
		if value.has(key) and not value[key] is String: return false
	if value.has("cargo"):
		if not value.cargo is Array or value.cargo.size() > 3: return false
		for n in value.cargo:
			if not (n is float or n is int) or n < 0 or n >= catalog.recipes.size(): return false
	for key in ["coins","stars","xp","served","oven","decor","expansion","draws","pity_epic","pity_legend","pity_prism","last_seen"]:
		if not (value[key] is float or value[key] is int): return false
		if value[key] < 0 or value[key] > 1e12: return false
	if value.oven > 5 or value.decor > 5 or value.expansion > 5: return false
	if not value.stock is Array or value.stock.size() < 3 or value.stock.size() > catalog.recipes.size(): return false
	for n in value.stock:
		if not (n is float or n is int) or n < 0: return false
	if not value.orders is Array or not value.guests is Array: return false
	if value.orders.size() != 3 + int(value.expansion) or value.guests.size() != value.orders.size(): return false
	for n in value.orders:
		if not (n is float or n is int) or n < 0 or n >= catalog.recipes.size(): return false
	for n in value.guests:
		if not (n is float or n is int) or n < -1 or n > 99: return false
	if value.has("patience"):
		if not value.patience is Array or value.patience.size() != value.orders.size(): return false
		for n in value.patience:
			if not (n is float or n is int) or n < 0 or n > 100: return false
	if not value.collection is Dictionary or not value.job is Dictionary or not value.history is Array: return false
	for key in value.collection:
		if not key is String or not (value.collection[key] is float or value.collection[key] is int) or value.collection[key] < 0: return false
	if not value.job.is_empty():
		for key in ["recipe","remaining","total"]:
			if not value.job.has(key) or not (value.job[key] is float or value.job[key] is int): return false
		if value.job.recipe < 0 or value.job.recipe > 2 or value.job.total <= 0 or value.job.remaining > value.job.total: return false
	return true

func load_game(path: String = "", now: int = -1) -> bool:
	finish_saves()
	if path.is_empty(): path = save_path
	var loaded: Variant = null
	for candidate in [path, path + ".bak"]:
		if FileAccess.file_exists(candidate):
			var parser = JSON.new()
			if parser.parse(FileAccess.get_file_as_string(candidate)) != OK: continue
			var parsed = parser.data
			if valid_save(parsed):
				loaded = parsed
				break
	if loaded == null: return false
	data.merge(loaded, true)
	if not data.cargo is Array: data.cargo = []
	if not data.patience is Array: data.patience = []
	data.patience.resize(data.orders.size())
	for i in range(data.patience.size()):
		if not (data.patience[i] is float or data.patience[i] is int): data.patience[i] = 100.0
	# Older saves may reference guest kinds that have since retired.
	for i in range(data.guests.size()): data.guests[i] = int(data.guests[i]) % catalog.characters.size() if int(data.guests[i]) >= 0 else -1
	for key in ["coins","stars","xp","served","oven","decor","expansion","draws","pity_epic","pity_legend","pity_prism","day","whisk","piping","perfects","cleaned","three_stars","upgrades","minis"]: data[key] = int(data[key])
	# The shop has one employee (faster than the old trio), who joins at the
	# end of the first day: any save past day one has her, day one does not.
	if int(data.day) > 1 or int(data.minis) > 0:
		data.minis = 1
		data.staff = true
	else:
		data.minis = 0
		data.staff = false
	if not data.achievements is Dictionary: data.achievements = {}
	# Saves from before the menu capsule: keep every dish the shop's level had
	# already unlocked, on top of the three starters.
	if not loaded.has("menu") or not data.menu is Dictionary:
		data.menu = starter_menu()
		for r in catalog.recipes:
			if level() >= int(r.get("level",99)) and int(r.get("rarity",0)) < 4: data.menu[str(r.id)] = 1
	for i in range(data.orders.size()):
		if not owns(int(data.orders[i])): data.orders[i] = random_order(int(data.guests[i]))
	if not data.affection is Dictionary: data.affection = {}
	fill_seats()
	while data.stock.size() < catalog.recipes.size(): data.stock.append(0)
	if now < 0: now = int(Time.get_unix_time_from_system())
	var elapsed = clampi(now - int(data.last_seen), 0, 8 * 3600)
	# No idle income: the shop only earns while it is open.
	offline_reward = 0
	if not data.job.is_empty(): tick(float(elapsed))
	if progress: progress.ensure()
	# Persist the claim immediately so relaunching never grants it twice.
	save_game(path)
	return true

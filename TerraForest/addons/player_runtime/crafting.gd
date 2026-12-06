# SPDX-License-Identifier: 0BSD
extends RefCounted
# Starter recipes are game rules, not physical manufacturing ratios.
# Definitions and bounded UI orchestration may be modded; slot work is native.
const RECIPES=[
	{"title":"PX9 Eclipse handgun","costs":[104,10,102,2],"outputs":[9,1]},
	{"title":"PX9 cartridges × 15","costs":[104,2,201,1],"outputs":[228,15]},

	{"title":"Ranger assault rifle","costs":[104,18,102,6],"outputs":[8,1]},
	{"title":"Ranger cartridges × 30","costs":[104,3,201,2],"outputs":[223,30]},
	{"title":"Carbine","costs":[104,12,102,4],"outputs":[7,1]},
	{"title":"Carbine cartridges × 30","costs":[104,2,201,2],"outputs":[221,30]},
	{"title":"Explosive barrel","costs":[104,4,202,3],"outputs":[222,1]},
	{"title":"Brick · 2 stone → 1 brick","costs":[201,2],"outputs":[101,1]},
	{"title":"Concrete · 3 stone → 1 concrete","costs":[201,3],"outputs":[103,1]},
	{"title":"Metal · 2 iron ore → 1 metal","costs":[202,2],"outputs":[104,1]},
	{"title":"Metal · 2 copper ore → 1 metal","costs":[203,2],"outputs":[104,1]},
	{"title":"Woven hood","costs":[204,2],"outputs":[301,1]},
	{"title":"Woven vest","costs":[204,4],"outputs":[302,1]},
	{"title":"Woven footwraps","costs":[204,3],"outputs":[303,1]},
	{"title":"Pickaxe","costs":[201,3,102,2],"outputs":[1,1]},
	{"title":"Hatchet","costs":[201,2,102,2],"outputs":[2,1]},
	{"title":"Repair hammer","costs":[201,2,102,3],"outputs":[3,1]},
	{"title":"Assembly tool","costs":[201,2,102,2],"outputs":[4,1]},
	{"title":"Water bucket · 2 metal","costs":[104,2],"outputs":[401,1]},
	{"title":"Shovel · 2 wood + 2 metal","costs":[102,2,104,2],"outputs":[5,1]},
	{"title":"Wooden torch · 1 wood + 2 plant fibre","costs":[102,1,204,2],"outputs":[6,1]},
	{"title":"Lockpicks · 1 metal → 3 lockpicks","costs":[104,1],"outputs":[213,3]},
	{"title":"Trail hat","costs":[204,3],"outputs":[304,1]},
	{"title":"Trail jerkin","costs":[204,6],"outputs":[305,1]},
	{"title":"Trail boots","costs":[204,5],"outputs":[306,1]},
	{"title":"Recycle metal offcuts · 3 → 1 metal","costs":[224,3],"outputs":[104,1]},
	{"title":"Unravel cloth scraps · 2 → 3 plant fibre","costs":[225,2],"outputs":[204,3]},
	{"title":"Strip copper wire · 2 → 1 copper ore","costs":[226,2],"outputs":[203,1]},
	{"title":"Recycle fasteners · 4 → 1 metal","costs":[227,4],"outputs":[104,1]}
]
static func craft(inventory: RefCounted, recipe: int, batches: int, revision: int, progression:RefCounted=null, survival:RefCounted=null) -> Dictionary:
	if recipe<0 or recipe>=RECIPES.size() or batches<1 or batches>1000: return {"ok":false,"reason":"invalid_recipe_or_quantity"}
	var costs:=PackedInt64Array(RECIPES[recipe].costs)
	var outputs:=PackedInt64Array(RECIPES[recipe].outputs)
	for i in range(1,costs.size(),2): costs[i]*=batches
	for i in range(1,outputs.size(),2): outputs[i]*=batches
	var result:Dictionary=inventory.exchange_items(costs,outputs,revision)
	if result.ok and progression!=null:
		var experience:int=preload("progression_rules.gd").crafting_xp(RECIPES[recipe])*batches
		if survival!=null:experience=survival.scale_experience(experience)
		var earned:Dictionary=progression.award(experience,progression.snapshot().revision)
		result.merge({"experience":int(earned.get("gained",0)),"level":int(earned.get("level",progression.snapshot().level))})
	return result

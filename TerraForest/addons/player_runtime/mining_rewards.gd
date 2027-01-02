# SPDX-License-Identifier: 0BSD
extends RefCounted
# Bounded orchestration only: native terrain counts samples and the native
# inbox validates capacity/receipts. No voxel or world scan runs in script.
var terrain: Node
var hud: Node
var failed:=false
var enabled:=true
const TERRAIN_ITEMS={201:1,202:8,203:9,211:10}
var payment:Dictionary={}
var blast_packets:Array[PackedByteArray]=[]
var blast_tickets:Dictionary={}
var last_reward_ticket:=-1
var last_reward_epoch:=-1
const Context=preload("world_action_context.gd")
var reward_actor:RefCounted
var reward_key:=Vector2i(-1,-1)
func local_actor()->RefCounted:
	if hud==null:return null
	var actor:=Context.new();actor.hud=hud;actor.inventory=hud.inventory;actor.reward_inbox=hud.reward_inbox;actor.progression=hud.progression
	return actor
func attach(world: Node,player_hud: Node) -> bool:
	if terrain!=null or world.edit_admission.is_valid(): return false
	terrain=world;hud=player_hud
	terrain.edit_admission=admit
	terrain.require_published_shutdown=true
	terrain.region_changed.connect(published)
	terrain.edit_resolved.connect(resolved)
	return true
func place(cell:Vector3i,item:int,slot:int,context:RefCounted=null) -> bool:
	if not enabled or failed or not payment.is_empty() or not TERRAIN_ITEMS.has(item) or terrain.pending_edit or not terrain.world_ready:return false
	var actor:RefCounted=local_actor() if context==null else context
	if actor==null or actor.inventory==null or actor.reward_inbox==null:return false
	if context==null:actor.deliver_rewards()
	if not actor.reward_inbox.get_pending().is_empty():return false
	var state:Dictionary=actor.inventory.snapshot()
	if slot<0 or slot>=32 or state.slots[slot].item!=item:return false
	var packet:PackedByteArray=terrain.Codec.command(38,[cell.x,cell.y,cell.z,TERRAIN_ITEMS[item]])
	if not actor.inventory.consume(slot,1,state.revision).ok:return false
	payment={"actor":actor,"packet":packet,"item":item,"epoch":terrain.epoch,"ticket":terrain.edit_ticket+1}
	# Saves and shutdown capture the debit after publication. Rejected or
	# unchanged edits refund through the saved reward inbox.
	var captured:=Time.get_ticks_usec()
	var commands:Array[PackedByteArray]=[packet]
	var members:Array[Dictionary]=[{"actor":actor,"captured_us":captured}]
	if not terrain.edit(packet,Vector3(cell),Vector3(cell),captured,commands,members):
		refund();return false
	if actor.hud!=null and not actor.hud.slots.is_empty():actor.refresh()
	return true
func refund()->void:
	if payment.is_empty():return
	var item:int=payment.item;var actor:RefCounted=payment.actor;payment={}
	if not actor.reward_inbox.accept(PackedInt64Array([item,1]),actor.reward_inbox.get_last_receipt()+1).ok:
		_fail("Terrain placement refund could not be recorded");return
	actor.deliver_rewards()
	if actor.hud!=null and not actor.hud.slots.is_empty():actor.refresh()
func resolved(outcome:Dictionary)->void:
	if outcome.status in ["rejected","unchanged"] and reward_key==Vector2i(outcome.epoch,outcome.ticket):reward_actor=null;reward_key=Vector2i(-1,-1)
	if outcome.status in ["rejected","unchanged"]:blast_tickets.erase(Vector2i(outcome.epoch,outcome.ticket))
	if payment.is_empty() or outcome.epoch!=payment.epoch or outcome.ticket!=payment.ticket:return
	if outcome.status in ["rejected","unchanged"]:
		refund();terrain.message_changed.emit("Terrain already filled or placement unavailable; material returned")
	elif outcome.status=="building":payment={}
func excavate_blast(center:Vector3,radius:float)->bool:
	return excavate_blasts(PackedVector3Array([center]),radius)

# The normal brush transaction accepts up to four strokes. Preserve each
# sphere and its independent water checks, sharing one mesh publication.
func excavate_blasts(centers:PackedVector3Array,radius:float)->bool:
	if terrain==null or failed or terrain.pending_edit or not terrain.world_ready or radius<.5 or radius>8:return false
	if centers.is_empty() or centers.size()>4 or not blast_packets.is_empty():return false
	var low:=centers[0];var high:=low
	for center:Vector3 in centers:
		blast_packets.append(terrain.Codec.brush(center,center,radius,0,false,0))
		low=low.min(center);high=high.max(center)
	var key:=Vector2i(terrain.epoch,terrain.edit_ticket+1)
	blast_tickets[key]=true
	var accepted:bool=terrain.edit(blast_packets[0],low-Vector3.ONE*(radius+5),high+Vector3.ONE*(radius+5),0,blast_packets)
	blast_packets=[]
	if not accepted:blast_tickets.erase(key)
	return accepted
func admit(commands: Array,members:Array[Dictionary]=[]) -> bool:
	if not blast_packets.is_empty() and commands==blast_packets:return not failed

	if not enabled:return true
	if failed: return false
	var actor:RefCounted=members[0].get("actor") if not members.is_empty() else null
	for member:Dictionary in members:
		if member.get("actor")!=actor:return false
	if actor!=null and not actor is Context:return false
	if actor==null:actor=local_actor()
	if actor==null or actor.inventory==null or actor.reward_inbox==null:return false
	actor.deliver_rewards()
	if not actor.reward_inbox.get_pending().is_empty():
		terrain.message_changed.emit("Inventory full; make room before mining again");return false
	for packet: PackedByteArray in commands:
		if commands.size()==1 and not payment.is_empty() and packet==payment.packet:continue
		if packet.size()!=44 or packet.decode_u32(0)!=2 or packet.decode_u32(36)!=0:
			terrain.message_changed.emit("Equip carried soil, stone or ore to fill terrain; grading requires development mode")
			return false
	# A validated group has <=4 commands. Even removing the entire finite
	# 2001*2001*256 lattice four times is below this conservative per-item bound.
	var reserve:=PackedInt64Array([201,4101000000,202,4101000000,203,4101000000,211,4101000000])
	if not actor.reward_inbox.can_accept(reserve,maxi(terrain.density_revision,actor.reward_inbox.get_last_receipt())+1).ok:
		terrain.message_changed.emit("Inventory overflow storage is full; make room before mining")
		return false
	reward_actor=actor;reward_key=Vector2i(terrain.epoch,terrain.edit_ticket+1)
	return true
func published(_bounds: AABB,_revision: int) -> void:
	var outcome: Dictionary=terrain.last_edit_outcome
	var key:=Vector2i(outcome.get("epoch",-1),outcome.get("ticket",-1))
	if blast_tickets.has(key):blast_tickets.erase(key);return
	if not enabled:return
	if failed or outcome.get("status")!="published" or outcome.get("epoch")!=terrain.epoch: return
	if last_reward_epoch==outcome.epoch and last_reward_ticket==outcome.ticket:return
	if reward_key!=key or reward_actor==null:return
	var actor:RefCounted=reward_actor;reward_actor=null;reward_key=Vector2i(-1,-1)
	last_reward_epoch=outcome.epoch;last_reward_ticket=outcome.ticket
	var receipt: int=maxi(outcome.get("revision",0),actor.reward_inbox.get_last_receipt()+1)
	var counts: PackedInt64Array=outcome.get("removed_samples",PackedInt64Array())
	if counts.size()!=16: _fail("Missing native excavation accounting");return
	var items:=PackedInt64Array()
	for entry in [[201,counts[0]+counts[1]],[202,counts[8]],[203,counts[9]],[211,counts[10]]]:
		if entry[1]>0: items.append_array(PackedInt64Array(entry))
	if items.is_empty(): return
	var accepted: Dictionary=actor.reward_inbox.accept(items,receipt)
	if not accepted.ok: _fail("Excavation reward rejected: "+str(accepted.reason));return
	var learned:=0
	for index in range(1,items.size(),2):learned+=mini(items[index],20)
	actor.award_experience(mini(learned,20))
	terrain.changed_since_save=true
	actor.deliver_rewards();actor.refresh()
	terrain.message_changed.emit("Mined resources added to inventory" if actor.reward_inbox.get_pending().is_empty() else "Inventory full; remaining mined resources are saved and will enter automatically when space is available")
func _fail(reason: String) -> void:
	failed=true
	terrain.latest_error=reason
	terrain.backend.disable_snapshot_writes(reason)
	terrain.message_changed.emit(reason+"; previous save protected")

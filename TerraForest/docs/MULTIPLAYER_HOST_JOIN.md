# Hosting and joining a shared world

**Public hosting is experimental and enabled by default in Multiplayer.** Opening
a world alone never hosts it. Pressing **Host this world** with **Public server**
checked lets anyone join. For local or invitation-only play, uncheck it first.
The two-physical-computer acceptance run is still open. See the
[two-computer procedure](COOP_TWO_COMPUTER_VALIDATION.md) and the
[shared-session contract](GAME_SESSION_MILESTONE.md) for exact scope and evidence.

All labels below are the actual on-screen text. Defaults come from
`addons/addon_game_session/session_panel.gd`, `addons/world_runtime/world_session.gd`
and `addons/addon_network_peer/network_peer.gd`.

## What is shared today

- Player movement: each connected player has its own avatar. Walking, sprinting,
  jumping, crouching and looking are authoritative on the host and predicted
  locally on the client.
- Building authoring, only after the host grants the shared domain to that player
  (see [Let a client build](#let-a-client-build-grant-the-building-domain)).
- The client receives the host's public world view into its own session cache;
  personal worlds are never overwritten by received data.

With shared gameplay enabled, use the wheel or number keys to equip an item.
Hold **left click** to dig or gather. A held swing pauses while the guest
installs a terrain change and the host confirms movement again. Release
the button to stop. Right-click with the repair hammer to repair a
damaged block or model. Left-click food or a readable item to use it.
Right-click a carried furnishing to place it, **R** to rotate it and **H** to
switch between the grid and free placement. Right-click carried stone, soil,
ore or supported ground cover to place it. **E** interacts with storage,
collects supplies and operates doors. Carry a lockpick to try a reinforced
door. A broken pick comes from the acting player's inventory.
Reinforcement boards show the current damage stage when you join and
update as the host changes it. **F** toggles your headlamp. Others see a
shadowless beam following your aim up close. Your own lamp keeps its shadows.
See the [input checks and limits](../issues/coop-item-input/README.md) for
what has been verified.

Two distinct clicks during one swing can dig twice. The second click
waits for the first contact and movement confirmation, up to six
seconds from the first request. Changing tools, opening a menu, moving
away, leaving play or turning away cancels a delayed click.
Holding the button still stops on release.

The host logs `session.host_capture` if a water snapshot waits a second
or more. It records work on local water, active fills, settling regions
and mesh publication. For a pause without a new view, compare
`session.host_input_gap` with `session.guest_input_gap` in the guest log.
These record gaps of at least half a second on the next accepted input
or local movement step. The host counts simulation ticks during the gap.
The guest counts refused steps and records the age of the last snapshot.

If movement and tools both stop after digging, the rotating game log records
`session.host_view` on the host. A wait of five seconds shows the stage,
world revision, transfer progress and elapsed time. The `input` event means
the host received player input for the confirmed revision. One byte left
in flight can mean the guest has received the edit and is applying it.

With both games updated, look for `session.peer_view` on the host next to
the player's `session.chat` report. The guest sends its waiting stage and
progress after five seconds. For example, `terrain_pages` means the guest
needs terrain data, `terrain_collision` means nearby collision is still
loading, and `water_publish` means an urgent water update is pending.
`model_render` means the changed model is still being published for drawing.
`model_collision` means the affected area near the guest still needs
physical collision. Older guests reported both as `model`. A door can
precede a dig in the update queue, so check the last change before the
first missing terrain edit.
Match the player ID and view number. The guest also records
`session.guest_view` locally. A disconnected guest may leave only the host's
own observation.

### Driving, zombies and item actions on a listen server

The host and joining players use the gameplay toolbelt, including when the
host started in the offline editor. Admin access is needed to grant items
or spawn a free vehicle. Any player can drive an available vehicle.

Nearby players receive the sound and debris for successful mining and
block hits. Damage numbers stay with the player using the tool.
When placing blocks, the shape and outline should remain visible while
you aim at a valid surface.

- Walk within 3.5 metres of a stopped vehicle. Press **E** to drive if
  the driver's seat is free. Steer with **A/D** and use **W/S** to move.
  The Ranger supports **Space** to brake and **Shift** to boost.
- Hold **E** for the vehicle wheel. Choose **2** by an empty, stopped
  Ranger to put it in your own inventory. Equip it and right-click on clear,
  level ground to place it again. The host checks reach, occupancy, space
  and inventory changes. Wear follows the item. Other vehicle packs without
  an inventory item stay in the world. At the trader's car only the booking
  player can use the cancellation option while waiting to board.
- A second player can press **E** to ride as a passenger in the Ranger
  or the optional rowboat. Both players get a chase camera. Seated models
  wear each player’s equipped clothing, including empty slots. Only the
  driver steers. Anyone can ride, including players outside the party.
  Stop near clear ground and press **E** to get out. If the driver exits
  or disconnects, the vehicle parks and the passenger stays aboard.
  Exit and re-enter to take the empty driver's seat. If the passenger
  disconnects, the driver can continue. Use matching builds for both players.
- Zombies use the host's navigation, senses and attack checks. A nearby player
  on foot can draw their attention. The host reports hits to the affected
  player. Health and defeats follow the player's saved profile. At zero
  health the host stops movement and actions. After two seconds it looks
  for clear, supported ground near the saved spawn and retries if the area
  is still loading or occupied. The player keeps their inventory.
- To search a fallen zombie, look at its torso from within three metres
  and press **E**. The host checks reach and line of sight. Two players
  can search together. If both take the same stack, only the first
  transfer succeeds. Moving away closes the window. An aimed search
  takes priority over entering a nearby vehicle.
- **R** starts the selected item's reload animation. The host checks the
  original belt slot and inventory revision when it finishes. Each player's
  loaded count and reserve belong to their own profile.
  Nearby players see reloads and interruptions and hear confirmed shots
  from the player's position.
- Right-click with the barrel selected to place it. **H** switches between
  grid and free placement. The host checks the surface and available space
  before spending the item and publishing the model.

- Host and guests can use the equipped item's primary action against
  zombies. The host resolves impacts, barrel effects and damage to players
  on foot. Each player gets their own ammo counts and hit feedback.
- **M** opens and closes the map. Developer travel requires server
  admin access. With a bucket equipped, left-click to fill or right-click to
  pour. If the surface is preparing, wait for the update and try again.
- Press **E** at the trader to buy and sell. Players share the merchant's
  stock and purse. An outdated offer requires another attempt. The host
  checks the acting player's distance, sight line and inventory.
- The trading counter also lists connected towns and fares. Choose
  **Reserve ride**, follow the trader and press **E** beside the car
  within two minutes. One rider can book at a time. Boarding charges the
  rider. Press **E** at the destination to get out, or press it once
  during travel to request a stop and again once stopped to leave early.
  The trader drives home. A cancelled ride attempts to refund the fare
  to the rider’s pack. Leave room for the coins.
- In a world with the introductory coal-mine expedition, speak with the trader,
  choose **Quests** and accept the supplies. Travel to the map marker, clear
  the mine together and return to collect each eligible player's reward.
  Outside a party, each player accepts and claims their own quest.
- Once the expedition is active or reserved by your party, choose
  **Coal mine · free return ride** under **Quests**. A connected road and
  a clear pickup are required. Follow the trader and press **E** by the car.
  Only the booking player rides. The trader waits while you explore the mine.
  Board again for the return. You can stop and resume either leg with **E**.
  Disconnecting sends the car home. Booking leaves supplies and shared
  activation at the gold question mark unchanged.
- After the introduction, or immediately in worlds without one, select a job
  under **Quests**. Outside a party, a job starts when the trader accepts it.
  Follow the marker, clear the remaining residents and return for coins and
  XP. You can abandon an unfinished location job at the trader. Choose a
  previous job to repeat it. The host needs a saved original for a reset.
  If the original is still loading, select it again in a moment. Move
  everyone outside the location and finish any other active run there.
  A reset restores the original residents and removes their old remains.
  Ordinary repeats leave player builds, stored items and terrain edits intact.
- For a **full reset**, the host or a server admin must explicitly select
  **Full reset at ?** under **Quests** before reserving a location with a
  saved original. At the gold **?**, press **E** to start. Any member of
  a party with this reservation can start it while the author is still
  present and authorized. Cancel at the trader to change your mind.
  **Starting replaces buildings, storage contents, terrain, water and
  vegetation inside the site.** Move valuables and vehicles out first.
  End trips and wait for joining players and pending edits to finish.
  The host pauses play for a checkpoint, restores the site, then saves
  the new quest. Wait for confirmation before entering. If preparation
  fails, follow the server notice before retrying.

## Blackridge on an existing island

1. Before hosting, select your save in **My worlds**. A number on **Manage
   world** counts available updates, including those you previously unchecked.
   Open it to review available changes. You can update Blackridge during
   a quest. Earned rewards and completed objectives carry over.
2. Review the world name and check the changes you want. New choices start
   checked unless marked otherwise. The browser remembers changes for this
   world on this computer, even if you cancel. Cancel never updates the save.
   **Blackridge · Last Shift** adds the lower workings to the original mine
   with 13 residents, five chests and a matching baseline. **Blackridge road
   stop** is a separate choice where a return ride is possible. You can apply
   either update alone or select both. The [town supplies](GAMEPLAY_EXPANSION.md#loose-food-and-reading-material-2026-12-15)
   choice stocks eligible furniture and empty chests.
3. Choose **Update & play** to open that world solo. The game checks the
   selected save and creates a checkpoint. **Last Shift rebuilds the mine
   within the displayed bounds.** It can replace local digs, buildings,
   added storage and its contents. The five original chests keep their
   current contents. A player on foot inside returns to the approach.
   A separate repeatable quest reset still requires a clear site.
   Look for **Updated Blackridge · Last Shift** when loading ends. If
   the game cannot apply all selected changes, it reports **World update
   failed** in My worlds. It does not launch a partially updated session.
4. Host the updated world. Use matching builds. Invite your friend before
   reserving the expedition. Select **Coal mine · free return ride** to
   book the car. Only the booking player rides. The other player can follow
   the gold **?** directly. On Island 1703 the road stop is about 228 m
   from the mine marker. Return to the car there and press **E** to go home.
5. Any party member can press **E** at the gold **?** to start the expedition.
   Each first-time participant needs room for supplies.
6. The surface map and entrance stay the same. On Island 1703, head north
   from the entrance to the first cross track near E701 S537, turn right
   and look north near E711 S537. Cross the broken deck through the weigh house or
   take the dry slope beside it. Both lead back to the rails. The lower
   passage curves behind the station. Opening the bell door wakes nearby
   sleepers and leads uphill. Clear all 16 and each collect a reward.

## Parties and shared quests

1. Open **Tab > Players**, select a player and choose **Invite to party**.
   The invitation creates a party if needed. The other player accepts or
   declines there or uses **Y** to accept and **N** to decline during play.
   Typing in chat leaves the invitation alone. The inviter sees the answer.
   The leader can invite and remove members.
2. Any member can reserve one job for everyone at **Trader > Quests**.
   Finish existing personal quests and claim outstanding rewards first.
   The party sees one gold **?**. The leader or the member who took the job
   can cancel the reservation at the trader.
3. Go to the **?** and aim at it. **Any member can press E** to start the
   encounter for the party. First-time expedition supplies arrive at this
   point. If a pack is full, the group sees whose pack needs space. Make
   room and retry the same reservation. Nobody starts or
   receives supplies until the whole group is ready.
4. The HUD tracks remaining targets even while you navigate elsewhere.
   Clear the site together. Each eligible member present in the party at
   activation can claim coins and XP once per run at the trader. The first
   visit supplies and introductory reward are one-time. Players who already
   finished the introduction can help. Joining after activation grants
   no retroactive reward.

During play the **Party** panel shows each teammate's name, health bar,
HP and straight-line distance. Match their numbered color badge to the
compass or press **M** to see names on the map. Arrows at the edges point
toward teammates outside the view. The host shares these readings only
with the party, even beyond visible player range. After three seconds
without an update, readings become dashes and teammate badges disappear until
fresh data arrives.

Open **M** and right-click the map. Enter an optional name and pick an
icon from Flag, Home, Camp, Water, Tree, Danger or Star. Choose **Place
party marker and navigate** to share it. A blank name uses the marker
number. Names fit up to 24 characters and 48 UTF-8 bytes. Right-click a
marker you own and choose **Save changes** after editing its name or icon.

Everyone in the party sees the same name and icon in your color on the
map and compass, including members who join later. Map labels also show
the owner. Click an icon or label to navigate to it. Clicking an edge
icon centers the map on its location. When the compass gets crowded,
nearby markers group together and the selected name takes priority.

Only the owner can edit or remove a marker. Leaving stops sharing your
markers and clears the others' markers from your view. Your personal
markers stay in your own list. Editing a marker placed before joining
keeps it private.

Reconnect to the same running server with your saved world profile to
rejoin your party automatically. If the leader disconnects, another member
takes over. If everyone disconnects, the first person back leads. Pending
reservations stay with the party. Activated quests stay with each profile.
You receive current teammates' markers, without earlier chat. Saved admin rights are separate from membership.
Movement-only sessions require the original retained player to reconnect.

Use **Leave party** to leave permanently. Leaving deliberately or being
removed requires a new invitation. The last member leaving deliberately
disbands the party. Stopping the server clears party membership and pending
reservations. Use matching builds on all machines.

These features target player-hosted worlds. Multiplayer trader rides cover
paid town routes and free expedition round trips. Two-computer playtesting
and live water and blast comparisons are pending.

See the [co-op gameplay milestone](COOP_GAMEPLAY_MILESTONE.md) for the current
inventory, action and streaming limits. Discovery does not change domain permissions.

## Names, chat and server admins

Set **Username** on the **Servers** tab or in **Esc > Multiplayer** before
joining or hosting. Press Enter or leave the field to save the preference on
this computer. Use up to 22 characters. The host resolves duplicate names.
Other players see your name above your avatar within 38 metres. **Tab > Players**
lists everyone connected, including IDs, the owner and current admins.

Press **T** to chat. **Server** reaches everyone connected. After joining
a party, click **Party** or press **Tab** while typing to switch channels.
Each channel keeps its own draft and up to 64 messages. A dot marks activity
in the other channel. A popup shows which channel received a message.
Incoming messages leave your chosen send channel unchanged.

Movement keys type into the message field while chat is open. Press **Enter**
to send and return to play, or **Esc** to cancel. The conversation stays
visible for five seconds. New messages and join or leave notices extend
that time. Scroll up to hold your reading position while sending or receiving
messages. Scroll to the bottom to follow replies.

The server routes **Party** messages only to current members. Invitations
and admin access alone grant no access. The host processes messages for
delivery, so party chat has no end-to-end encryption. Party text stays
out of the public chat log. Leaving a party clears your party history and
draft. New arrivals get no earlier messages. Disconnecting clears both channels.
The community hub and public server directory have separate message channels.

The host records accepted **Server** messages and **F1** `say` in
the usual rotating game logs. Keep private details out of public chat.
Each `session.chat` entry includes the displayed name, message, UTC time,
world revision and the game process clock. Private notices, other console
commands and rejected messages stay out of these entries.

On the Windows host, run the following from the TerraForest folder to read
one player's recent reports. Use the displayed name, including any suffix.

```powershell
python -B tools/read_server_chat.py --player "Fern Leaf"
```

Omit `--player` for the latest 100 public messages. Use `--limit 20` for a
shorter list or `--log <path>` for one log. The reader searches
`%APPDATA%\Godot\app_userdata\TerraForest\logs\godot*.log`. Older messages
expire as game logs rotate. Match the process ID and elapsed milliseconds
to nearby `PLAYER_ACTION` events when investigating a report.

Press **F1** during play to slide the console down over the top quarter of
the screen. Click **help** with an empty command line to browse commands.
Type a command and press **Enter** to run it. **F1**, **Esc** or **Close**
returns control to the game. **Shift + F1** toggles the developer tool panel.

| Command | Effect |
| --- | --- |
| `players` | Show connected names, roles and IDs. |
| `say Good morning` | Send a message to this server. |
| `announce Save your work` | Send a server announcement as host or admin. |
| `clear` | Clear this console's output. |
| `admin add me` | Give yourself developer access as the listen host. |
| `admin add #1001` | Give the connected player with ID 1001 developer access. |
| `admin remove Fern Leaf` | Revoke access by exact display name. IDs and `me` work here too. |

Only the person hosting the game can change admins. Use the ID from `players`
when names look similar. Saved servers remember grants and revocations by
world and confirmed player profile in the host’s `user://server_admins/`.
Temporary worlds keep roles for the session. The owner starts with developer
access off on a new server and can grant or revoke it at any time.

**Tab > Players** shows round-trip time to the host. Good requires under
100 ms with under 30 ms variation. Fair requires under 200 ms with under
60 ms variation. Higher readings are Poor. A local host has no network hop.
Server autosave notices report scheduling, start and result. The host can
delay a scheduled save while the world is busy.
The host verifies each grant and spawn request against the requesting player.
Inventory changes and saved world objects can outlast the permission.

Admins can open **Tab > Dev Bag** for items and furniture, **Dev Shapes** for
block materials and shapes, and **Dev Spawner** for nearby vehicles and
zombies. The host can publish up to 18
distinct developer spawn positions per session. The usual active zombie and
fleet limits also apply.

Admins can press **F2** or choose **Esc > Destinations** to track a place
or travel there. On the map, hold **Ctrl** and click a point. Travel moves
only the requesting admin. Exit vehicles first. The host checks the role,
loads the destination and looks for dry, unoccupied ground. A request expires
after 15 seconds. Removing admin access cancels pending travel.

**Esc > Developer** also provides diagnostics (**F3**), biome travel (**F4**),
LOD colors (**F6**), grass texture (**F7**), debug light (**F8**) and terrain
visualization (**F10**). Display settings are local. Solo free authoring,
flight and save or reload shortcuts stay disabled during multiplayer.

## Checking a playtest

The **Core build** column in Servers compares short library and gameplay
script fingerprints. A library mismatch prevents starting an incompatible
join. A script warning can include local checkout differences. **Unknown**
can appear for older hosts, packaged scripts or while the checks finish.
The host still checks providers, content and world compatibility at join.
If the files differ, close both games, fetch in GitHub Desktop, confirm the
same revision with `Multiplayer.cmd --check` and use `Multiplayer.cmd` on
both PCs. A running host needs to restart to load changed files.

Open **F1** and type a command without a slash.

| Command | What it shows |
| --- | --- |
| `version` | Local library and script fingerprints and the host comparison when available |
| `net` | Round-trip time, variation and reliable packet loss on the active connection |
| `sync` | Current world view and outstanding updates or confirmations |
| `pending` | Outstanding gameplay requests and recent actions |
| `perf` | FPS and gaps between session updates since joining |
| `report froze digging near the lake` | Saves a private note with location, selected item, sync and timing details and queues it for the host |

Reports are visible in local and host logs. They do not appear in chat.
Avoid putting private information in a report. A queued note can be lost
on disconnect. On the host, run `python tools/read_server_chat.py --reports`
from the TerraForest folder. Add `--player Clyoan` to filter by name.
Use the command without `--reports` for ordinary public chat. After a stall
of at least half a second, the session logs a gap when processing resumes.
Search the game logs for `session.frame_gap` and `session.peer_frame_gap`.
These events are rate limited. A gap alone does not establish a network cause.

## Before you start (both computers)

1. Use the same game build on both machines: this Windows project/export
   (Godot 4.7.x, Windows x86-64, single precision). Mixed builds may be refused
   during admission.
2. Confirm the shared-session packages are active. If **Esc > Multiplayer** reports
   `No game session addon is active. Enable it from Addons.`, enable the shared game
   session and network peer packages in **Esc > Addons**. The **Multiplayer** page
   appears in **Esc** once the session addon is active.
3. For a LAN invitation, put both computers on the same local network. Find the
   host's address with
   `ipconfig` (the "IPv4 Address", for example `192.168.1.20`) or in Windows
   Settings under **Network & internet**.
4. The default transport is ENet over **UDP port 29871**. Keep the same port on
   both sides, or choose another port in the range 1024–65535 on both sides.

### Playing from a Windows checkout with local edits

The regular launcher opens local files and can rebuild libraries. Two
computers at the same commit can therefore run different code. If a
development PC has local changes, close its game normally and open
[Multiplayer.cmd](../Multiplayer.cmd) on that PC. Leave the console open
while playing. A clean guest can use the regular game at the same revision.

Double-clicking the launcher works with GitHub Desktop's bundled Git even
when Windows cannot find Git by name. To check the same launch path without
opening a world, run `.\Multiplayer.cmd --check` from this folder. It
prints the Git path, selected commit and receipts for the build and local
server browser checks. The launcher retries preparation once at the same
commit if it detects a concurrent edit.

The [optional launcher](../tools/play_pushed.py) uses the locally recorded
`origin/master`. It never fetches, pushes, switches branches or rebuilds.
Check the revision printed in the console. The in-game Git stamp can say
`UNKNOWN` because the temporary game directory has no Git checkout.
Use the normal launcher once to prepare the Windows engine and imports
if needed. This mode shares imported assets and unchanged folders, so
finish asset changes first and avoid editing shared files during play.
It preserves the usual profile and saves. Host the world again and
refresh Servers on the guest to select the new listing.

## Host a world

1. Start the normal launcher (`Worlds.cmd` or the exported `TerraForest.exe`) and
   open or create a world from the world browser. Wait until the world is fully
   playable (loading cover gone). Hosting uses a verified checkpoint, so the host
   world is saved as part of starting the session.
2. In game press **Esc**, choose **Multiplayer**.
3. Set these fields before pressing Host:
   - **Public server** listens on all IPv4 interfaces. Choose a server name
     or leave it blank to use your community nickname. Forge receives the name,
     public IPv4, UDP port, occupied slots, capacity and a temporary listing ID.
     Anyone can see these details and request a new player.
   - **Automatically forward the UDP port with UPnP** is optional for public
     hosts. Both checkboxes start on and remember your choices. Leave before
     changing a running host's settings.
   - For an **invitation-only** session, uncheck **Public server**. The server
     address now controls the bind. Use `127.0.0.1` for this computer only or
     `0.0.0.0` to listen across interfaces. Private hosts skip Forge discovery,
     external address lookup and UPnP.
   - **Port** — `29871` (default), or another agreed port.
   - **Prepared player slots (including listen host)** — 1–8, default 3. Set it
     to host plus expected clients before hosting; changing it later requires
     **Leave session** and hosting again.
4. Press **Host this world**. Success shows `Hosting verified world` and the
   status line becomes `hosting · player 1 · N peers`.
   - `World checkpoint did not complete` means the checkpoint save did not finish
     within 30 seconds. Wait for the world to settle, save with **F5**, and press
     **Host this world** again.
5. Public hosts can stop here. Check the listing status and have players open
   **Servers**. For a private join, press **Create player invitation** once per client. Keep
   **Retained principal to reconnect (0 creates a player)** at `0` for a new
   player. The panel reports
   `Principal <n> · entity <n> · generation <n> · invite <seconds>` and puts the
   token in the **Invitation** field, whose placeholder is
   `One-use host invitation`.
6. Send the client three values privately: the host's LAN IPv4 address, the port,
   and the invitation token (a 64-character hexadecimal string).
   - The invitation is single-use and expires after 5 minutes (300 seconds), or
     when the unused connection is cancelled. An expired or used token cannot be
     reused; create a new invitation.

### Public listing and reachability

The host sends a heartbeat every 10 seconds to a dedicated Forge room, separate
from chat. The list refreshes when a player opens **Servers**. A host withdraws on
Leave. Lost hosts expire after 30 seconds without an update. Occupied slots include
the host, pending invitations, joining players and retained players. A listing
never includes a private invitation or a save path.

The directory helps players find the host. Game traffic goes directly to its UDP
port. **Listed** means the announcement was sent. It does not confirm that an
outside player can reach the game.

- [Godot UPnP](https://docs.godotengine.org/en/stable/classes/class_upnp.html)
  runs on a worker and requests a five-minute UDP lease on the selected port.
  The host renews it after three minutes and requests removal on Leave. Routers
  requiring a permanent mapping need manual forwarding.
- If UPnP is off or returns no usable public IPv4, the public host asks
  [ipify](https://www.ipify.org/) for its IPv4 over HTTPS. If no address is
  available the host retries. Direct invitations remain available on the LAN.
- **Manual UDP forwarding required** means the game could not confirm an
  automatic mapping. A directly reachable host or one with an existing forward
  needs no additional mapping. Carrier-grade NAT, multiple routers and firewall
  rules can prevent connections. There is no relay. On the host's own LAN,
  use a private invitation and LAN address if the public address fails.

### Allow the host through Windows Firewall

The first time the host listens, Windows may ask for network access. Allow the
game executable (`godot.exe` if you run from the editor, or `TerraForest.exe`) on
**Private networks**. If the prompt was dismissed, allow it explicitly:

- Windows Security → **Firewall & network protection** → **Allow an app through
  firewall** → **Change settings** → allow the game executable for **Private**.
- Or add an inbound UDP rule for the chosen port, for example (elevated Command
  Prompt, default port):

  ```text
  netsh advfirewall firewall add rule name="TerraForest host" dir=in action=allow protocol=UDP localport=29871 profile=private
  ```

A client that never progresses past `Connecting…` is most often a blocked
firewall, a wrong address/port, a used/expired invitation, or a full slot list.

## Join a public server

Select **Servers** beside **My worlds** and **Create world**, choose a row, then
press **Join server** or double-click it. The game asks that host for a new
player, checks compatibility and opens the same world download and progress
dialog used for invitations. Choose **Cancel** to stop. Use **Refresh** to
request current listings. Full servers remain visible. Names and endpoints
are host-provided. Only join hosts you trust.

## Join a shared world by invitation

1. Start the game. It opens the world browser. Do **not** open a local world;
   joining happens from the browser.
2. Open **Servers** and click **Join a world** beside **Refresh**. The
   **Join a shared world** dialog opens.
3. Enter:
   - **Server address** — the host's numeric IPv4 address (for example
     `192.168.1.20`). Host names are not accepted.
   - **Port** — the host's port (default `29871`).
   - **Invitation** — the 64-character token the host created for you. The field
     hides its text.
4. Press **Join**. Status messages appear in order:
   - `Connecting to host…`
   - `Preparing the host's world…` (the host's public world view is downloaded
     into your own session cache)
   - `Joining shared play…`
5. Wait for the world view and collision to become ready. Your own worlds are not
   modified. If you cancel, the dialog returns you to the browser and the
   downloaded session cache is discarded.
6. Invalid input is rejected with `Enter a server address, port and valid
   invitation`. Check that the address is a numeric IP, the port is 1024–65535 and
   the token has exactly 64 hexadecimal characters.

The received world view lives in its own session cache. You can use this dialog
for direct invitations from public hosts too.

## Reconnect a dropped client

After an unexpected disconnect the world browser tears down the old
connection and retries after **1, 2 and 4 seconds**. **Cancel** stops
the countdown. **Leave session** never schedules a return.

The host retains a disconnected player's body for **10 seconds**. A
private invitation issued during play can reclaim that body once. It
stays in memory. A listed client can also retry using the public listing.
After a long outage, use the browser to join again. For a private server,
ask the host for a new invitation. To reconnect manually within the window

1. On the host, press **Esc > Multiplayer**, set **Retained principal to reconnect**
   to the client's principal (from the invitation message, for example `1001`),
   and press **Create player invitation**.
2. Send the new token to the client immediately; it is valid for 10 seconds.
3. The client joins exactly as above with the same address, port and that token.

If the host reports `Retained player lease unavailable`, the 10-second window has
already expired. Leave the field at `0` and create a normal new-player invitation.

## Let a client build (grant the building domain)

Receiving the world view grants read-only visibility. Editing needs an explicit
host grant after the client is connected:

1. On the host, press **Esc > Multiplayer**.
2. In **Optional shared domain**, select the shared building domain.
3. Set **Admitted principal for domain access** to the client's principal.
4. Leave **Saved domain role to resume (0 grants a new role)** at `0` to grant a
   new role, then press **Grant domain access**. The panel shows
   `Negotiating scoped domain access…`.
5. `Active player and installed domain required` means the client is not admitted
   yet — wait until its avatar is active, then grant. If the client lacks the
   domain package, the host reports `Client needs the matching installed domain`.

## Leave

- **Esc > Multiplayer > Leave session** on the host ends the session for everyone.
- A client leaving (or choosing **Leave session**) returns to its own personal
  world through the normal reload. Received state never becomes part of it.
- `Wait for the current publication to finish` means a save/publication is still
  draining. Press **Leave session** again after it completes.

## Troubleshooting

### Host messages

| Message | Meaning and action |
| --- | --- |
| `Hosting verified world` | Session started; status shows `hosting · player 1 · N peers`. |
| `World checkpoint did not complete` | Checkpoint save did not finish in 30 s. Let the world settle, save with **F5**, retry. |
| `Finish world preparation and edits first` | The world is still loading or publishing an edit. Wait, then host. |
| `Listening socket could not start` | Bind address or port unusable, or the port is already in use. Use `0.0.0.0`, another port, or close the other host. |
| `Close the existing transport owner before starting a game session` | A session transport is already open. **Leave session** first. |
| `Prepared world supports at most N player slots` | Lower **Prepared player slots** below the value shown. |
| `Transport invitation refused` | No free slot/capacity for another invitation, or hosting is not active. Raise slots before hosting, or wait for unused invitations to expire. |
| `Prepared player slots are full` | Every slot is used by connected, retained or invited players. |
| `Retained player lease unavailable` | Reconnect principal is outside the 10-second retention window. Use `0` for a new player. |
| `Hosting authority required` | Invitations can only be created while hosting. |

### Client messages

| Message | Meaning and action |
| --- | --- |
| `Enter a server address, port and valid invitation` | Numeric IPv4, port 1024–65535 and a 64-character hexadecimal token are required. |
| `A world transition is already active` | Another world open/join is still running. Wait or cancel it. |
| Stuck at `Connecting to host…` | Verify that the host is still hosting. Refresh a stale listing or check the address and invitation. Check the [join log](#tracing-a-failed-join) before changing any network settings. |
| `Game libraries differ` | Both computers need the same native libraries. Use the same build on both, including local changes, and restart both games. |
| `Join failed during world download` | The guest reached the host. Read the next line for the transfer or connection error. A retry can reuse verified files. |
| `Public world preparation slots are full` | The host is already preparing two world downloads. Wait for one to finish and retry. |
| `World checkpoint preparation timed out` | The host could not pin its snapshot within its deadline. Retry once the host world has settled. |
| `Host world could not be opened` / `Host world restoration failed: …` / `Host world collision preparation timed out` | Transferred world or collision preparation failed. Retry; check free disk space and matching builds. |
| `Required local source absent` | A required replication source/addon is missing or incompatible on one side. Align the installed packages. |
| `World admission timed out` | Admission did not complete in time; create a fresh invitation and retry. |

### Tracing a failed join

The dialog keeps the failure and the phase visible while the game releases
the connection. Join becomes available again after cleanup. For a listed
server it retries the same listing. After a host restart, use Cancel and
Refresh to select the new listing.

On Windows the rotating log is
`%APPDATA%\Godot\app_userdata\TerraForest\logs\godot.log`. Use the host
log first. Look for `session.host_join` and group the events by `principal`
within that hosting session. The matching client event is
`session.join_accepted`. Neither event includes an address or invitation.

| Last host phase | What the host observed |
| --- | --- |
| `checkpoint`, `source`, `context` | The guest reached the game. The host started preparing a snapshot or queued its description. |
| `offered` | The host queued the offer and awaits the guest's receiver. |
| `downloading` | The guest acknowledged the offer. Progress samples include bytes prepared, reply bytes and outstanding bytes. Prepared bytes alone cannot confirm delivery. |
| `cached`, `mounted`, `catching_up` | The guest verified its cache, mounted the world or entered synchronization. |
| `active` | The host admitted the player. |

A `closed` event preserves the last phase and elapsed time. A reason beginning
with `client_reported_` is the guest's account. Compatible clients send a
fixed reason code over the existing connection when possible. A lost
connection or older build can leave only `transport_closed`. The client log
has `session.join_failed` for session errors and `session.join_ended` for
browser cleanup. A timed-out join can have several causes. Keep the first
error and compare the two timelines before assigning one.

The optional early library comparison reuses the launch hashes. With
incomplete evidence the usual checks still run. A matching early comparison
does not guarantee matching scripts, content or world data.

## Limits

- Public discovery is anonymous. Forge carries the listing over WSS. There is
  no account verification or encrypted gameplay guarantee. Public hosts accept
  unknown players and share the session's public world data.
- Capacity above the small listen-host profile, sustained performance, dense
  worlds and world streaming remain unqualified.
- Two-computer validation of this exact flow has not run yet. Source/process-level
  session checks do not replace that hardware gate.

## Related documents

- [Shared game session and player replication](GAME_SESSION_MILESTONE.md)
- [Two-computer acceptance procedure](COOP_TWO_COMPUTER_VALIDATION.md)
- [Player UI guide](PLAYER_UI.md)
- [Shared game session addon](../addons/addon_game_session/README.md)

## Local two-instance test (2026-12-11)

Start the host using the existing **TerraForest.lnk through Steam**. Open a world,
then **Esc > Multiplayer**, uncheck **Public server**, and press **Host this world**
using `127.0.0.1` and port `29871`.
Create an invitation and choose **Open local test client** in the same panel.
In the second window, choose **Servers > Join a world**, enter the
same address/port and paste the invitation. Do not open a local saved world.

Joining shows phases, elapsed time and existing received/verified byte counters.
The dialog closes on actual admission. Cancel/X only cancels an unfinished join;
use **Leave session** to leave after admission. Progress updates stop at admission.

The explicit local-client action reuses
`%LOCALAPPDATA%/TerraForest/LocalMultiplayer/Client` as its own APPDATA root.
The host environment is restored immediately, including a failed launch. It
uses the same executable/project or pack, starts windowed, and opens no saved
world automatically. An owned running client is not launched twice; its profile
has an exclusive native lease. This reuses one normal user profile and the
existing session-cache/log lifecycle; it makes no source copy, export, capture
or generated world. The profile persists for reuse and is not automatically
deleted. Local testing does not qualify internet or two-computer acceptance.

# Outbreak Survival

Created by M. Sabbour.

Derelict humanoid robots woke up in the evacuated towns. They shamble like the dead. The game has two modes: **Campaign** and **Endless Run**.

## Campaign

The campaign is an endless run of generated missions. Each mission has a day and a night:

1. **Briefing:** a card shows the mission number, the objective, the location and the threat. Select **Start mission** or press Enter.
2. **Day:** complete the objective in a new district. Loot the buildings. Build defenses.
3. **Night:** defend a site in the district. Robots come from two to four directions. Every third night, a boss robot comes.
4. **Debrief:** a card shows the rewards. Then the next briefing shows.

The run ends when your health or the defense site reaches zero. The end screen shows the missions you survived, your score and the difficulty. Each mission is harder than the one before. The difficulty setting scales on top of this.

### Districts

Each mission builds a new district from a seed. The district is a grid of streets, about 130 m across, with a fence and a tree line around it.

- **Buildings:** clinic, hospital, garage, warehouse, outpost, checkpoint, substation, radio tower, apartments and safe house. Each district has a different mix in different places.
- **Loot:** cases inside the buildings. The loot matches the building: med kits in clinics and hospitals, boards, batteries and scrap in garages and warehouses, cells and grenades at outposts and checkpoints. Press E (or tap Take) next to a case.
- **Lurkers:** dormant robots wait in dark rooms. When one detects you, its optics flicker on and it lunges.
- **Cover:** jersey barriers, sandbags, wrecked cars and crates on the streets. Some districts have a shallow drainage channel with a plank crossing.

### Mission objectives

| Objective | What to do |
|---|---|
| Restore power | Go to the substation. Press E at the panel. Stay in the zone until the power comes back. Robots attack you. |
| Rescue a survivor | Find the survivor in the marked building. Press E to free them. Lead them to the safe house. If the survivor goes down, stand next to them and press E to revive them. |
| Retrieve a supply cache | Take the cache from the warehouse. Carry it to the outpost. |
| Repair and defend the beacon | Press E at the beacon in the plaza. Stay next to it until it is repaired. Then defend it for 35 s. |
| Call the evacuation | Go to the radio tower. Press E at the console. Stay in the zone until the call is done. |
| Destroy the screamer nest | Shoot the green core of the nest, or use grenades. The nest makes screamers until it is destroyed. |
| Boss hunt | Find the boss robot and destroy it. |

When you complete the objective, the day clock goes down to about 70 s. Go to the defense site and get ready. If the day ends first, the objective fails, and the night starts. A failed objective gives fewer rewards.

### Night defense

The defense site is the substation, the safe house, the outpost, the radio tower or the beacon. It has:

- **Site barricade:** the SITE meter. Robots that reach it damage it. Press E at it with a board to repair it.
- **Floodlights:** press E at the generator with a battery. The lights stay on in a blackout, and robots near the site show on the minimap.
- **Buy stations:** a cell locker and an upgrade bench.

Robots walk the streets to the site from two to four directions. Red arrows on the minimap rim show these directions. Some robots hunt you when you are near. The night ends when no robots are left.

### Boss robots

A boss robot comes every third night, and sometimes in a boss hunt or a roaming boss event. It is large and has a health bar at the top of the screen with its name.

- **Charge:** its optics flare and it screeches. Then it runs at you in a straight line. Move to the side.
- **Stomp:** it rears up. Then a shockwave hits everything within about 6 m. Move away.
- **Weak points:** four glowing orange cores, two on the back and one on each shoulder. A hit on a core does triple damage.

Bosses break buildables in their path.

### Random events

Events happen on a schedule that the mission seed sets:

- **Supply drop:** a red flare marks a drop. Robots go to it too. Get there first for cells, a grenade, scrap and parts.
- **Radio call:** a survivor tells you about supplies in a building. Get there in 70 s for a side reward.
- **Roaming boss:** a boss robot enters the district and hunts you.
- **Blackout:** the street lights go out for 30 s.
- **Horde siren:** a horde comes from one direction.
- **Storm:** heavy rain and lightning for 45 s.

### Guidance

- The **objective line** at the top always tells you the next step.
- The **amber star** on the minimap is the objective. The **green shield** is the defense site. A **red flare** is an event. A **cyan square** is a side objective. When a marker is outside the minimap, an arrow on the rim points to it.
- **World labels** float over the objective and the site. They show the distance and show through walls.
- **Radio messages** tell you about events and objectives.

## Build mode

Press B (or tap Build) to build. You can build by day and in the first 20 s of the night.

- A ghost of the piece shows on the ground in front of you. It snaps to a 1 m grid. It is green when you can place it and red when you cannot. A line under the crosshair tells you why.
- Press 1 to 7 (or tap an item in the strip) to select a piece. Each item shows its cost and how many you have of the limit.
- Press R or turn the mouse wheel (or tap Rotate) to turn the piece.
- Click (or tap Place) to place it. Press B or Esc (or tap Exit) to stop building.

| Piece | Cost | What it does |
|---|---|---|
| Barricade | 2 boards | A wooden wall. Robots must break it or walk around it. |
| Metal wall | 5 scrap | A strong wall with more health. |
| Auto turret | 30 cells and 1 battery | Fires energy bolts at robots in front of it, up to 18 m, when it can see them. It has its own 40 cells. Press E next to it to refill it from your cells. |
| Tesla trap | 1 battery | Stuns robots that step on it, then recharges for 7 s. |
| Floodlight | 3 scrap | Lights the area. Robots in its light show on the minimap. Stalkers move slower in it. |
| Decoy | 3 scrap | When robots come near, it beeps and pulls them to it for 6 s. Then it recharges. |
| Mine | 2 scrap | Explodes when a robot steps on it. |

- **Limits:** each piece has a limit. The limits go up as you survive more missions.
- **Damage and repair:** robots attack pieces that block their path or stand near the site. A destroyed piece leaves debris. Press E next to a damaged piece to repair it: 1 board for a barricade, 1 scrap for the other pieces.
- **Clear paths:** you cannot build on the insertion point, in a door, on a buy station or on the site controls.
- **Invincible mode:** your pieces do not break.
- Your pieces stay in the district. A new mission starts with no pieces.
- Your pieces show on the minimap as cyan and brown squares.

### Scrap

Destroyed robots drop scrap. A brute drops more, and a boss drops a lot. Walk over the gray orb to take it. Garages, warehouses and apartments also have scrap. Use scrap to build and to repair metal pieces.

## Title screen

The title screen shows the rainy street at night from the left curb. Three robots walk out of the fog under a flickering amber street lamp. Lightning shows their shapes.

The menu is on the left: **Campaign**, **Endless Run** and **Controls**. A short line under the menu tells what the selected item does. Select an item with the mouse, with a tap, or with Up, Down and Enter.

The settings row is at the bottom left. Click or tap a setting to change it. You can also use Left and Right to move along the row:

- **Graphics** changes the graphics quality: Low, Medium or High.
- **Difficulty** changes the difficulty: Story, Normal, Hard or Nightmare.
- **Invincible** turns invincible mode on or off.

The pause screen has the same Graphics, Difficulty and Invincible buttons, and Look speed on touch devices. The game saves these settings.

## Robots

- **Walker:** the standard frame. It limps and twitches.
- **Brute:** a heavy industrial frame. It takes four hits.
- **Stalker:** a thin frame with long claws. It moves to your side to attack. When you look at it, it stops and twitches. When you look away, it moves fast.
- **Crawler:** a legless torso that drags itself on its arms.
- **Screamer:** its siren calls the horde.
- **Lurker:** a powered-down robot slumped in a dark room. Its optics are dark. When it detects you, its optics flicker on with a rising whine and it lunges. A flashlight beam wakes lurkers from farther away.

Each robot has a cold rim light, glowing optics and a colored accent strip: amber for a Walker, orange for a Brute, red for a Stalker, violet for a Crawler and green for a Screamer. A name tag above the health bar shows the type and a unit name. The tag shows when the robot is near, when you aim at it, or after you hit it. Dormant lurkers show no tag.

When the crosshair is on a robot, an outline pulses around it:

- **Amber:** the robot is in the range of your weapon.
- **Crimson:** the shot hits the optics for a critical hit.
- **Gray:** the robot is out of range.

The crosshair also tightens and shows the distance.

A robot crouches for a moment before it lunges. Before a sprint burst, its optics flare and it screeches. Outside a lunge, no robot moves faster than you walk. Hits make robots flinch and stagger. Hit the glowing optics for a critical hit with double damage. Listen for moans, servo whirs, metal footsteps and broken radio voices in the fog. Each sound comes from its position in the world.

## Energy weapons

All weapons fire energy bolts from the emitter. The bolts fly to the point under the crosshair. A bolt hits the first wall, cover, robot or power cell on its path.

| Weapon | Key | Fire mode | Cells per shot | Bolt |
|---|---|---|---|---|
| Ion Pistol | 1 | Semi-auto: one shot for each click | 1 | Fast and straight |
| Arc Blaster | 2 | Pump: 6 arc pellets in a cone, then a 0.6 s re-arm | 2 | Short range. Damage falls to zero at 12 m |
| Pulse Carbine | 3 | Full auto: about 10 shots per second | 1 | A slight drop |
| Rail Rifle | 4 | Charge: 0.35 s, then the shot, then a 1.1 s cycle | 1 | Very fast. It goes through one robot |

- **Damage:** damage falls off with distance for each weapon.
- **Recoil:** the view kicks up and then recovers. The Pulse Carbine drifts in a fixed pattern, so you can learn to pull against it. Crouch or use the scope to reduce recoil.
- **Spread:** movement, sprint, jumps and sustained fire make the spread larger.
- **Heat:** sustained fire builds heat. The barrel glows and the vents hiss. At full heat the weapon overheats and vents for 1.2 s. The heat bar is under the cell readout.
- **Cells:** the Arc Blaster, the Pulse Carbine and the Rail Rifle share one supply of energy cells. The readout shows the cells you carry and the maximum, for example 64 / 240 CELLS. The Ion Pistol charges itself. When a weapon has no charge, it clicks and the readout shows NO CHARGE.
- **Recharge:** a weapon recharges when its capacitor is empty. Press R to recharge early. A recharge with cells left is faster. Sprint or a weapon swap stops a recharge.

Grenades explode in a 5.2 m radius after a short fuse.

## Repulse Pulse

Press Q, or tap Pulse, to send an energy wave from your body:

- It pushes robots away and lifts them a little. Robots within 6 m are stunned for 1.2 s. In front of you, the wave reaches 8 m.
- Robots within 2.5 m take 1 damage. A robot that hits a wall or cover at speed takes 1 more damage.
- The wave throws loose cans, crates, barrels and grenades. It tips over power cells. A power cell very near you explodes.
- The wave is loud. It alerts robots within 20 m.
- It recharges in 8 s on Normal. The round meter next to the cell readout shows the charge. It pulses and chimes when the pulse is ready.

## Power-ups

Glowing holograms give power-ups. Destroyed robots drop them rarely. Holograms also stand in some Endless Run stretches and in one building in each campaign district. Walk into a hologram to take it. A second pickup of the same power-up resets its timer.

| Power-up | Time | Effect |
|---|---|---|
| Night Vision | 25 s | A bright green view with thin fog. Robots glow in the dark. |
| EMP | Instant | A shockwave stuns robots within 12 m for 4 to 6 s. It destroys weak robots near you. |
| Overcharge | 15 s | Double damage and faster fire. |
| Shield | 30 s | Absorbs 40 damage. A cyan hex pattern shows it. |
| Cloak | 10 s | Robots see you only at close range. |
| Infinite Cells | 12 s | Your weapons do not use cells. |

The power-up strip shows each active power-up with its time.

## Cells and buy stations

You start the campaign with 90 energy cells and Endless Run with 100. You carry at most 240 cells on Normal.

- **The Ion Pistol charges itself.** It never uses your cells, so you can always fight back. The readout shows SELF-CHARGING.
- The Arc Blaster, the Pulse Carbine and the Rail Rifle use your cells.
- **Kill drops:** a destroyed robot drops a small cell orb (+10 cells) 45% of the time. Every 4th kill drops a big cell orb (+24 cells) or a supply drop. Walk over an orb to take it.

You get score for hits, kills, repairs, objectives and pickups. Spend score at the buy stations in the defense site:

- **Cell locker:** refills your cells to the maximum for 500 score.
- **Upgrade bench:** more damage for the weapon in your hands. Each weapon gets one upgrade. It costs 1500 score.

Stand next to a station and press E, or tap Action. Endless Run has the same stations at army checkpoints and safe houses.

## Difficulty

The difficulty changes these values. Normal is the base. You can change the difficulty during a game on the pause screen.

| | Story | Normal | Hard | Nightmare |
|---|---|---|---|---|
| Damage to you | 0.5 | 1.0 | 1.35 | 1.8 |
| Robot health | 0.7 | 1.0 | 1.25 | 1.6 |
| Robot speed | 0.85 | 1.0 | 1.08 | 1.15 |
| Number of robots | 0.7 | 1.0 | 1.25 | 1.5 |
| Time between spawns | 1.3 | 1.0 | 0.85 | 0.7 |
| Detection range | 0.75 | 1.0 | 1.15 | 1.3 |
| Med kits and boards | 1.4 | 1.0 | 0.85 | 0.7 |
| Power-up chance | 1.5 | 1.0 | 0.8 | 0.6 |
| Touch aim assist | 1.5 | 1.0 | 0.7 | 0.4 |
| Score | 0.5 | 1.0 | 1.5 | 2.0 |
| Campaign day clock | 1.3 | 1.0 | 0.9 | 0.8 |
| Starting cells | 1.5 | 1.0 | 0.75 | 0.5 |
| Maximum cells | 1.5 | 1.0 | 0.8 | 0.6 |
| Cells from pickups, drops and stations | 1.5 | 1.0 | 0.8 | 0.6 |
| Magazine size | 1.25 | 1.0 | 1.0 | 0.85 |
| Grenades found | 1.5 | 1.0 | 0.75 | 0.5 |
| Repulse Pulse recharge | 6 s | 8 s | 10 s | 12 s |

- **Story:** out of combat, your health comes back up to 60.
- **Nightmare:** the minimap shows robots only within 8 m. Lurkers are more frequent. Robots can move at 5.4 m/s outside a lunge.
- **Touch aim assist** also uses the Aim assist setting (see Controls).
- Magazines always hold whole shots. The Arc Blaster still uses 2 cells for each shot.

The HUD shows the difficulty next to the score. The end screen shows the difficulty with your score and your best score.

**Invincible mode** is a separate setting. It works with every difficulty. You take no damage, but hits still flicker the screen. Your cells and grenades do not run out, and the weapons do not overheat. The defense site and your buildables do not break, and you cannot lose. A gold INVINCIBLE tag shows on the HUD. Invincible scores are for fun: they never become a best score.

## Endless Run

Select **Endless Run** on the title screen. You walk north on an endless road at night in the rain. You control all movement. The road does not move you forward.

- The road curves. Chain-link fences, concrete barriers, brick walls and dense trees block the sides.
- Shallow drainage channels cross the road. Their sides are low slopes, so you always walk in and out. Plank crossings go over them. Crouch in a channel for low cover: robots more than 6 m away cannot see you.
- Jersey barriers, sandbags, wrecked cars, crates and buses give cover. Cover stops bolts and blocks the view of robots.
- Each stretch of road has a set piece: a checkpoint, a burning car, a crashed ambulance, a camp or a bus wreck.
- Quiet stretches alternate with hordes. Collect roadside cases to unlock the Arc Blaster, Pulse Carbine and Rail Rifle.
- New robots come only from the road ahead and the flanks ahead, never from behind. Outrun robots to escape them: a robot more than 18 m behind you that cannot see you for 3 s gives up. A robot more than 26 m behind you is gone.
- Robots get 1 more health point every third wave, up to 3. A walker takes 2 Ion Pistol hits and a brute takes 4 at the start.
- The night is dark and foggy, but you can see road edges, cover and robot shapes at 15 to 25 m. The flashlight is a wide, soft beam. A small light around you shows the ground near you.

### Dawn

After every third wave, dawn breaks for 90 s or 120 m. The time that comes first ends it.

- The fog thins, the sky turns gray-blue with a warm horizon, and the rain stops.
- No new robots come. Robots that already chase you continue. Lurkers stay dormant in their buildings.
- A safe house stands on the road ahead. It has a cell locker, an upgrade bench and a med kit. Its minimap icon is green. The next three stretches of road hold more loot.
- The wave dial shows DAWN and the time left. 15 s before the end, a siren sounds and the HUD shows NIGHT FALLS IN 15. Then the fog closes in and the next wave starts.

## Stealth

Robots find you by line of sight and by noise:

- A robot that sees you hunts you. When you break line of sight, it goes to the last place it saw you. Then it searches and gives up.
- Your flashlight and sprinting make robots see you from farther away. Crouching makes them see you only from closer.
- Weapon fire, the Repulse Pulse and explosions alert robots near you. Footsteps alert robots very near you. Crouching makes no footstep noise.
- The eye icon at the top shows your state: red when robots hunt you, amber when they search, green when you crouch hidden.

## Minimap

The round minimap is under the vitals panel. It turns with you. The arrow in the center is you. N marks north. The ring shows half of the 36 m range.

- **Campaign:** the streets, the buildings, the district fence, cover, loot (small amber dots), buy stations, the objective (amber star), the defense site (green shield and green building), events (red flare), side objectives (cyan square), the survivor and your buildables. At night, red arrows on the rim show where robots come from.
- **Endless Run:** the road, buildings, cover, drainage channels and crossings, buy stations and safe houses (green).
- Pickups show as amber dots. Holograms show as colored diamonds.
- Robots show as red dots when they hunt you or when they are within 12 m. Night Vision shows all active robots. Robots in the light of a floodlight or a powered site also show. Stunned robots are gray. Dormant lurkers do not show.
- An objective outside the range shows as an arrow on the rim.

## Graphics quality

The game selects Low on touch devices and High on desktops. Change it on the title or pause screen.

- **Low:** a 0.75 render scale, no glow, no sun shadows, light rain, fewer effect particles, a shorter Endless view, no weeds, gravel or extra trim, and no title lightning or glitch.
- On Low, robots have fewer small detail parts, and at most 10 robots are active at once (13 on Medium, 15 on High).
- Far buildings in a district stop drawing at 80 m. The fog hides the cut. Repeated parts, such as trees, trim and fence posts, use one batched draw each. The mesh and material caches have fixed limits, so long runs do not fill the memory.
- **Medium:** a 0.9 render scale, shorter shadows and medium rain.
- **High:** full detail.

Rain is a shader effect, and puddles show rain ripples. When the game is paused or hidden, the rain and the ambient effects stop.

## Controls

| Action | Keyboard and mouse | Touch |
|---|---|---|
| Move | WASD | Left side: stick |
| Look | Mouse, or Arrow keys (Left and Right turn, Up and Down look up and down) | Right side: drag |
| Sprint | Hold Shift | Push the stick to its edge |
| Jump | Space | Jump |
| Crouch | Hold Ctrl, or press X to toggle | Crouch (toggle) |
| Fire | Left click (hold for the Pulse Carbine) | Hold Fire. Drag on Fire to aim |
| Repulse Pulse | Q or right click | Pulse |
| Throw a grenade | G | Grenade |
| Change weapon | 1 Ion Pistol, 2 Arc Blaster, 3 Pulse Carbine, 4 Rail Rifle | Tap the weapon panel |
| Build mode | B to open or close. 1 to 7: piece. R or mouse wheel: turn. Click: place. Esc: close | Build to open, Exit to close. Tap a piece in the strip. Rotate. Place (the Fire button) |
| Recharge early | R (outside build mode) | Not applicable |
| Rail Rifle scope | Z | Scope (with the Rail Rifle) |
| Use: take loot, start an objective, free or revive the survivor, repair, refill a turret, power the floodlights, buy | E | Action (it shows only when you can use something) |
| Flashlight or heal | F or C | Light or Heal |
| Controls guide | H | Help |
| Pause or restart | P or Esc, then select Restart | II, then tap Restart |
| Look speed | Not applicable | Look on the pause screen |
| Aim assist | Not applicable | Aim on the title screen, Aim assist on the pause screen: Off, Low, Normal or High |

On touch, the aim assist helps you hit robots. The Aim assist setting is Normal by default. High doubles its pull and its cone. Story and Normal difficulty make it stronger, Hard and Nightmare make it weaker.

- **Acquire:** it picks the robot nearest the crosshair in a cone of about 12 degrees, in the range of your weapon, when it can see the robot.
- **Pull:** while you hold Fire or drag to look, the view eases toward the target at up to about 60 degrees per second. It leads moving robots. It never snaps.
- **Slow-down:** a drag over a target turns the view at 45% speed, so you do not slide off it.
- **Bolt bend:** a shot within about 4 degrees of a robot bends to its body. A critical hit still needs the optics.
- **First shot:** a Fire tap with no robot under the crosshair turns the view 70% of the way to a robot in the cone.
- It keeps the same target while you hold Fire, until that robot is destroyed.

The touch look ignores sudden jumps in finger position.

On some laptops, Windows stops the touchpad while you hold a key. Use the arrow keys to look, or set the Windows touchpad sensitivity to Most sensitive. Mouse look works with movement keys held.

When the browser does not capture the mouse, the bottom-left hint says so. Click to capture the mouse, or hold the right mouse button and drag to look. In a browser, Ctrl+W closes the tab. To crouch and walk forward at the same time, press X.

## Play in a browser

In the GitHub Copilot app, select **Run** to open the game at [http://127.0.0.1:8000](http://127.0.0.1:8000). If the app asks you to review the configuration, review and accept it first.

From this folder, run `python -m http.server 8000 --directory web`. Open [http://localhost:8000](http://localhost:8000) in a browser with WebGL 2. Serve the whole `web` folder. If you open `index.html` directly, the game does not load.

On a phone, join the same Wi-Fi network. Open `http://<computer-local-ip>:8000` and turn the phone sideways. If the phone does not connect, allow the server through the firewall on your private network.

## Open or export the source

Import `project.godot` in Godot 4.5.1 and press **F6** with `main.tscn` open, or **F5** from any scene. To rebuild the browser files, install the matching Godot export templates and export the **Web** preset to `web/index.html`. The preset uses the Compatibility renderer and does not require cross-origin isolation headers.

Run the test with `godot --headless --path . --script res://tests/campaign.gd`. It takes about 2 minutes. It runs on Normal with invincible mode off. It uses seeded districts, short objective timers and teleports. It uses a test-only instant bolt path, so each hit resolves in the frame of the shot. Some checks fly real bolts.

Run the memory soak with `godot --headless --path . --script res://tests/soak.gd`. It plays Endless for 10 minutes on Low and prints the node, object and resource counts and the cache sizes every 30 s.

For review screenshots, the web build accepts a `scene` URL parameter: `?scene=brief`, `district`, `defense`, `boss`, `event`, `build`, `buildtouch`, `robot`, `endless`, `nv` or `dawn`. Each one opens a fixed view.

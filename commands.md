# Commands

## F1 help

Press **F1** and open the tab **Commands & Controls Help**. It lists the commands and keys of the server, and everyone only sees the ones they can use.

### What everyone sees

| Player | Sees |
|---|---|
| Everyone | Controls, chat, phone, vehicles, properties, items, animations and other commands for all players |
| Faction member | Also the commands of their own factions. Leaders also see what their permissions allow, such as `/hq` |
| Someone with a job or a donator perk | Also the commands of that job or perk |
| Staff | Also the commands of their own ranks: Trial Admin to Head Admin, Supporter, Vehicle Team, Mapping Team, Faction Team |
| Script Tester, Trial Scripter and Scripter | Also the scripter commands of their rank |

- Someone with more than one rank sees the commands of all of them.
- A command that only works on duty is also shown off duty. Its text says so.
- Commands of a resource that isn't running are hidden.
- The list is made again each time the window opens, so a new rank or faction shows the next time you press F1.

### The window

| Part | What it does |
|---|---|
| Categories, left | Shows one category, with the number of commands in it |
| Search | Finds a command by its name, key or description, in the chosen category |
| Click a command | Shows how to type it, the full description and who can use it |
| Create a new command | Adds your own line to the list. Trial Admin and higher |
| Double-click a line that staff added | Changes or deletes it. Trial Admin and higher |

A line that staff added for a command that is already in the server's list isn't shown. The server's own line is used.

### Adding a new command to the list

The list doesn't fill itself. After making a new command, add a line in `help/commands/list/`:

| File | For |
|---|---|
| `s_list_players.lua` | Players, factions, jobs and controls |
| `s_list_animations.lua` | Animations |
| `s_list_staff.lua` | Staff and scripters |

```lua
Commands.add("gate-manager", "Staff: World", {
	{ "gates", "", "Opens the list of gates.", access = "trial scripter mapper" },
})
```

`access` says who can use it, one of the words is enough. All words are explained at the top of `s_list.lua`. Then use `restart help`.

## Where characters start

After choosing a character, a window asks where to start. The whole screen shows the chosen place as it is now. There are no commands for it.

| Place | Who can choose it |
|---|---|
| Last location | Everybody who left the game or changed the character less than 30 minutes ago |
| Unity Station | Everybody |
| Los Santos Airport | Everybody |
| Houses and apartments | The owner. Houses with real rooms: also everybody with a key |

- The arrow keys or a click choose a place. `Enter`, a double click or "Start here" starts there. "Other character" or `Backspace` goes back.
- In a house, the character starts inside at its door. `/setintexit [ID]` moves this point. The start is written into the log of the property as "Started inside".
- Some characters get no choice and stay where they were: in jail or prison, in handcuffs, blindfolded, dead, or not healthy yet in a patient room of the hospital. New characters start where they were made.
- `/loginto` doesn't ask either. Staff starts where the character was saved.

The 30 minutes, the default places and their coordinates are at the top of `account/start/s_start_places.lua`.

## Replaced vehicles

The modloader replaces vehicles of the game with other models. Press **F4** (or type `/vehmods` or `/vmods`) to see which ones.

**Access:** Everyone

| Part | What it does |
|---|---|
| The list | Every replaced vehicle, with its file in `modloader/vehicles`, its model ID and if it is enabled |
| Enable / Disable | Switches the selected vehicle. Double-clicking it does the same |
| Enable all / Disable all | Switches all of them |

- It only changes what you see yourself. Other players keep their own choice.
- A disabled vehicle looks like the original one of the game.
- Your choice is remembered, also after you leave the server.
- With "Enable all" the vehicles come back one by one, so the game doesn't freeze.
- A vehicle that is added to the modloader later is enabled at first.
- Vehicles that are replaced by other resources aren't in the list, such as the ambulance and the fire truck in `mods`.

### Adding a vehicle

Put the `.dff` and `.txd` in `modloader/vehicles`, both with the original file name of the game in lowercase, such as `infernus.dff` and `infernus.txd`. Then type `restart modloader` in the server console. The modloader notices the new files and restarts once more by itself. You never have to change its `meta.xml`.

Renaming or deleting files works the same way. If a file has a name that the game doesn't know, the server console says so.

## San Andreas Law Book

A book with 105 laws in 10 chapters: rights, crimes against people, property and money, public order, police and prison, Government, weapons, drugs, traffic, air and water. Each law has an article number, a description, and the lowest and highest punishment.

- **Buy it:** $25 in the Book Store. Staff: `/giveitem [player] 282 1`.
- **Read it:** click on it in the inventory. Click on an article in the list, search a word or a number, or choose a chapter.

| Kind | Punishment | Command for officers |
|---|---|---|
| Rule | None, it explains a right or a duty | |
| Infraction | Fine | `/ticket` |
| Misdemeanor | Fine, or a fine and up to 1 hour in jail. The officer decides | `/ticket` or `/arrest` |
| Felony | Fine up to $100,000 and more than 1 hour in jail | `/arrest` |

### Choosing articles in `/ticket` and `/arrest`

1. Click on **Choose articles**. Search a word or a number, and add each article with a double-click. Add it twice if they did it twice. At most 10.
2. The window shows the lowest and highest punishment of all articles together. A fine or time that doesn't fit becomes the lowest one.
3. Change the fine and the time as you like, but only within these limits. The server checks them too.
4. A note of your own is possible, for example what the car looked like.

- `/ticket` doesn't show felonies. `/arrest` needs at least one article with jail time.
- **Article 110 (Attempt)** together with a crime: the lowest punishment doesn't count. **Article 111 (Helping)** only adds its name.
- A fine in `/arrest` is never higher than $100,000.
- The articles, the note and the punishment go into the police computer.
- **Update prisoner:** only the longest time counts, because a part of it is served already. Prisoners from before the law book have no articles, and keep their old text without limits.

The laws are in `item-system/lawbook/g_laws.lua`. How to change or add one is explained at the top of the file. Then use `restart item-system`.

## Police computer (MDC)

A laptop with the files of people, vehicles and properties, 911 calls, a live map and the cameras of the city.

### Who can use what

| What | Who |
|---|---|
| `/mdc` | Members on duty with an account, in a vehicle of their faction or one with a Mobile Data Terminal (item 143) |
| mdc.gov on a computer at a desk | The same members, without a vehicle |
| `/makemdcaccount [player] [faction ID] [level]` | Scripters, Lead Admins and above. Level 1 = officer, 2 = administrator of the faction, 0 = delete the account |
| `/apblist` | Everybody in the front of a police car. It shows or hides the list of APBs on the screen |
| `/refreshpilotlicenses` | FAA leaders, Trial Admins and above, scripters. It loads the pilot licenses again |
| `/convertmdcaccounts`, `/removeduplicatedaccounts` | Scripters. Old tools for the database, don't use them any more. The second one deletes accounts |

What a faction sees and can change depends on its rights in the database table `mdc_groups`. The cameras are only for LSPD members on duty.

### The pages

| Page | What it does |
|---|---|
| Overview | Open calls, wanted people, APBs, units on duty |
| 911 calls | **Take** sets your GPS to the caller and shows the others that you go. **Close** when it's done. A call closes by itself after 3 hours |
| Map | Units, calls, cameras and toll gates. Wheel: zoom. Drag: move. A click on something shows more |
| Cameras | Live picture of every CCTV, body cam, dash cam, police helicopter and drone. Drag: turn a CCTV. Wheel: zoom. Left / Right arrow: other camera |
| Wanted | Warrants with pictures, APBs, and the plates that the ANPR looks for |
| Impound | The vehicles of your impound. **Release** gives one back |
| Accounts | Only for level 2: who can use the computer |

The search at the top works on every page. Type a part of a name, a plate, a VIN, a phone number or the ZIP code of a property.

### The file of a person

- **Take photo:** the person must stand within 12 metres. Left / Right arrow turns the camera, Enter takes the photo, Backspace cancels. Without a photo you see the picture of their skin.
- **Issue a warrant:** the person is wanted. Everybody with an account sees it in the search and in the file, and officers who can see warrants also on the page Wanted.
- **Crimes:** officers can delete their own entries. Level 2 can delete all.

### The file of a vehicle

**Report as stolen** also tells the ANPR of the police cars. The plate must be visible.

### Good to know

- In a car, the driver must stop first to watch a camera, and the car can't move while watching. Cameras inside buildings only work at a desk.
- On the map, a unit that needs backup (`/backup`) blinks red.
- **Lock gates** closes the toll gates of all bridges and tunnels.

## LSPD CCTV

Cameras placed around the city that on-duty LSPD officers can watch remotely. Scripters place them and decide which ones are online.

### Who can use what

| Role | `/addcctvlspd` | `/showcctvlspd` | `/checkcctv` |
|---|:---:|:---:|:---:|
| Scripter | Yes | Yes | No* |
| Trial Scripter | No | No | No* |
| LSPD member, on duty | No | No | Yes |
| LSPD member, off duty | No | No | No |
| Everyone else, including admins and other factions | No | No | No |

\* Scripters can only watch the cameras if their character is also an LSPD member on duty.

### `/addcctvlspd [name]`

**Access:** Scripter (not Trial Scripter)

Opens the 3D editor to place a new CCTV. Nothing is added until you click **Save**. It is online straight away and stays after a server restart.

- `name` is optional, up to 50 characters, and can still be changed in the editor. Without one, the list shows the CCTV's number, such as "CCTV #4".
- Stand in front of a wall: the CCTV starts on that wall, about 3 metres above the ground. Without a wall it starts in front of you.
- The location shown in the list is filled in automatically.
- It also works inside interiors.

Examples:

```text
/addcctvlspd
/addcctvlspd Bank Entrance
```

**The 3D editor**

| Control | What it does |
|---|---|
| Move | Drag the red (out), green (side) or blue (up) arrow. |
| Turn | Drag a ring: blue turns, green tilts up and down, red leans. Hold Shift for steps of 15 degrees. |
| On a wall | The CCTV follows the mouse and lies flat on any wall, ceiling or floor. Click to put it there. |
| - / + and the text boxes | Exact numbers. Shift makes the steps bigger. |
| See what the LSPD sees | Looks through the CCTV. The buttons keep working, so you can aim it. |
| Save / Close | Close asks once more when there are unsaved changes. |

| Key | Editor camera |
|---|---|
| W A S D | Moves |
| Q / E | Down / up |
| Shift | Faster |
| Hold right mouse | Turns |
| Mouse wheel | Zooms |
| Home | Back to the CCTV |

The yellow lines show what the LSPD sees first. The height above the ground is shown in the panel.

### `/showcctvlspd`

**Access:** Scripter (not Trial Scripter)

Opens the management window, which lists every CCTV with its ID, name, location and status.

| Button | What it does |
|---|---|
| Edit in 3D | Opens the selected CCTV in the 3D editor, to move, turn or rename it. You must be in the same interior and dimension. An officer who is watching sees the new view after you save. |
| Set online / Set offline | Changes the status of the selected CCTV. Setting it offline disconnects any officer watching it. |
| Delete | Permanently removes the selected CCTV. Click twice to confirm. |
| Close | Closes the window. |

### `/checkcctv`

**Access:** LSPD members who are on duty

Opens the cameras of the LSPD. The first tab lists every CCTV, showing which are online and which are offline. Select an online one and click **View**, or double-click it, to watch it. Offline ones can't be watched. The CCTVs of [speedcams](#speedcams) are at the end of the list, with an ID such as S4. The other tabs are for [body cams, dash cams and recordings](#body-cams-and-dash-cams).

You must be on foot, and you can't move while watching. Typing `/checkcctv` again while watching exits the camera.

| Key while watching | What it does |
|---|---|
| Mouse | Looks around |
| Mouse wheel | Zooms in (up to about 8x) and out |
| Right arrow / Left arrow | Goes to the next / previous online CCTV |
| Backspace | Exits back to the list |

The camera disconnects by itself if you go off duty, leave the LSPD, die or change character, or if the CCTV is set offline or deleted.

## Speedcams

A speedcam is a pole with a CCTV on it, and an area on the road where speed is recorded. Everyone who drives through the area faster than the speed limit is caught: the camera flashes, the LSPD gets a message, and the violation is saved in the MDC.

### Who can use what

| Role | `/addspeedcam` | `/showspeedcams` | `/delspeedcam` | `/nearbyspeedcams` | `/togglespeedcam` |
|---|:---:|:---:|:---:|:---:|:---:|
| Admin and higher | Yes | Yes | Yes | Yes | No |
| Scripter | Yes | Yes | Yes | Yes | No |
| Trial Admin | No | No | No | Yes | No |
| Member of a law enforcement faction | No | No | No | No | Yes |

### `/addspeedcam [speed limit]`

**Access:** Admin and Scripter

Opens the 3D editor to place a new speedcam. Nothing is added until you click **Save**. The speed limit is in km/h, from 36 to 400. Without one it starts at 80, and it can still be changed in the editor.

Stand on the road and look the way the cars drive: the area starts there, with the pole beside it.

**The 3D editor**

The blue handles are for the pole, the orange ones for the area. Drag a square to move something or to make it bigger, and a circle to turn it.

| Handle | What it does |
|---|---|
| Pole (blue) | Moves the pole over the ground |
| Height (blue) | Makes the pole higher or lower, from 2.5 to 9 metres |
| Turn (blue) | Turns the CCTV |
| Area (orange) | Moves the area over the ground |
| The four sides (orange) | Make the area longer or wider, from 5 to 200 metres |
| Turn (orange) | Turns the area, so that it follows the road |

| Panel | What it does |
|---|---|
| Name | Optional, up to 50 characters. It is shown in the lists |
| Speed limit | Only faster vehicles are caught |
| Pole and CCTV / Recorded area | Shows the exact numbers of one of them. Shift makes the steps bigger |
| Look at the area | The CCTV looks at the area again, also when something moves. It does this by itself until you turn it |
| Rectangle / Circle | The shape of the area |
| See what the LSPD sees | Looks through the CCTV |
| Save / Close | Close asks once more when there are unsaved changes |

The keys of the editor camera are the same as for a [CCTV](#addcctvlspd-name).

- The orange area on the ground is exactly where speed is recorded. It follows slopes, and doesn't count vehicles on a bridge high above it.
- A vehicle is caught once each time it drives through the area, also when it only speeds up inside.
- Vehicles of the LSPD and the LSES are not reported, and bicycles neither.

### `/showspeedcams`

**Access:** Admin and Scripter

Opens the list of all speedcams with their ID, name, location, speed limit and status.

| Button | What it does |
|---|---|
| New speedcam | The same as `/addspeedcam` |
| Edit in 3D | Opens the selected speedcam in the 3D editor. You must be within 100 metres of it |
| Go to | Teleports you to it |
| Turn on / Turn off | A speedcam that is off catches nobody, and its CCTV is offline |
| Delete | Permanently removes it. Click twice to confirm |

A speedcam from before the 3D editor still works, but the list says "no pole yet". Click **Edit in 3D**, drag the pole to the side of the road and save.

### Other commands

| Command | Access | What it does |
|---|---|---|
| `/delspeedcam` | Admin and Scripter | Deletes the speedcam whose area you are in |
| `/nearbyspeedcams` | Trial Admin and higher, Scripter | Shows the speedcams within 30 metres |
| `/togglespeedcam` | Law enforcement factions | Turns the speedcam whose area you are in off or on |

LSPD members on duty can watch the CCTV of every speedcam that is on with [`/checkcctv`](#checkcctv).

## Body cams and dash cams

Officers can turn on a body cam, every LSPD car has a dash cam, and everyone can buy a dash cam for their own car. Each camera remembers its last 3 minutes, so something that just happened can still be watched again and saved.

### Who sees what

| Camera | Where it comes from | Who can watch it |
|---|---|---|
| Body cam | `/bodycam` | On-duty LSPD members, with `/checkcctv` |
| Dash cam of an LSPD car | Built in | On-duty LSPD members, with `/checkcctv` |
| Dash cam of a private car | Bought in a shop | Only the owner, with the **Dash Cam** app on their phone |
| Dash cam of another faction's car | Bought in a shop | The leaders of that faction, with the app |

### `/bodycam`

**Access:** LSPD members who are on duty

Turns your body cam on or off. People nearby see it in the chat, and "BODY CAM ON" is on your screen while it is on. It turns off by itself when you go off duty.

### Buying a dash cam

1. Buy the **Dash Cam** ($1,200) in the Electronics Store or at Rapid Auto Parts.
2. Put it in the inventory of your car. It works right away, and stops when it is taken out.
3. Open the **Dash Cam** app on your phone.

| In the app | What it does |
|---|---|
| Live | Shows what the car sees now. You must be on foot |
| Replay | Plays the last 3 minutes again |
| Save | Keeps the last 3 minutes, in the tab **Recordings**. You can have 10 recordings |
| Recordings: Watch | Plays a saved recording |
| Recordings: To LSPD | Gives a copy to the LSPD, for example after a hit-and-run. Officers on duty get a message |
| Recordings: Delete | Click twice. The LSPD keeps its copy |

A dash cam records while someone is in the car or within 40 metres of it. The memory is empty again after a server restart, but saved recordings stay.

### In `/checkcctv`

| Tab | Button | What it does |
|---|---|---|
| Drones & cams | Watch live | Shows what the drone, officer or car sees now |
| | Replay last 3 minutes | Plays them again |
| | Save last 3 minutes | Puts them in the tab **Recordings**, for all officers |
| Recordings | Watch | Plays a recording of an officer, or one that a player gave to the LSPD |
| | Delete | Leaders of the LSPD only. Click twice |

### Keys while watching

| Key | Live | Recording |
|---|---|---|
| Mouse wheel | Zooms | Zooms |
| Left / Right arrow | Previous / next camera in use | 10 seconds back / forward |
| Space | | Pause and play |
| Backspace | Exit | Exit |

### Sound

What people say or shout near a camera is shown to the ones who watch it, marked with `[CAM]`, and in recordings as subtitles. Whispers, `/me`, `/do` and the radio are not. In a car with closed windows, only a camera in that car hears it. Languages count: you only understand the ones your character speaks.

### Recordings are not videos

A recording keeps where the cars and people were, and plays that again. So cars look undamaged in it, and animations such as dancing or cuffs are not shown.

## Police drone

A small drone with a camera and a searchlight for the LSPD. It is an inventory item, number **278**. The value of the item is the battery in percent.

### Who can use what

| What | Where | Who |
|---|---|---|
| Get the drone | `/duty`, in the packages Detective and Command Staff | LSPD |
| `/giveitem [player] 278 100` | Gives a drone with a full battery | Trial Admins and higher, Scripters |
| Fly it | Use the item in the inventory (key I), outside and on foot | LSPD on duty |
| Watch it live, replay or save the last 3 minutes | `/checkcctv`, tab **Drones & cams** | LSPD on duty |

If you used `/setuplspd` before the drone existed, the packages don't have it yet. Either use `/setuplspd reset` (your own changes to these ranks and packages are lost), or allow item 278 with the value 100 for the LSPD in `/dutyadmin` (Lead Admins, FMT leaders, Scripters) and add it to a package in F3.

### Keys while flying

| Key | What it does |
|---|---|
| W, A, S, D | Fly |
| Mouse | Look around, also straight down |
| Space / Ctrl | Up / down |
| Shift | Faster, 80 instead of 47 km/h |
| Mouse wheel | Zoom |
| Left click | Searchlight on or off. The battery goes 1.5 times as fast |
| Right click | Normal, night vision, heat vision |
| Backspace | Let go of the controls. The drone flies home by itself |

### Good to know

- **Your character stands still** while you fly, and others can see that. If you get hurt, you let go of the controls right away.
- **Controls again:** use the item again while the drone is on its way home.
- **Range:** 300 metres from you and 150 metres above you. The picture gets noisy from 230 metres.
- **Battery:** 8 minutes. At 10% it flies home by itself. It charges 10% per minute while it is in your inventory.
- **It can be shot down,** for example with 3 bullets of an AK-47. Then the drone is gone. Tasers don't do anything to it.
- **It lands at once** when you go off duty, die, enter an interior or leave the server.
- **No sound:** the drone doesn't hear what people say, its rotors are too loud.
- After it landed, its last 3 minutes can still be replayed and saved for 10 minutes.

## Police helicopter

Every helicopter of the LSPD has a camera under its nose, with a searchlight. It can lock on a car or a person, and officers on duty then see the target on their map.

**Access:** LSPD members who are on duty and sit in the helicopter. One person at a time.

**Helicopters:** Police Maverick, Maverick, News Chopper, Sparrow, Seasparrow, Raindance, Leviathan and Cargobob. The helicopter must belong to the LSPD, faction 1. See [Making vehicles](#making-vehicles).

### Open the camera

| How | What to do |
|---|---|
| Key | **H** in the helicopter. It also closes the camera |
| Menu | M, right-click the helicopter, **Helicopter Camera** |
| Command | `/helicam` |

### Keys at the camera

| Key | What it does |
|---|---|
| Mouse | Look around, also straight down |
| Mouse wheel | Zoom, up to 14 times |
| Left click | Locks on the car or person nearest to the middle of the picture. Click again to let it go |
| Right click | Normal, night vision, heat vision |
| E | Searchlight on or off. Everyone near sees it |
| H or Backspace | Closes the camera |

### The target

- **On the map:** officers on duty hear on the radio what you follow and where. The target blinks red and blue on their map.
- **Plate:** zoom in until it says "reading". You must see the front or the back of the car, not only the roof. The plate goes to all officers, with a warning if it is on the ANPR list of the MDC or if the car was reported as stolen.
- **Heat vision** shows how many people are in the locked car.
- **Hiding works:** under a bridge, in a tunnel or in a garage, the target is lost after 5 seconds. The last place stays yellow on the map for 45 seconds. It is also lost more than about 280 metres away.
- When a locked person gets into a car, the camera goes on with the car. When people get out of a locked car, you have to lock on them yourself.
- With a target you can close the camera. The light stays on it, and everyone on duty in the helicopter sees a frame around it. It is only let go when you leave the helicopter or go off duty.

### Alone in the helicopter

When the pilot opens the camera, the autopilot flies. Take off first.

| Key | What it does |
|---|---|
| Nothing | Holds the place, or follows the locked target 40 metres above it |
| W, A, S, D | Flies where the camera looks |
| Space / Ctrl | Up / down |
| Shift | Faster, 137 instead of 65 km/h |

The autopilot climbs over buildings in the way. It is slower than a real pilot, so a fast car can get away from it. It turns off when the engine stops or the helicopter is badly damaged.

### Watching from the ground

In `/checkcctv`, tab **Drones & cams**, the helicopter is in the list. **Watch live** shows what the person at the camera sees. When nobody uses the camera, it looks straight ahead.

## Command truck

A dark S.W.A.T. trailer of the LSPD with a room inside: a wall of live cameras, a map table, a 911 desk, a red phone and an interview room.

### `/makecommandtruck`

**Access:** Scripter (not Trial Scripter)

Makes a Linerunner and its trailer in front of you. Stand outside on a flat and empty place, about 25 metres long. Both belong to the LSPD. Hook the trailer on, drive it to its place and use `/park` in both vehicles.

### `/truck`

**Access:** LSPD on duty

Folds the truck out or in, which takes 12 seconds. Stand next to it or sit in the Linerunner. The truck has to stand still, with 3 metres of space on its left and 4 metres on its right. Folded out, it can't drive.

### Keys outside

| Where | Key | What happens |
|---|---|---|
| Door on the right side | `E` | Officers on duty go in, also with a handcuffed person next to them. Everyone else knocks |
| Behind the trailer | `E` | Takes cones, barriers and police tape out of the drawer (up to 40). `1` `2` `3` choose, the wheel turns, `E` puts it down |
| At a barrier | `E` | Takes it back |
| Behind the trailer, when something is broken | `E` | Repairs the dish and the mast in 10 seconds |

### Keys inside

| Place | Key | What happens |
|---|---|---|
| Everywhere | `H` | Lets in who knocked in the last 20 seconds |
| Left chair at the wall | `E` | The camera wall: CCTVs, body cams, dash cams, drones, the helicopter, the mast and the interview room |
| Right chair at the wall | `E` | Flies the drone from the roof. It charges when it lands |
| Map table | `E` | All units. Left click puts a mark that all officers see, right click takes it away |
| 911 desk | `E` | Open calls. Send a unit, and the place is on its GPS |
| Red phone | `E` | Calls any number, then talk with `/p`. Everybody in the truck hears both sides |
| Equipment | `E` | Fold out, blue lights, floodlights, phone tracker and jammer |
| Interview room | `E` | Opens the door. At the table: starts and stops the recorder, which writes everything on a note |

At the camera wall: click a small screen or press `1` to `8`, drag turns the camera, the wheel zooms, the arrows switch, `Space` makes the picture bigger, `Backspace` stops. With the mast camera, right click on a person or car follows it.

### Good to know

- **While driving:** the cameras work, but the mast, the tracker, the jammer, the floodlights and the barriers only work when the truck is folded out.
- **Phone tracker:** first a circle of 450 metres, after one minute one of 60 metres. It stops when the phone is turned off. The last searches are on the screen with the name of the officer.
- **Jammer:** phones and radios within 150 metres are dead for 10 minutes, then it cools down for 10 minutes. Police, medics, firefighters and the red phone still work.
- **Attack:** shots break the dish (cameras and tracker) or the mast (mast camera and jammer). The trailer can't be destroyed.
- **Others in the truck** and at the screen under the awning see the big picture about once per second.

The settings are in `pd-system/truck/g_truck.lua`.

## Riot barricade

The S.W.A.T. (vehicle 601) can fold out a wall of 8 metres wide and 4.5 metres high in front of it, to hold back a crowd.

**Access:** Everyone who can lock that S.W.A.T.: the people in it, members of its faction and whoever has its key. From outside, it must be unlocked.

1. Press **M** for the mouse cursor.
2. Right-click the S.W.A.T., from inside or standing next to it.
3. Choose **Fold Out Riot Barricade**, or **Fold In Riot Barricade** when it is out. It takes 4 seconds.

- It only folds out when the vehicle stands still and there are 8 metres of free space.
- Players, vehicles and bullets don't get through the wall. Bullets can go through the wire mesh at the top.
- With the wall out, the S.W.A.T. drives 25 km/h at most, and it stops when the wall would go through a building.
- The driver sees through the wall while driving. For everyone else it stays solid.
- It stays out when everyone leaves the vehicle, so it can also close a street.
- It is gone when the vehicle blows up or respawns.

## LSPD station

The outside of the police station in Pershing Square: a new plaza, parking lot, impound, roof and garage, with a working microphone.

### Who can use what

| What | How | Who |
|---|---|---|
| Build the station | `/setupstation`, once | Scripters |
| Build it again | `/setupstation reset`. **Your own changes to its map and its two gates are lost** | Scripters |
| Open the impound yard and the prisoner entrance | Like every other gate of the LSPD | LSPD |
| Use the microphone | Key E, behind the desk on the plaza | LSPD |
| Impound a vehicle | Talk to Justin Borunda | LSPD badge |
| Get your own vehicle back | Talk to Sergeant K. Johnson | Everyone |

### Building it: `/setupstation`

Type it once, anywhere. It does four things:

- It turns on the map **LSPD Station exterior**. You can change it later with `/mapeditor`.
- It places two gates, `LSPD Station: Impound yard` and `LSPD Station: Prisoner entrance`. They go down into the ground. Your own gates stay.
- It moves the impound of the LSPD to the new yard: 20 places, with the numbers on the ground. Vehicles that are impounded right now move there too.
- It moves Justin Borunda, Sergeant K. Johnson and the guard to their new places.

The big parts (walls, ground, roof) are models of our own. They can't be moved in the map editor. Benches, trees, lamps and cones can.

### What is where

| Place | What is there |
|---|---|
| Plaza | Benches, trees, blue lights, the press stand with the microphone |
| Parking lot | 10 places for patrol cars, a corner for the S.W.A.T., the guard post at your gate |
| Impound | The drop-off with Justin Borunda, the yard, and the office with a window at the street |
| Roof | Two helipads, a waiting room, fuel |
| Garage | The prisoner entrance, 4 places for detectives, a corner for evidence cars |

The doors in the waiting room, on the south side of the tower and in the garage don't lead anywhere yet. Use `/adde` to make elevators there.

### The impound

1. An officer with a badge parks or tows the vehicle to the **drop-off**, the marked area in front of the yard.
2. Right-click Justin Borunda and choose **Talk**. Fill in the days, the fine and the reason. The vehicle moves to a free place. 0 days means seized: only an officer can release it, with the MDC.
3. When the time is over, the owner talks to Sergeant K. Johnson at the window. It costs $75 for each day in the impound, at least one day, plus the fine. The money goes to the LSPD.
4. The vehicle then stands on the street in front of the office. Use `/park` to save its new place.

**Careful:** the server still deletes vehicles that were impounded more than 14 days ago, every morning at 5. That is an old rule and it doesn't look at the days the officer chose.

### The microphone

- Stand behind the desk of the press stand and press **E**. Everybody within 60 metres outside hears what you say, in their own chat and with the name of the speaker.
- Languages count: who doesn't speak yours doesn't understand it.
- Press E again to turn it off. It also goes off when you walk away. One person at a time.

## LSPD ranks and duty

One command fills in everything the LSPD (faction 1) needs for `/duty`: ranks, duty packages, allowed items, duty locations and uniforms.

### Who can use what

| Command | What it does | Who |
|---|---|---|
| `/setuplspd` | Sets everything up, once | Scripters |
| `/setuplspd undo` | Brings back the ranks, packages and locations from before | Scripters |
| `/setuplspd duty` | Renews only the seven duty packages. Ranks, members and duty locations stay. **Your own changes to these seven packages are lost** | Scripters |
| `/setuplspd reset` | Does it again. **Your own changes to these ranks and packages are lost** | Scripters |
| `/duty` | Goes on or off duty, at a duty location | LSPD |
| `/issuebadge [player]` | Gives a member their badge | Everybody with "duty perks" in F3, in every faction with badges |

- The first time, the old state is saved in `factions/setup/lspd_before.json`. `undo` needs that file.
- The old ranks are replaced. Your own packages, locations and allowed items with other names stay.
- Every member gets a new rank: leaders become Chief of Police, a rank with the same name stays, the lowest rank becomes Cadet, and the rest is spread by their old position. Press F8 to see the list, then correct it in F3.
- Members on duty go off duty first.
- No package has a radio or a badge. Every member has their own.

### Ranks

| Rank | Wage | Duty packages | Can do in F3 |
|---|---|---|---|
| Chief of Police | $2,500 | All except Cadet | Everything |
| Assistant Chief | $2,300 | All except Cadet | Everything |
| Deputy Chief | $2,100 | All except Cadet | Everything, but not the ranks and the money |
| Commander | $1,900 | All except Cadet | Invite, kick, notes, properties, vehicles, chats, duty perks |
| Captain | $1,700 | All except Cadet | Invite, member note, vehicles, chats, duty perks |
| Lieutenant | $1,500 | Patrol, Traffic, Supervisor, S.W.A.T. | Invite, vehicles, leader chat, `/hq` |
| Sergeant | $1,300 | Patrol, Traffic, Supervisor | Vehicles, `/hq` |
| Detective | $1,200 | Patrol, Detective | |
| Police Officer III | $1,050 | Patrol, Traffic | |
| Police Officer II | $900 | Patrol | |
| Police Officer I | $750 | Patrol | |
| Cadet | $500 | Cadet | |

Only the top three can promote, because whoever can promote can give every rank.

### Duty packages

Every package has a duty belt, an earpiece and handcuffs. All except S.W.A.T. also have a flashlight and a notebook.

| Package | Also in it | Skins |
|---|---|---|
| Cadet | Manual, nightstick, pepper spray. No guns | Cadet uniforms |
| Patrol | Breathalizer, gloves, first aid kit, nightstick, pepper spray, taser, pistol, MP5, shotgun, 50 armor | 8 officers: white, black, Hispanic and Asian, each as a man and a woman |
| Traffic | Breathalizer, megaphone, GPS, first aid kit, nightstick, pepper spray, taser, pistol, MP5, shotgun, 50 armor | Motorcycle officer, the 8 officers |
| Detective | Gloves, siren, police drone, camera, taser, pistol, silenced pistol, 50 armor | Detective jackets, 7 suits |
| Supervisor | Megaphone, first aid kit, nightstick, pepper spray, taser, pistol, MP5, M4, 75 armor | Same as Patrol |
| S.W.A.T. | Gas mask, flashbang, snake cam, tear gas, taser, MP5, M4, shotgun, sniper rifle, door ram, riot shield, 100 armor | S.W.A.T. in HD: black, or green and tan. S.W.A.T. (woman) |
| Command Staff | Megaphone, police drone, taser, pistol, shotgun, 50 armor | White shirts, 4 suits |

- **S.W.A.T. is too heavy to take everything** (26.3 kg, the belt allows 22.5 kg). Choose a role, for example the sniper rifle or the riot shield. The chat tells you what didn't fit.
- **S.W.A.T. for a normal officer:** F3, "Manage Duty Perks". What you give there stays, whatever rank they get.
- The rope, glowsticks, vehicle tracker, bait system and combat shotgun are allowed too, but in no package. Leaders can add them.

### Badges

`/issuebadge Jizzy_dev` makes the text by itself: `[LSPD] Chief of Police | #3274 | dev`

- That is the faction, the rank in the faction, a random number that nobody else has, and the last name.
- It works for every faction with badges: LSPD, LSES, Government (GOV), San Interglobal (SAN), court (SCOSA), airport (LSIA), bank and the others. Factions without a short name show their full name.
- The player has to be a member of the faction and stand next to you.
- After a promotion, use it again. The new badge replaces the old one and keeps the number.

### Duty locations

| Location | Where |
|---|---|
| LSPD Locker Room | In the LSPD: interior 6, dimension 6 |
| LSPD Armory | In the LSPD: interior 6, dimension 6 |

All packages work at both. The places match the ready-made map "LSPD interior (modern)".

### What is new for every faction

- **Ranks have duty packages.** F3, "Edit Ranks and Wages", choose a rank, and check its packages under the wage. A promotion gives the new ones and takes the old ones, also when the member is offline.
- `/duty` has a button "Select all items", and it says which items were too heavy.
- Off duty, exactly the items from `/duty` are taken back, also a radio on another channel or a used first aid kit.

## Federal Prison

The prison in Red County: cells for prisoners, gates for the LSPD, an alarm and a way to escape.

### Who can use what

| Command | What it does | Who |
|---|---|---|
| `/arrest` | The list of prisoners. Jails players, changes sentences, lets people go | Police factions, faction 81 on duty, Trial Admin and up |
| `/prisongates` | A window with all gates of the prison | LSPD, faction 81 on duty, Trial Admin and up |
| `/prisonalarm` | Turns the alarm on or off | LSPD, faction 81 on duty, Trial Admin and up |
| `/intercom [message]` | Everyone in the prison and in front of it reads it | LSPD |
| `/jailtime` | Shows your own cell and the time you have left | Everyone |
| `/setupprison` | Builds the prison, once | Scripters |

### Building it: `/setupprison`

Type it once, anywhere. It does four things:

- It saves the maps "Federal Prison exterior" and "Federal Prison interior" and turns them on.
- It places 60 gates in the prison and 2 at the cells of the LSPD. A gate is left out where you already have one.
- It moves the front door of property 18 to the square of the prison, and unlocks it.
- It tells you in the chat how it went.

After that you can change everything with `/mapeditor` and `/gates`. `/setupprison reset` builds it all again, and **your own changes to these maps and gates are lost then**.

The interior of the game that is used here loses its old things in every dimension. If another property has the same interior, it looks empty there.

### Jailing someone: `/arrest`

1. Bring the player to the **intake** of the prison (gate on the west side, then through the door), or to the cells of the LSPD. You have to be on duty.
2. Type `/arrest`, or talk to John G. Fox in the intake. Then press **Add prisoner**.
3. Type the name or ID, choose a cell and the articles of the law book. Then change the days, hours, minutes and the fine within the limits that are shown.

- Short sentences can stay in the LSPD: cells PD1 and PD2. The prison has 24 cells (1A to 12A, 1B to 12B) and 3 for solitary (1S to 3S). The list shows how many are inside each cell.
- The player gets the orange clothes of the prison and is put in the cell. Handcuffs are taken off and go back to you.
- The fine is taken from their bank account.
- The time also runs while the prisoner is offline, and **twice as fast while they are online**. From 100 days on it is a life sentence.
- When the time is over, they are let out by themselves, in front of the prison or the LSPD, in their own clothes.

| Button | What it does |
|---|---|
| Add prisoner | Jails a player |
| Update prisoner | Another cell, time or other charges |
| Release prisoner | Lets them go now |
| Return to cell | Puts someone who escaped back in a cell. The rest of the time goes on |
| Gates and alarm | Opens the window of `/prisongates` |
| Add offline prisoner | Jails someone who isn't online. Trial Admin and up |

### Gates and alarm

Every door has a gate that only the LSPD can open, by clicking it. Doors close by themselves after 10 seconds. Cells and the yard stay open until someone closes them.

In `/prisongates` you see which gates are open, and you can open or close one of them, or all 24 cells at once.

The **alarm** is the big red button there, or `/prisonalarm`:

- Sirens sound and red lights flash, inside and outside.
- All gates close and stay closed, also for the LSPD, until the alarm is off again.

### Inside and outside

| Part | Rooms |
|---|---|
| Visitors | Front door, reception and the visiting room |
| Prisoners | Two floors of cells with a day room, solitary, laundry, mess hall, kitchen, gym, library and the yard |
| Staff | Intake, control room, armory, offices, briefing room, staff room, hearing room, evidence room, warden's office |
| Outside | Two main gates behind each other, watchtowers, a yard with a fence around it, parking, helipad and the intake for police cars |

- **Yard:** the LSPD opens the yard gate in the cell block. Prisoners walk through the marker and are in the yard outside.
- **Visiting room:** visitors and prisoners talk through the glass. Nobody except officers on duty can give items or money there, or put something down.

### Escaping

A prisoner who gets out of the prison, or out of the LSPD, without an officer or staff member on duty within 15 metres, has escaped after about 10 seconds.

- The LSPD gets a message, and officers on duty see on the map for 2 minutes where it was.
- The time in jail stops. They stay on the run, also after leaving the server.
- An officer who catches them brings them to the intake or to the LSPD, and uses **Return to cell**. With **Add prisoner** they get more time or a fine on top.

## Hospital and fire station

The All Saints General Hospital with its own rooms, a basement parking and a helipad, and a real fire station on the lot next to it. The LSES (faction 2) runs both. Faction 164 can work in the hospital too.

### Who can use what

| Command | What it does | Who |
|---|---|---|
| `/setuplses` | Builds the hospital and the station, once | Scripters |
| `/housefire [small, medium or large]` | Sets a building on fire | Trial Admin and up |
| `/stophousefire [number or all]` | Puts it out. Without a number it lists the fires | Trial Admin and up |
| `/alarm` | Sounds the alarm at the station | LSES |
| `/heal [player] [price]` | Heals a player. Bullets and broken bones are only stabilized | Medics |
| `/bill [player] [amount]` | Sends a medical bill, on duty | LSES, faction 164 |
| `/hospitalpa [message]` | Talks through the speakers of the hospital | LSES, faction 164 |

Everything else works with **E**: a hint appears when you stand at the right place.

### Building it: `/setuplses`

Type it once, anywhere. It does five things:

- It saves three maps and turns them on: "All Saints Hospital interior", "All Saints Hospital exterior" and "LSFD Fire Station".
- It places 16 gates and doors, and three elevators with a list of floors.
- It makes the ambulance entrance, the door to the garden and the way down to the basement parking.
- It moves the front door of property 19 to the new entrance, and unlocks it.
- It parks 8 vehicles of the LSES: 3 ambulances, 2 fire trucks, a ladder truck, a command car and a rescue helicopter.

After that you can change everything with `/mapeditor`, `/gates` and the elevator commands. `/setuplses reset` builds it all again, and **your own changes to these maps, gates and elevators are lost then**. A vehicle that still has its parking place there isn't made twice.

### The hospital

| Floor | Rooms |
|---|---|
| Basement | Parking for visitors, and behind a gate the places of ambulances and staff, and the morgue |
| Ground floor | Reception, pharmacy, emergency room, X-ray room, laboratory, two operating rooms |
| First floor | Six patient rooms, intensive care, staff room, lockers, office of the chief doctor |
| Roof | Helipad |

Cars get to the basement through the garage door behind the hospital: drive into the marker and press F.

| Who works there | What they do |
|---|---|
| Rosie Jenkins, reception | Calls the medics over the speakers and their radio |
| Dr. Emily Hart, emergency room | Treats you when no medic is on duty: $500, and $500 for each injury |
| Marcus Webb, pharmacy | Sells medicine |

### Dying

1. Press the respawn button.
2. You wake up in a bed on the first floor with 35 % health.
3. Stay in a patient room. After about two and a half minutes you have 100 %. **SPACE** gets you out of the bed.

Who leaves the room stops recovering, and goes on when they come back.

### Treating a patient

Stand next to the patient and press E at the bed, or right-click them and choose **Medical care**. **Examine** first, then the window shows the injuries and what to do.

| Injury | Comes from | Treatment | Where |
|---|---|---|---|
| Gunshot wound | Guns | Operation | On the table of an operating room |
| Broken bone | Falling, cars | X-ray first, then a cast | X-ray room, then any bed |
| Deep cut | Knives | Stitches | Any bed |
| Burn | Fire, explosions | Ointment | Any bed |
| Bruises | Fists | Bandage | Everywhere |

- The window can take the patient to the right room, if a bed is free there.
- On the street, **Stabilize** brings someone to 40 % with a first aid kit. The injuries stay until the hospital.
- Armor stops bullets and cuts on the chest.
- A dead player can be brought back in the first 5 minutes, unless they were shot in the head. The medic needs a medical bag, and an ambulance within 25 metres or the hospital around them. It doesn't always work the first time.
- The monitors at the beds show the heartbeat of who lies there.
- The computers of the hospital show the file of every patient: injuries, treatments, prescriptions, bills and notes.

### Medicine

| Medicine | Price | Doses | What it does |
|---|---|---|---|
| Painkillers | $30 | 6 | 5 % health, up to 70 % |
| Burn cream | $40 | 3 | Heals burns and gives 10 % health, up to 80 % |
| Antibiotics | $90 | 6 | 20 % health in one minute. Only with a prescription |
| Morphine | $150 | 3 | 25 % health at once, and broken legs don't stop you for two minutes. Only with a prescription |

A medic writes the prescription in the window of the patient. One prescription is one package. Take a dose by using it in your inventory.

### The fire station

Garage with three doors and room for six vehicles, reception with Jacob Greenaway, a locker room, dispatch, bedrooms, kitchen, gym, briefing room, a fire pole and a yard with a training tower. Visitors only get into the reception.

- **Alarm:** a burning vehicle or building, `/alarm`, or the red button in dispatch. The siren sounds, red lights flash, a voice says what burns and where, and the garage doors open.
- **Dispatch computer:** shows what burns and who is on duty, opens and closes the garage, talks on the radio.
- **Pole:** press E on the first floor to slide down.
- **Practice fires:** press E at the tower. Nobody dies in them.

### Setting up `/duty`

The gear isn't in the lockers, it comes from `/duty`. Allow the items and weapons for the faction with `/dutyadmin` first, then make the duty and its place in the faction menu: F3, tab **(Leader) Duty Settings**. **Manage Duty Perks** there decides who may use it.

| Place | Position | Interior, dimension | Radius |
|---|---|---|---|
| Lockers of the fire station | 1243.7, -1246.5, 13.6 | 0, 0 | 4 |
| Lockers of the hospital, first floor | 1136.4, -1367.7, 1021 | 3, 19 | 4 |

| For | Items and weapons |
|---|---|
| Firefighters | Gas Mask (26), Fire Axe (277), weapon Fire Extinguisher (42) with 800 ammo |
| Medics | First Aid Kit (70), the value is how often it works. Medical Bag (164), needed for the defibrillator |

### Fighting a fire

| Gear | Where it comes from | What it does |
|---|---|---|
| Fire suit | `/duty`: skin 277, 278 or 279 | Much less damage from flames |
| Mask | `/duty`: item 26, Gas Mask. Use it in the inventory to put it on | No damage from smoke |
| Fire axe | `/duty`: item 277, Fire Axe | Breaks open the locked door of a burning property, with E |
| Fire extinguisher | `/duty`: weapon 42 | For small fires |
| Fire hose | E at the back of a truck, or at one of the 48 hydrants | Hold the **left mouse button** to spray, **BACKSPACE** drops it |
| Ladder | E at the side of a truck | Put it against a wall of 1.6 to 6.6 metres, climb with E. It works for everyone |

A fire truck has two hoses. The hose is 45 metres long. The water cannon of the truck works on buildings too.

### `/housefire`

Look at a wall and type it, outside or inside of a property. The fire starts small, climbs the walls and spreads in about 5 minutes. The firefighters get the alarm and see it on the map.

- Small burns on up to 14 places, medium 32, large 60. There can be 6 fires at the same time.
- It goes out when everything is wet, or by itself after 40 minutes.
- Flames and smoke hurt everyone without gear, and can kill. Staff on admin duty aren't hurt.
- The walls stay black for ten minutes.

## City Hall

The inside of City Hall, behind a normal interior entrance. Two floors:

- **Ground floor:** the entrance hall with the big stairs, the counters, a waiting area, the courtroom and the press room.
- **Upstairs:** the council chamber, the offices with a meeting room, the secretary and the office of the mayor.

### Building it: `/setupcityhall`

| Command | What it does | Who |
|---|---|---|
| `/setupcityhall` | Makes the government property "City Hall" at the front door | Scripters |
| `/setupcityhall [property ID]` | Gives a government property that is there already the new inside | Scripters |

If there is a property at the front door already, the first command changes nothing. It tells you its ID, so you can use the second one. Where the entrance is can be changed with `/setintentrance`, like for any property.

The inside is number 175 in `/addint` and `/intlib`, so other properties can have it too. They get the rooms, but no doors, no people at the counters and no gavel. Those are only in the City Hall itself.

### What works in it

Stand near it and press **E**.

| Place | What it does | Who |
|---|---|---|
| Counter "Jobs", Jessie Smith | Opens the list of jobs | Everyone |
| Counter "ID cards", Ida Carder | Makes a new ID card for $5 | Everyone |
| Counter "City services" | For people of the Government, no NPC | Government |
| Doors of the courtroom, the press room and the secretary | Open for 6 seconds | Everyone |
| Doors of the council chamber, the offices and the mayor | Open for 6 seconds. From the inside everyone can open them | Government, staff on duty |
| Bench of the judge | A knock with the gavel that the whole building hears | Government, faction 50 (the court), staff on duty |

The big screen in the council chamber shows the money of the Government, the tax on goods, the tax on wages and the welfare, live. The same picture is in the meeting room and at the counter for city services.

## San Interglobal

The tower of SAN (faction 20) in Vinewood, in the place of the old TV studio. It has nine floors behind a normal interior entrance.

### Building it: `/setupsan`

| Command | What it does | Who |
|---|---|---|
| `/setupsan` | Builds the tower and makes a government property for the nine floors | Scripters |
| `/setupsan [property ID]` | The same, but with a property that is there already. Its door moves to the new entrance, and it gets the nine floors. | Scripters |
| `/setupsan reset` | Builds the maps, gates and the lift again. **Your own changes to them are lost then.** | Scripters |
| `/setupsan lift` | Only puts the lift back on its places. Maps and gates stay as they are. | Scripters |

If the old office is still there, the first command changes nothing. It tells you its ID, so you can use the second one.

After that you can change everything with `/mapeditor`, `/gates` and the elevator commands. The maps are called "San Interglobal exterior" and "San Interglobal interior". The walls and the big letters belong to the building and not to the maps, so the map editor can't move them.

### Outside

- **Car park:** a real basement that you drive into. The metal gate at the ramp goes down into the ground with `/gate`. The ramp has walls and a roof, so nobody can jump over it.
- **Helipads:** one on the tower and one on the studio building. The lift goes to both.
- **Garden** with a fountain and benches, a drive with flags, satellite dishes, and four places for the news vans.
- **Two big screens** show the news of SAN.

### Inside

One lift goes to all floors. Walk to it like to any other elevator.

| Floor | What is there |
|---|---|
| -1 | The basement car park |
| 1 | Lobby: the reception with Victoria Greene, waiting area and café |
| 2 | News studio, control center, talk show studio, weather studio, make-up, green room, server room |
| 3 | Newsroom, radio studio, recording, three editing rooms, photo studio, duty room, briefing room |
| 4 | Offices: advertising, finance, human resources, legal, marketing and IT, two meeting rooms and the canteen |
| 5 | Directors: the director, two vice directors, the secretary, the boardroom and the lounge |
| 6 | Conference Hall with 128 seats, a stage, translators, and light and sound |
| 7 | Ballroom, round |
| 8 | Vinewood Ballroom, big, with a round dance floor |
| 9 | Grand Ballroom, very big |
| 10 | Roof of the studio building, helipad 2 |
| 11 | Roof of the tower, helipad 1 |

- **Doors:** members of SAN open them with `/gate`. They close by themselves. The visitors can walk through the corridors, the lobby, the canteen and the ballrooms. For an event in the Conference Hall you can change who opens its doors with `/gates`.
- **Duty room:** it is only a room. Set up `/duty` there yourself.
- **Screens:** they show the news, the weather of the server, and the real prices of the stock exchange.

The inside is number 176 in `/addint` and `/intlib`, so other properties can have it too. They get the rooms, but no furniture, no doors and no lift.

## Verona Mall

The 14 rooms of the Verona Mall are real stores now: a faction runs the mall, players buy stores, and the signs, the map and the screens change with it.

### Who can use what

| What | How | Who |
|---|---|---|
| See all stores and let an arrow show the way | `/mall` | Everyone |
| Turn the music of the mall off or on, only for you | `/mallmusic` | Everyone |
| Look at and buy a luxury bag, with cash, bank or GCs | **E** at a bag or at the seller in a boutique | Everyone |
| See your bags, carry one, put it away, sell or give it | `/bags` | Everyone |
| See the bag of another player | Right click on them > **Look at the bag** | Everyone |
| Offer a bag to a customer, for 10% commission | **E** in a boutique > **Offer it to a customer** | Mall staff on duty |
| Change bag prices, bring out limited editions, see the sales | `/mallbags` | Mall leaders |
| Design, test and buy a car, with cash, bank or GCs | **E** at a car or at the seller of Premium Cars | Everyone |
| Go to your cars in the VIP garage | **E** at the lift of Premium Cars | Everybody with a car in it |
| Show a car to a customer, for 5% commission | **E** in Premium Cars > **Show it to a customer** | Mall staff on duty |
| Choose the cars of Premium Cars, their price, stock and place | `/mallcars` | Mall leaders |
| Buy a store | Answer the offer you get from the mall | Everyone |
| Name, sign, note, shutter and keys of a store, give it back | `/mall`, select the store | Owner of the store |
| Close or open the shutter at the door | `/shutter` next to the store | Everybody with a key |
| Sell a free store, keep it for the mall, take one back | `/mall`, select the store | Mall leaders |
| Load new logos and adverts | `/mallpictures` | Mall leaders |
| Choose the faction that runs the mall | `/setmallfaction [faction ID]`, 0 for none | Lead Admin and higher, scripters |

Mall leaders are the leaders of the mall's faction, its members with the permission **Manage interiors**, and Senior Admin and higher and scripters.

### Setting it up

1. Make the faction for the mall in `/factions`, for example with the ID 30.
2. Type `/setmallfaction` and its ID.
3. Put your logos and adverts in the folder, see below. This can wait: until then the mall shows written names and adverts of its own.

### The stores

| Store | What |
|---|---|
| 1, 2 | Prada and Kate Spade, downstairs |
| 3, 4, 5, 6, 8, 9 | Stores for players, downstairs |
| 7 | Premium Cars, downstairs |
| 10 | YSL, downstairs |
| 11, 12, 13, 14 | Louis Vuitton, Gucci, Chanel and Hermes, upstairs |

The boutiques and Premium Cars always belong to the mall.

### Premium Cars

**For the leaders:** type `/mallcars`, click **Add a car...**, choose one from the vehicle library and type the price and the stock. Cars with your own model (Modloader) are at the top.

- A car that is sold here leaves the other dealers. When you stop selling it, it goes back there with its old price and stock.
- Five cars stand in the showroom. Choose the place of a car, or leave it on **Automatic**.
- Body parts of the game may not fit a Modloader car. Untick **Has body parts** if they look wrong.
- The price and the stock are the same as in `/vehlib`. A car must be enabled there.
- The mall gets 20% of what customers pay. If the staff has shown them the car, 5% of the price goes to the staff out of that.

**For customers:** press **E** at a car. Turn it with the mouse, zoom with the wheel, and choose the design. The price changes right away.

| Part of the design | Price |
|---|---|
| Two colors | Free |
| Wheels | $2,500 |
| Body parts | $800 to $4,000 each |
| Tinted windows | $3,500 |
| Color of the headlights | $1,500 |
| Own number plate | $5,000 |
| Engine, turbo, brakes, tires | GCs, the same as in the tuning shop |

- **Test drive:** 3 minutes for $250 in cash, on the street behind the mall. Backspace ends it. Your design is still there when you come back.
- **After buying** you are in the VIP garage with your car. Only you see your own cars there, and there is room for three.
- `K` opens the car, `J` starts the engine and `G` is the handbrake. Drive to the roller door to get out on the street.
- Then use `/park` where the car should stand. Until you do that, it keeps its place in the garage and comes back there when it's respawned.

The prices of the parts are in `mods/mall/g_mall_cars.lua`.

### Selling a store

1. Stand near the buyer, open `/mall`, select a free store and click **Sell it**. For yourself, tick **I buy it myself**.
2. Type the price. 0 is a gift.
3. The buyer gets a window and pays in cash or by bank within 60 seconds. The money goes to the bank of the mall's faction. The buyer gets a key.

**The mall keeps it** is for a store the faction runs itself. The income of its shops goes to the faction.

**Take it back** and **Give it back** make a store free again: the name, the keys and the stock are gone. There is no money back. Shop workers in it stay, delete them with `/delshop`.

### Shops in a store

- Stand in the room and make the worker with `/makeshop`, like in a business. The type 17 (custom shop) works too.
- In a store with an owner the worker needs stock, and the owner orders it in the window of the shop as always. The stock belongs to the store, not to the worker.
- In a free store a worker sells without stock and nobody earns from it, like a shop on the street.
- The shutter closes the door. Who is still inside can walk out through it. It doesn't stop the shop from working.

### Logos and adverts

The folder is `mods/mall/pictures`. The pictures in it are not in Git, so the real logos never get to GitHub. After you put a picture there, type `/mallpictures`.

| File name | Where | Good size |
|---|---|---|
| `louis-vuitton`, `gucci`, `chanel`, `hermes`, `prada`, `kate-spade`, `ysl`, `premium-cars` | The sign over the door | 1000 x 125, other shapes are centered |
| `store-3` to `store-9` | The sign of a player store, by its number | 1000 x 125 |
| `screen-1` to `screen-12` | The big screens, a new one every 9 seconds | 1920 x 1080 |
| `poster-1` to `poster-12` | The posters, a new one every 40 seconds | 1024 x 1536 |

- The files are `.png` or `.jpg` and at most 2 MB. The game says so when one is too big or isn't a real picture.
- A logo with a transparent background gets a white or a black sign, whatever it is better to see on.
- As soon as there is one `screen-` picture, the screens only show yours. The same goes for the posters.

## Strobe lights

The blinking lights on police, fire, medical and similar vehicles. A short tap on the horn turns them on and off.

### Who can use what

| Role | `/managestrobelights` |
|---|:---:|
| Scripter | Yes |
| Trial Scripter | No |
| Everyone else, including admins and all factions | No |

### `/managestrobelights`

**Access:** Scripter (not Trial Scripter)

Opens an editor for the lights of the vehicle you are driving. The vehicle is held in place while the editor is open. Changes are saved for **every vehicle of that model**, and other players see them as soon as you save.

**Moving around**

| Control | What it does |
|---|---|
| Drag a coloured arrow | Moves the selected light left / right, front / back or up / down |
| Click a numbered light | Selects it |
| Hold right mouse and move | Turns the camera around the vehicle |
| Mouse wheel | Zooms in and out |

**The panel**

| Part | What it does |
|---|---|
| Light set (top) | Chooses which set you are editing, see below |
| Add | Adds a light in the middle of the roof (up to 24 lights per set) |
| Copy / Mirror | Copies the selected light, or copies it to the other side of the vehicle |
| Delete | Removes the selected light |
| - and + | Moves the light by 1 cm, or 10 cm with Shift held. You can also type the position. |
| Red, Blue, White, Amber, Other | Sets the colour. **Other** opens a colour picker. |
| Pattern | Blink, Double flash, Triple flash, Fast strobe, Cop strobe, Fade in and out, or Always on. **Cop strobe** gives quick dim flashes with a bright one at irregular moments: pop pop pop POP pop pop POP. |
| For all | Gives every light in the set the same pattern as the selected light |
| Brightness, Size | How strong and how large the glow is |
| Cycle time | How long one round of the pattern takes. Lower is faster. |
| Start delay | Makes a light start later in the round. Give one light 0% and another 50% to make them take turns. |
| Randomize timing of all lights | Gives every light in the set its own random cycle time and start delay, so they stop blinking together. Click again for a different result. |
| Save | Saves every set you changed |
| Reset | Puts the selected set back to the server's original lights. Click twice to confirm. |
| Close | Closes the editor. With unsaved changes, click twice to discard them. |

**Light sets**

| Set | When a vehicle uses it |
|---|---|
| Built in | No strobe item inside. Only available for police, fire, medical, tow and similar vehicles. |
| With Emergency Light Strobes | The Emergency Light Strobes item is inside the vehicle |
| With Orange Light Strobes | The Orange Light Strobes item is inside the vehicle |

A normal car, such as a Sultan or a Huntley, only blinks with one of the two items inside. The lights change as soon as you put an item in or take it out. With both items inside, a normal car uses the Emergency set.

## Gates

Gates, barriers and doors that open and close. Staff place them in a 3D editor, and players open them.

### Who can use what

| Role | `/gates`, `/newgate`, `/editgate`, `/delgate`, `/gotogate`, `/nearbygates` | `/gate` |
|---|:---:|:---:|
| Trial Admin and up | Yes | Yes |
| Scripter and Trial Scripter | Yes | Yes |
| Mapping team | Yes | Yes |
| Everyone else | No | Yes |

### Commands

| Command | What it does |
|---|---|
| `/gate [code]` | Opens or closes the gates you are close enough to. The code is only needed for gates with a password or keypad code. Clicking a gate does the same without a code. |
| `/newgate` | Opens the 3D editor with a new gate in front of you |
| `/editgate [ID]` | Opens the 3D editor for a gate. Without an ID it takes the nearest one, up to 30 metres away. |
| `/gates` | Lists every gate, nearest first, with a search box. Double-click one to edit it, or press Duplicate to copy it. |
| `/gotogate [ID]` | Teleports you to a gate |
| `/nearbygates` | Shows the IDs of the gates within 10 metres |
| `/delgate [ID]` | Deletes a gate for good, without asking again |

### The 3D editor

You see two gates: one closed and one open. The one you are editing is solid, the other one see-through. Other players notice nothing until you save.

| Outline | What it shows |
|---|---|
| White | The closed gate |
| Green | The open gate. It also shows through the ground and walls, for example when the gate sinks away. |
| Yellow | Keeps moving from closed to open, to show the way the gate goes |

**Mouse**

| Action | What it does |
|---|---|
| Drag an arrow | Moves the gate sideways, forward or up |
| Drag a ring | Turns or tilts the gate. Hold Shift to turn in steps of 15 degrees. |
| Drag a red square | Changes how far away the gate can be opened |
| Click the Closed or Open sign | Chooses which position you are editing |
| Hold the right button / wheel | Turns the camera / zooms |

**Camera keys**

| Key | What it does |
|---|---|
| W, A, S, D | Moves the camera slowly, up to 100 metres from the gate |
| E / Q | Moves the camera up / down |
| Shift | Hold it to move faster |
| Home | Goes back to the gate |

If you were typing in the panel, click in the world first, so that the keys move the camera again.

**Panel**

| Control | What it does |
|---|---|
| Choose... | Opens the model list: gates, barriers, garage doors, doors and fences. A click shows the model right away. Any other object works by typing its ID. |
| Closed position / Open position | Chooses which position you are editing. The open position moves along with the closed one. |
| Move / Turn | Switches between arrows and rings |
| Slide, Up, Down, Swing, Tilt | Fills in the open position for you. Click Slide, Swing or Tilt again for the other direction. |
| - and + | Moves by 5 cm or turns by 1 degree. With Shift held: 50 cm or 15 degrees. You can also type the number. |
| Opens for | Who can open the gate, see below |
| On foot / In a car | How far away the gate can be opened, shown as the two red zones. 0 turns that off. |
| Opening time | How long the gate takes to open or close |
| Closes after | Closes the gate by itself after this time. "Never" keeps it open until someone closes it. |
| Sound, Description | The sound it makes, and a note for staff |
| Test | Opens and closes the gate for you only |
| Save | Saves the gate and closes the editor |

The red zones are measured from the middle of the closed gate, and stay there while it is open.

**Duplicate**

Select a gate in `/gates` and press Duplicate. The 3D editor opens with a copy that has all the same settings, including the way it opens and who can open it. The original doesn't change, and the copy only exists once you press Save.

- **Within 20 metres of the gate:** the copy starts right next to it, in line, at the same height and turned the same way.
- **Farther away, or in another interior or dimension:** the copy starts in front of you. So you can also stand where you want the copy, and then duplicate any gate from the list.

**Opens for**

| Type | What to fill in |
|---|---|
| Everyone | Nothing |
| Password, Keypad code | The code. Players type `/gate` followed by the code. |
| Item | One or more item IDs, separated by spaces. Any of them opens the gate. |
| Item with value | The item ID, a space, and the value |
| Faction | One or more faction IDs, separated by spaces |
| Vehicle key | One or more vehicle IDs, separated by spaces. Works for people with the key and the vehicle's faction. |
| Keycard | The card's code, exactly as on the keycard |
| Query string | A combined condition, for scripters |
| Zone trigger | Does not work: a gate with this type never opens |

## Map editor

Builds maps inside the game with a free camera: place objects, remove buildings of the game, save it all as a map, and turn maps on and off.

### Who can use what

| Role | `/mapeditor` |
|---|:---:|
| Scripter | Yes |
| Trial Scripter | No |
| Everyone else, including admins and the mapping team | No |

### `/mapeditor`

Opens the list of all maps, including the ones from `/maps`. You must be on foot.

| Button | What it does |
|---|---|
| New map | Starts the editor with an empty map |
| Open | Opens the selected map in the editor. Double-clicking it does the same. Only one scripter can have a map open at a time. |
| Turn on / Turn off | Shows the map to everyone, or takes it away again. Removed buildings come back when it's off. A map that is on stays on after a server restart. |
| Delete | Deletes the map for good. Click twice to confirm. |
| Continue / Throw away | Only shown when unsaved changes were kept, for example after a crash |

Only you see what you change until you save. **Saving a map that is on shows the changes to everyone right away.** While you build, your character stays where it is, frozen and safe from damage.

A map in another interior or dimension can only be opened while you are there. A map can have up to 5000 objects and removed buildings.

**Camera**

| Key | What it does |
|---|---|
| W, A, S, D | Fly |
| Q / E | Down / up |
| Shift / Alt | Faster / slower |
| Hold right mouse button | Looks around |
| Mouse wheel | Closer / further |
| Home | Goes to what is selected |

**Building**

| Key | What it does |
|---|---|
| Click | Selects an object or a building |
| Ctrl+click | Adds an object to the selection, or takes it out |
| Drag a box | Selects all objects in it |
| Drag an arrow or a ring | Moves or turns what is selected |
| Drag a selected object | Moves it over the ground |
| 1 / 2 | Switches to moving / turning |
| Delete | Deletes objects, removes a building, or brings a removed one back |
| Ctrl+C, Ctrl+V | Copies. Works on buildings of the game too. |
| Ctrl+Z, Ctrl+Y | Undo, redo |
| Ctrl+S | Saves |
| Hold Alt while dragging | Ignores the fixed steps and the edges |

**Panel**

| Control | What it does |
|---|---|
| Objects | The list of over 7500 objects. Search by name, ID or category, click one, and then click where it should stand. The wheel turns it, Shift+click keeps placing more, and a right click stops. |
| Selected | Position, rotation, size and transparency, and whether players can walk through it. The size only changes how it looks, not where players bump into it. |
| Removed | The buildings this map removes. They have a red cross in the world. |
| Arrows follow | Whether the arrows and rings point along the map or along the object |
| Steps | The fixed steps for moving and turning |
| Line up the edges | Lets objects click into place next to each other, without gaps |

An object of another map can be copied, but only changed by opening its own map. The panel shows which map that is.

### Ready-made maps

Maps that come with the server are at the top of the list, with the status "Ready-made". Opening one starts a new map with everything in it. Look around, change what you like, and press Save, or Turn on to save it and show it to everyone. The ready-made one stays in the list, and yours gets a row of its own.

| Map | Where to open it | What's in it |
|---|---|---|
| LSPD interior (modern) | In the LSPD: interior 6, dimension 6 | 261 objects. Lobby with security check, dispatch desk, detectives' office, boss office, briefing room, armory, interrogation room behind glass, break room, lockers, and furnished cells. It takes away 34 old desks, chairs, cabinets and boards of the game. |
| City Hall exterior | Outside at City Hall: interior 0, dimension 0 | 362 objects. Parking lot with 48 public and 32 staff spaces, guard huts, a helipad and a terrace on the roof, press desk with flags and speakers, fountains, gardens, a monument, phones, food carts and a bus stop. It takes away the shops behind City Hall and what stood around them (28 things). |
| Federal Prison exterior | At the prison: interior 0, dimension 0 | 139 objects, 57 taken away. Use `/setupprison` instead, it also places the gates. See [Federal Prison](#federal-prison). |
| Federal Prison interior | In the prison: interior 2, dimension 18 | 637 objects, 168 taken away. The same. |
| All Saints Hospital interior | In the hospital: interior 3, dimension 19 | 148 objects. Use `/setuplses` instead, it also places the gates and elevators. See [Hospital and fire station](#hospital-and-fire-station). |
| All Saints Hospital exterior | At the hospital: interior 0, dimension 0 | 36 objects. The same. |
| LSFD Fire Station | At the station: interior 0, dimension 0 | 143 objects. The same. |
| San Interglobal exterior | Outside at the tower: interior 0, dimension 0 | 129 objects. Use `/setupsan` instead, it also builds the tower and places the gates and the lift. See [San Interglobal](#san-interglobal). |
| San Interglobal interior | On the nine floors: interior 3, dimension = the ID of the property | 1798 objects. The same. |
| Strike & Cue | In the hall: interior 3, dimension 19100 | 56 objects. Use `/setuphall` instead, it also places the door. See [Strike & Cue](#strike--cue-pool-bowling-and-arcade). |

About the LSPD map:

- **The boss office has no door in the game.** The map adds one on both sides and closes the room with four walls that players can't see. They look like faint fences in the editor. To make the door work, do this once: `/setxyz 236.1 71.2 1005.1` (in front of the door), `/adde`, `/setxyz 236.1 69 1005.1` (inside the office), `/adde`. After that, F takes players in and out.
- The weapons in the armory are only for looks.
- The old furniture disappears in every dimension of this interior, but the new furniture is only in dimension 6.

About the City Hall map:

- **The shops behind City Hall disappear.** If there are interiors with an entrance in those shops, move them first with `/setintentrance`. If not, their markers stand in the parking lot.
- **Helipad:** the door on the roof is only for looks, so make an elevator. Outside, type `/setxyz 1436.6 -1790.2 33.4`, then `/adde`. Type `/setxyz 1481.5 -1764 18.8` to get down to the front door, go inside, stand where the elevator should be (at the end of a gallery upstairs is a good place), and type `/adde` again.
- **Roof terrace:** the same, with `/setxyz 1527.1 -1790.2 33.4` for the first point.
- **Barrier of the staff parking:** the two orange posts are in the map, the arm is not, so that it can open. Make it with `/newgate`: model 968, closed position X 1558.604, Y -1845.05, Z 13.28 and turn 0, 270, 90. For the open position, turn 0, 0, 90. For "Opens for", choose Faction and type 3, the Government.
- The public part has a way in on the west side and a way out to the south road. A fence keeps the staff part apart.
- The guard huts can't be entered. The microphones, cameras and food carts are only for looks.
- Newspaper boxes, lamps and signs can be knocked over by cars, like the ones in the city.

## Making factions

Makes a new faction and lets you choose its ID.

**Access:** `/factions` opens for Trial Admin and higher, Supporter, Scripter and the Faction Team. Only Lead Admin and higher and the leaders of the Faction Team can make, change or delete a faction.

1. Type `/factions` and click **Create Faction**.
2. Fill in the name and the type.
3. Type the **Faction ID**, or leave the box empty for the next free ID.
4. Click **Submit**.

The text next to the box tells you about the ID:

| Text | Meaning |
|---|---|
| Free | Nobody uses it |
| Reserved for ... | The scripts use this ID for a certain faction. Click **Submit** a second time if you are making that faction. |
| Taken by ... | A faction already has it. It can't be used. |
| Automatic: ID ... | The box is empty. The faction gets this ID. Reserved IDs are left out. |

- An ID is a whole number from 1 to 999. It can't be changed later.
- The scripts look at the ID, not at the name. The faction for the news must have ID 20, but you can name it as you like.
- Three names must stay exactly the same, or some money doesn't arrive: `Government of Los Santos`, `Los Santos Police Department` and `San Andreas Public Transport`.

### Reserved IDs

| ID | For | What the scripts use it for |
|---|---|---|
| 1 | Los Santos Police Department | All police systems |
| 2 | Los Santos Emergency Services | Medics, firefighters and the hospital |
| 3 | Government of Los Santos | Taxes, the casino, the Fun Pier, Strike & Cue, the golf club and the observatory |
| 4 | Bureau of Traffic Services | Towing, the impound and repairs |
| 5 | An old faction without a name | Pay 'n' Spray bills go to the faction |
| 15 | The Sheriff's Department | The look of its cars |
| 17 | Bank of Los Santos | Phone number 2500 and its ID card |
| 20 | San Andreas Network | News, adverts, auctions, the TV camera and the photographer job |
| 42 | A second towing faction | Messages about towed vehicles |
| 45 | An old police faction | Blips and speedcams |
| 47 | Los Santos International Airport | Airport gates, pilot licenses and the air radio |
| 50 | Superior Court of San Andreas | Gun licenses, its impound and the police computer |
| 54 | An old prison faction | Messages of the prison |
| 59 | The highway patrol | Gun licenses, toll booths and radio codes |
| 64 | San Andreas Public Transport | The bus lines |
| 69 | An old city department | The department radio |
| 74 | JGC | Importing cargo and roadblocks |
| 78 | RPMF Incorporated | Its ID card |
| 81 | United States Marine Corps | Work in the prison and the department radio |
| 83 | Duffy | Roadblocks |
| 84 | Department of Corrections | Its ID card |
| 86 | National Park Service | Its ID card |
| 87 | The toll company | Closing toll booths |
| 91 | Astro Corporation | Its ID card |
| 93 | Lamborghini Automotive | Its ID card |
| 99 | Legal Corporation | Its ID card |
| 101 | Sharp Towing | Its ID card |
| 104 | SL Incorporated | Importing cargo |
| 130 | LSMA | The speakers at the desert drag strip |
| 134 | St John Ambulance | The department radio and its ID card |
| 142 | The County Sheriff's Department | Phone number 311 and the department radio |
| 145 | San Andreas Action News | Its ID card |
| 147 | Dinoco | Making its own goods |
| 159 | Western Solutions LLC | Making its own goods |
| 164 | All Saints Hospital | Medic tools and the medical radio |
| 172 | Pizza Stack | Its ID card |
| 210 | Red Rose Funeral Home | Its ID card |
| 212 | Sparta Inc. | Making its own goods |

The list is in `factions/g_faction_ids.lua`. Add a line there when a script gets a new fixed ID.

## Making properties

### `/addint` or `/intlib [interior ID]`

Opens the interior library: the photos of all interiors. Stand where the entrance should be, choose a photo, the type, a price and a name, and click **Make the property here**.

**Access:** Trial Admin and higher, Mapping Team. The same for the other commands here.

| What | How |
|---|---|
| Find an interior | Type a word (house, casino, 24/7) or its number, or choose a group on the left |
| Next interior | Arrow keys |
| Open it with one interior already chosen | `/addint 80` or `/intlib 80` |
| A building that you can walk into, like the mansion | **House with real rooms** on the left |
| Close | Esc |

- The old way still works: `/addint [interior ID] [type] [price] [name]`. Types: 0 = house, 1 = business, 2 = government, 3 = for rent, 4 = house (real rooms).
- `/addnewint` makes a small garage for $8,000 at once.
- 9 interiors have no photo: 4, 7, 16, 34, 47, 145, 170, 171 and 173. How to add your own photo is in `[interior]/interior_system/library/pictures/README.txt`.
- The photos are from the [Interior Library](https://ultimate-roleplay.fandom.com/wiki/Interior_Library) of the Ultimate Roleplay Wiki (CC BY-SA). The "for sale" sign at a property shows them too.

### `/dupeint [property ID]`

Makes a copy of a property where you stand, for example for many equal flats in one building. A window asks for the name of the new one. Enter makes the copy, Esc closes the window. `/nearbyints` shows the IDs of the properties near you.

| Copied | Not copied |
|---|---|
| Type, price, interior and spawn point | Owner and keys, the new one is for sale |
| Own objects and textures inside, also from the map editor | Items, safe, keypad lock, address |
| Settings (`/intsettings`) and whether the furniture is on | Elevators, gates, NPCs and shops |

## Vehicle library

`/vehlib` shows all vehicles of the server: the list on the left, the chosen one in 3D on the right.

**Access:** Trial Admin and higher, Supporters, scripters, the Vehicle Team. Buttons that your rank can't use are grey.

| What | How |
|---|---|
| Find a vehicle | Type a part of the name, the year, the shop, the ID or the notes. The list changes while you type. |
| Show only some | **All**, **Enabled**, **Off**, **Modloader** (has an own model) |
| Find vehicles that have no entry yet | **Not registered** shows the vehicles of the game without an entry, together with **Modloader** only those with an own model. Choose one, click **Register** (Vehicle Consultant, Lead Admin and higher), then **Handling** |
| Find vehicles that no dealer sells yet | **Not in a shop**. Works together with the other filters, such as **Modloader**. A second click turns it off |
| Find entries that are there twice | **Duplicates** (the same name) or **Same GTA model** (they look the same in the game). They stand next to each other, with their ID and how many of them are on the server |
| Sort | The list on the right of these buttons |
| Next or previous vehicle | Arrow keys up and down |
| Turn and zoom | Drag with the mouse, mouse wheel |
| Add, change or copy a vehicle | **+ New vehicle**, **Edit**, **Copy** (Vehicle Consultant, Lead Admin and higher) |
| Choose what the car dealers sell | **Dealerships** (Vehicle Consultant, Lead Admin and higher) |
| See who changed the handling | **Handling history**: every saved change with the name, the date and the values before and after. **Only vehicle #...** is a change of one single vehicle (`/editveh`) |
| Put number plates on a vehicle that has none | **Plates** (Vehicle Consultant, Lead Admin and higher) |
| Put the cars of the dealers there again | **Restart shops** |
| Close | Esc |

The customers of the other car dealers see the same window, but only with what is in stock there.

### Vehicles of /makecivveh

`/makecivveh [model] [color] [color] [job ID, -1 = none] [ID in /vehlib, optional]` makes a permanent vehicle that belongs to nobody, for example for a job (Trial Admin and higher). It has the name, the doors and the handling of its entry in `/vehlib`.

- Without an ID it uses the oldest enabled entry of this model. The chat tells you which one, and the IDs of the others.
- A model without an enabled entry has the normal name and handling. As soon as you register it in `/vehlib`, all these vehicles use the new entry, also those that are already in the city.
- The price of the entry isn't used, so repairs cost the workers the same as before.

### Number plates

Some Modloader vehicles have no number plate. Choose the vehicle in `/vehlib` and click **Plates**, put the plate where it belongs and save. From then on every vehicle of this model has it, and it shows the real number of each vehicle, for all players. A plate that was taken off (`/togplate`) isn't shown.

| What | How |
|---|---|
| Rear or front | The two buttons at the top. **There is a plate here** turns this side on or off |
| Move it | Pull the plate with the mouse, or use the arrow keys. Page Up and Page Down move it out and in. Shift is faster, Ctrl is slower |
| Move it in or out with the mouse | **From the side**, then pull the plate |
| Fine steps | **-** and **+**, hold them to go on. Or pull on the number between them |
| Slanted boot or bumper | **Lean back** and **Turn** |
| Long European plate | **Shape**: **Long and flat** |
| It opens with the boot, or falls off with the bumper | **Moves with**: **Boot lid** or **Bumper** |
| Remove it again | Turn off **There is a plate here** for both sides and save |

A player who has turned off the mod in the F4 window sees the normal vehicle with its own plate.

### Dealerships

**Dealerships** in `/vehlib` opens a window with all car dealers next to each other. On the left are the vehicles that nobody sells. The vehicle that you hold or point at turns in 3D.

| What | How |
|---|---|
| Sell a vehicle at a dealer | Drag it from the left to the dealer, type the price, Enter |
| Move it to another dealer | Drag it from one dealer to the other |
| Change the price, the stock or the chance | Click on the vehicle at the dealer. **-10%** to **+10%** change the price |
| Take it out of the shop | Drag it to the left, or click on it and choose **Take it out** |
| Go back one step | **Undo** |
| Find a vehicle | Search, **Not for sale** or **All**, and the kind: cars, motorcycles, boats and so on |

- Every change is saved right away. The vehicles that stand at the dealers change when the shops restart: with **Restart shops** (Lead Admin and higher), or by itself every 10 minutes. Premium Cars in the mall changes at once.
- The boat shop sells only boats, and nobody else sells them. Premium Cars sells only cars and motorcycles. This is `types` in `carshop-system/g_shops.lua`.
- The higher the **chance**, the more often a vehicle stands at the dealer. With 0 it never does.
- A vehicle that was off is turned on when you give it to a dealer.

## Making vehicles

Makes a vehicle that stays on the server, for a player or for a faction.

**Access:** Admin and higher, Lead Scripter, Vehicle Consultant. Others can open `/vehlib`, but the button is grey for them.

| How | What to do |
|---|---|
| With a window | `/vehlib`, choose the vehicle in the list, then click **Make Vehicle** |
| With a command | `/makeveh [library ID] [color] [color] [owner] [faction 0/1] [price] [tint 0/1]` |

### The window

| Part | What it does |
|---|---|
| For a player / For a faction | Chooses which owners are in the list. Only players who are in the game now can get a vehicle. |
| Search | Finds an owner by name or ID |
| Color 1 / Color 2 | Click one of them, then click a color. The vehicle on the right shows it. The number is the same as in `/makeveh`. |
| Price | The shop price at first. It is taken from the money of the player or from the bank of the faction. 0 is for free. |
| Tinted windows | Makes the windows dark |
| Make vehicle | Makes it. The vehicle appears next to you. A player gets the key, and the vehicle is locked at first. |

- The line above the buttons says who pays and how much, before you click.
- If the owner doesn't have enough money or has too many vehicles, nothing is made. The reason is in the chat.
- A vehicle that isn't enabled in the library gets the name and the handling of the normal game. The window warns you.
- In `/makeveh`, the price -1 is the shop price.

### `/dupveh [vehicle ID]`

**Access:** the same as `/makeveh`

Makes a copy of a vehicle that is already on the server. The copy appears next to you, locked and with the engine off. It costs nothing.

| What | In the copy |
|---|---|
| Owner or faction, colors, paintjob, parts, tint, tuning, own handling and name, descriptions, fuel, damage, distance | The same |
| Sirens, strobe lights, dash cam, ANPR, tracker, alarm, radar detector, toll pass | Copied too |
| Number plate | New and random |
| Weapons, money and all other items inside | Not copied |

- The owner gets a key. If they are not in the game, the key is there at their next login.
- An impounded or stolen vehicle can be copied. The copy is not impounded or stolen.
- If the owner is in the game and has too many vehicles, no copy is made.
- Temporary vehicles (with a minus in the ID) can't be copied.

## Handling

Makes a vehicle drive the way you want. The car can drive itself, measure how fast it is, and find the right values.

### Who can use what

| Role | Open the handling editor | Try tuning parts | Change and save handling | Load default |
|---|:---:|:---:|:---:|:---:|
| Vehicle Consultant, Admin and higher | Yes | Yes | Yes | Yes |
| Vehicle Team member | Yes | Yes | No | Yes |
| Trial Admin | Yes | Yes | No | No |
| Everyone else | No | No | No | No |

### How to open it

- **All vehicles of one kind:** `/vehlib`, choose the vehicle, then click **Handling**. You get a test car on the runway of the Los Santos airport.
- **Only one vehicle:** sit in it, use `/editveh`, then click **Unique Handling**. Only Vehicle Consultants and Lead Admins can do this. The car can't drive itself then, but everything else works.

Press M for the mouse, and M again to drive.

### The tabs

**Auto-tune**

Type the results you want, then press **Find handling**. The car drives itself, changes several values at once and measures again, until the results fit.

| Result | What it means |
|---|---|
| 0 to 100 km/h | Seconds from standing still |
| Top speed | On a flat road |
| Braking from 100 | Metres until the car stands still |
| Cornering grip | How hard the car can turn at 80 km/h. Higher is more grip. |

- **Measure this car** only shows what the car does now. Do this first: cars in GTA are much quicker and grip much more than real ones.
- An empty box means that this result may change. Without a wanted top speed, the top speed stays about the same.
- **Backspace** stops it. The handling is then as it was before.
- It works for cars and trucks, not for bikes, boats and aircraft.

**Feel**

Drive, then click what is wrong, such as "Slides too much" or "Rolls over". Each click changes the values that belong to it by a small step.

**Tuning**

Puts the parts of the tuning shop on the car, to feel how it drives with them. The part in green is the one that is chosen.

- **Best parts** chooses the best part of every row. **Take them off** and **Put them on** switch all chosen parts at once. While driving, the key **;** does the same.
- **Measure with and without parts** lets the car drive itself two times and shows both results next to each other.
- **The parts are only for trying.** "Save to database" always saves the handling without them, and they are gone when you close the editor.
- All other tabs work while the parts are on. The numbers in "Values" are the ones without parts.
- **Find handling** takes the parts off while it looks, and puts them on again after it.

**Compare**

**Keep this version** remembers how the car is now. While driving, **[** and **]** switch between the kept versions. They are gone when you close the editor.

**Values**

All values one by one, with a slider, - and + (with Shift for big steps), or by typing the number.

### The buttons

| Button | What it does |
|---|---|
| Undo / Redo | Takes back your changes one by one, or does them again |
| Load default | Gives the test car the normal handling of the game |
| Reset | Only for one vehicle: deletes its own saved handling. Needs a second click. |
| Save to database | Saves the handling. Until then, only the car you are in has it. |

## Vehicle tuning

Players buy parts for their own vehicle in the tuning shop with GameCoins. Staff can change the parts of any vehicle for free with **ADM: Tuning**.

### Who can use what

| Role | Tuning shop | ADM: Tuning |
|---|:---:|:---:|
| Trial Admin and higher, on duty | Own vehicles | Yes |
| Scripter, on duty | Own vehicles | Yes |
| Everyone else | Own vehicles. Leaders of a faction can upgrade its vehicles too. | No |

### ADM: Tuning

1. Go on duty.
2. Press **M** and right-click the vehicle. You have to stand next to it or sit in it.
3. Choose **ADM: Tuning**.

- The part in green is what the vehicle has now. **One click on another part puts it on at once.** It works in both directions, also back to stock.
- **Best parts** puts on the best part of every row. **All stock** takes everything off and asks for a second click.
- It costs nothing. Nobody gets GameCoins back for a part that you take off, also not if the owner has paid for it.
- An engine that isn't faster than the vehicle already is can't be chosen, the same as in the shop.
- It works for cars, trucks, bikes and quads, also for temporary vehicles from `/veh`. Those lose their parts when they are deleted.
- Every change is in the vehicle history (`/checkveh`) and in the staff logs, with what was on the vehicle before.
- To only try parts, use the **Tuning** tab in the handling editor. See [Handling](#handling).

### The parts

| | Best | Middle | First | Without |
|---|---|---|---|---|
| **Engine** | V12, 220 km/h, 200 GCs | V8, 160 km/h, 150 GCs | V6, 120 km/h, 100 GCs | Stock |
| **Turbo** | Turbo Charger, 250 GCs | Twin Turbo, 200 GCs | Turbo, 150 GCs | None |
| **Brakes** | Brembo, 100 GCs | Wilwood, 80 GCs | EBC, 50 GCs | Stock |
| **Tires** | Toyo, 150 GCs | Yokohama, 120 GCs | Kumho, 60 GCs | Stock |

The speed of an engine is the limit before it overheats.

## Elevators

Two connected markers. Pressing F at one brings you to the other.

### Who can use what

| Role | `/adde`, `/addev`, `/dele`, `/nearbye` | `/adde2`, `/togglee`, `/delnearbye` |
|---|:---:|:---:|
| Trial Admin and up | Yes | Yes |
| Supporter and up | Yes | Yes |
| Scripter and Trial Scripter | Yes | No |
| Everyone else | No | No |

### Commands

| Command | What it does |
|---|---|
| `/adde` | Makes an elevator for players on foot. Type it at the first point, go to the second point, and type it again. |
| `/addev` | The same, but only for vehicles. It works from inside a vehicle and on foot. |
| `/adde 1`, `/addev 1` | At the second point: makes it one-way, from the first point to the second |
| `/adde abort`, `/addev abort` | Forgets the first point |
| `/adde2 [player]` | Makes an elevator for players on foot between you and another player |
| `/nearbye` | Shows the IDs of the elevators within 11 metres |
| `/dele [ID]` | Deletes an elevator |
| `/delnearbye` | Deletes every elevator within 11 metres |
| `/togglee [ID]` | Turns an elevator off, or on again |

### Vehicle elevators

- **Direction:** vehicles come out at each point facing the way you faced when you typed `/addev` there.
- **Using it:** drive up until the vehicle touches the marker and press F. Only the driver can do this, and the passengers come along.
- While the vehicle touches the marker, F uses the elevator and doesn't let you get out.
- A trailer or a towed vehicle can stay behind.

### The elevator remote

You get one for every elevator you make. Use it from your inventory within 6 metres of a marker to switch who can use the elevator: only players on foot, players and vehicles, only vehicles, or nobody.

## Hunger and thirst

Every character has a Hunger and a Thirst percentage, shown at the top left next to the health. 100% is full, 0% is empty. They are saved per character.

### Who can use what

| Role | `/sethunger` | `/setthirst` |
|---|:---:|:---:|
| Scripter | Yes | Yes |
| Trial Scripter | No | No |
| Everyone else, including admins | No | No |

### Commands

| Command | What it does |
|---|---|
| `/sethunger [player] [0-100]` | Changes the hunger of a player |
| `/setthirst [player] [0-100]` | Changes the thirst of a player |
| `/sethunger [0-100]`, `/setthirst [0-100]` | Changes your own |

Go off staff duty to try it on yourself: staff on duty don't notice hunger and thirst.

### How it works

- **Speed:** a full Hunger lasts 3 hours of playing and a full Thirst 2 hours. Sprinting uses extra thirst, about 7.5% per minute.
- **Paused:** nothing goes down while offline, dead, AFK, in admin jail or on staff duty.
- **Hunger at 20% or lower:** the vision fades out and in again. The lower the hunger, the darker, longer and more often. At 0% it is almost black for a moment, about every 6 seconds. Nothing else happens.
- **Thirst:** decides how long someone can sprint before they are tired: about 2 minutes at 100%, 1 minute at 50% and 5 seconds at 0%. While tired they can't sprint for 10 seconds. The time left is shown at the top left.
- **Health:** food and drinks don't change it. Only medics, medicine and staff commands do.
- **After dying:** hunger and thirst are at least 50%.

### What food and drinks give

| Item | Hunger | Thirst |
|---|---:|---:|
| Turkey | 60% | |
| Mixed Dinner Tray | 50% | |
| Burger | 35% | |
| Pinnekjott | 35% | |
| Generic Food | 30% | |
| Sandwich | 25% | |
| Hotdog | 20% | |
| Christmas Pudding | 20% | |
| Taco | 15% | |
| Pancake | 15% | |
| Donut | 10% | |
| Cookie | 5% | |
| Fruit | 10% | 10% |
| Vegetable | 10% | 5% |
| Cabbage | 10% | 5% |
| Water | | 45% |
| Generic Drink | | 30% |
| Coca-Cola Christmas | | 25% |
| Softdrink | | 20% |
| Small Juice Carton | | 20% |
| Small Milk Carton | 5% | 20% |
| Eggnog | 5% | 15% |
| Coffee | | 15% |
| Beer | | 10% |
| Vodka | | -5% |
| Whiskey | | -5% |

The portions are at the top of `item-system/s_item_system.lua`, and the speeds in `realism/needs/g_needs.lua`.

## Portable GPS

Whoever carries a **Portable GPS** ($200 in the Electronics Store) sees where they are at the top left, between Thirst and the weight: **Location: Idlewood**. It needs no command.

- Inside a property or a vehicle it shows the area outside.
- **No signal** means that the place has no entrance in the city, for example a separate world for events.

## Tesla taxi

A self-driving taxi that players order with the Tesla app ("T") on their phone. There is no command for it. It is the vehicle with ID 61.

### Who can use what

| What | Who |
|---|---|
| Order a ride | Everyone with a phone |
| Drive the car by hand while nobody has ordered it | The faction that owns the car, Scripters, Trial Admins and higher |

### How to order

1. Go outside, close to a road.
2. Open the phone and press the **Tesla** app.
3. Choose **Pershing Square**, **Unity Station** or **Pick on the map**, and **Bank** or **Cash**.
4. Check the price and the distance, then press **Order**. The money is taken right away and goes to the Government of Los Santos.
5. Wait at the red arrow. The car is the red dot on the map, and the app shows how long it takes.
6. Get in as a passenger. The car leaves 6 seconds later. Friends can get in after the customer.

### Price

- $1,500 for the first kilometre, then $500 for each extra kilometre. A started kilometre counts as a full one.
- The distance is measured along the roads, from where the player orders to the destination.
- The price is fixed when ordering. If it changed because the player moved, the app shows the new one first and takes nothing.
- The car picks the customer up within 300 metres of where they ordered.

### Pick on the map

- Drag the map to move it. Zoom with the mouse wheel or the **+** and **-** buttons. **Where I am** goes back to the player (blue dot).
- Click anywhere to choose a place. The car stops on the closest road, shown by the red dot and the street name. The road can be up to 120 metres away.
- The price is on the **Go here** button. Press it, then order as usual.

### How it works

- **Driving:** the car keeps to its lane, the speed limits and the traffic lights, and uses its turn signals.
- **Something in the way:** it stops, honks after 5 seconds and drives around it after 9 seconds. If there is no way around, it passes through after 40 seconds.
- **Closed gates:** with people inside, the car never goes through a gate. If nobody opens it within 30 seconds, the ride ends there.
- **Car is busy:** the order gets a place in line, and the app shows how many rides are before it.
- **Waiting:** the car waits 3 minutes for the customer, then it leaves.
- **Money back:** never, except when the car can't make it or the `gps` resource is restarted.
- **Getting out early:** press **Stop here** in the app. Nobody can get out while the car drives.
- **Damage:** the car can't be damaged or stolen.
- **After the ride:** it drives back to its parking spot. Use `/park` to put that spot next to a road.

The prices and the destinations are at the top of `gps/tesla/g_tesla_route.lua`.

## Santa Maria Fun Pier

A theme park at the Santa Maria pier, with wooden decks over the water on both sides. It is built automatically when the resource `activities` starts, there is no setup command. Six rides are open:

| Ride | Where | Ticket | Seats | Pay for a worker per rider |
|---|---|---|---|---|
| **Neon Serpent**, roller coaster | West deck, up the stairs | $400 | 12 | $60 |
| **Sky Drop**, 60 metre high drop tower | East deck, north corner | $300 | 12 | $45 |
| **Bumper Bay**, bumper cars | East deck, south corner | $250 | 20 (10 cars) | $40 |
| **Salty Kraken**, swinging pirate ship | East deck, south | $250 | 18 | $40 |
| **Starlight Carousel**, horses and dolphins | East deck, north | $150 | 20 | $25 |
| **Sunset Wheel**, Ferris wheel | Middle of the pier | $100 | 48 (12 cabins) | $15 |

### Who can use what

| Command or key | Who | What it does |
|---|---|---|
| `E` at the ticket stand | Everyone | Buys tickets and day passes, starts or ends a shift |
| `E` at a ride | Everyone with a ticket for it or a day pass | Sits down on the nearest free seat |
| `E` at the desk of a ride | Players on a park shift | Takes over the ride and starts it |
| `/parkmusic` | Everyone | Turns the music of the park off or on, only for you |
| `/funpier` | Government of Los Santos from rank 15, Lead Admins and Lead Scripters | Shows how the park is doing, opens or closes it |

### Tickets

- Penny Marlow sells them at the stand behind the entrance. A day pass costs $1,500.
- Both are real items. A ticket is only good for the ride that is written on it. It is taken when the ride starts, not when you sit down. You can give a ticket to somebody else.
- A day pass is good for all rides for 24 hours and carries your name, so nobody else can use it.
- The money goes to the bank account of the Government, in one booking every 10 minutes.

### On a ride

- Walk to a free seat and press `E`. You can sit next to your friends.
- A ride starts 25 seconds after the first one sat down, or after 6 seconds when it is full. Until then `E` lets you get off.
- Riders can't be hurt. Somebody who quits during a ride stands next to it at the next login.
- Nobody can stand in the way of a ride that moves. Who tries it is brought to the entrance of the ride.

| Key | What it does |
|---|---|
| `Space` (hold) | Hands up, everyone can see it |
| `V` | Changes the view: your own eyes, your face from the front, from outside |
| Mouse | Looks around |
| `W` `A` `S` `D` or the arrow keys | Drives your bumper car |

What is special about each ride:

- **Neon Serpent:** a 49 metre high lift, a drop at 101 km/h, two loops, a corkscrew and two hops, in about a minute and a half.
- **Sky Drop:** 54 metres up, then a free fall, and a second one from 36 metres. How long it waits at the top is different every time.
- **Bumper Bay:** 90 seconds of driving. The one on the left drives, a friend can sit on the right. Drivers of the park take some of the free cars, so there is always somebody to bump into.
- **Salty Kraken:** swings up to 72 degrees. The highest seats are at both ends.
- **Starlight Carousel:** seven slow rounds on a horse or a dolphin, with the organ music.
- **Sunset Wheel:** never stops. Get in when a cabin is at the platform, you get out there after one round (almost two minutes). Until the cabin leaves the platform, `E` lets you get off and you keep your ticket.

### Working in the park

1. Press `E` at the ticket stand and choose "Start shift".
2. Go to the desk of any ride and press `E`. The person there takes a break and you run the ride. You can run one ride at a time.
3. Press `E` again to start the ride when everyone is seated. If you don't, it starts by itself after 90 seconds.

At the Sunset Wheel `E` stops the wheel for up to 15 seconds, so people can get in without a hurry.

You get your pay from the Government for every rider, see the table above. Somebody with a day pass counts only 3 times in an hour. When you walk away from the desk, the person of the park takes over again.

### The guards

Two guards stand at the entrance next to the metal detectors. When somebody walks or drives in with a weapon, the detector beeps and a guard gives a warning. They don't stop anybody and don't call the police. People on faction duty may bring their gear.

### `/funpier [open or close]`

Shows the sold tickets, the income, the rides and the wages since the last restart. With `open` or `close` it also opens or closes the park. A ride that already started is finished.

The prices, wages and waiting times of the rides are in `activities/park/g_rides.lua`, the price of the day pass is in `activities/park/g_park.lua`. The signs in the park show the prices too, so tell the developer when you change them.

## Strike & Cue (pool, bowling and arcade)

A neon hall in Los Santos with six pool tables, eight bowling lanes, a bar and arcade machines. All of it can be played, alone or with others.

### Who can use what

| What | What it does | Who |
|---|---|---|
| `E` at a pool table | Opens a game, joins one, or takes your shot | Everyone |
| `E` at the desk | Opens a bowling game or joins one, shows which pool tables are free, turns the music off or on for you | Everyone |
| `E` on your bowling lane | Takes a ball when it is your turn | Everyone in the game |
| `E` at an arcade machine | Starts a game | Everyone |
| `E` at the bar | Sells drinks and food for cash. Alcohol from 21 | Everyone |
| `/setuphall` | Builds the hall, once | Scripters |

### Building it: `/setuphall`

**Access:** Scripter (not Trial Scripter)

1. Go on foot to the building in Los Santos that gets the hall. Stand where the door should be, with your back to the wall.
2. Type `/setuphall`. A door appears there, and a neon sign on the wall above it.
3. Go in.

- `/setuphall move` puts the door and the sign where you stand now.
- `/setuphall furniture` puts all furniture back. **Your own changes to the map are lost then.**

The furniture and the pool tables are the map "Strike & Cue", so you can change them with `/mapeditor` inside the hall (interior 3, dimension 19100). The walls, lanes, lamps, desk and bar are one model and can't be moved.

A pool table (object 2964 or 3094) can be played everywhere, also when you place it somewhere else with the map editor. It must stand level. Outside of the hall a game costs nothing.

### Playing pool

| Game | How to win |
|---|---|
| 8 ball | One team plays the solids, the other the stripes. Pot all of yours, then the black 8 |
| 9 ball | Always hit the lowest ball first. Whoever pots the 9 wins |
| Practice | Alone, without rules |

- One against one, or two against two. The table costs $20 for each game in the hall, paid by the player who opens it. The money goes to the Government.
- A bet is optional, up to $50,000 for each player. The server keeps the bets, and the winners share them. **Whoever leaves, disconnects, dies or walks away for too long loses the bet.**
- After a foul the other team may put the cue ball where it wants.
- You have 60 seconds for a shot. After three missed turns you are out.

| Key | What it does |
|---|---|
| Mouse | Aims |
| Hold left click and pull the mouse back, then let go | Shoots. The further back, the harder |
| Right click | Stops the shot, or moves the cue ball again after a foul |
| `Shift` | Aims exactly |
| Arrow keys | Where the cue hits the ball: up rolls on, down comes back, left and right for spin |
| Mouse wheel | Zoom |
| `Space` | View from above |
| `C` and `R` | Practice only: move the cue ball, all balls again |
| `Backspace` | Stands up. Your turn goes on |

The prices, the menu of the bar and the people are in `activities/hall/g_hall.lua`, the bets and times of pool in `activities/pool/g_pool.lua`. The board behind the bar shows the prices too, so tell the developer when you change them.

### Playing bowling

1. Go to Rosie at the desk, take a free lane and choose a bet if you want one. Others can join at the desk, up to 6 players.
2. The player who opened the lane presses **Start** at the desk. You can also start alone.
3. When it is your turn, go to your lane and press `E`.

| Key | What it does |
|---|---|
| Mouse | Aims |
| `A` `D` | One step to the side |
| Mouse wheel | Gives the ball a curve |
| Left click | Three clicks: start the bar, choose the power, then click on the line. Too early goes to the right, too late to the left |
| Right click | Looks at the pins |
| `Shift` | Aims and steps slower |
| `Backspace` | Steps back from the lane |

- A game costs $25 for each player, paid at the desk. The money goes to the Government. You get it back when you leave before the start.
- Ten rounds with the real scoring: a strike counts the next two throws again, a spare the next one.
- A bet is optional, up to $5,000 for each player. The best score wins all bets. **Whoever leaves, disconnects or is out of the hall for more than 90 seconds loses the bet.**
- With two or more players you have 60 seconds for a throw. A missed throw counts no pins. After three missed throws in a row you are out.
- The screens above the lanes show the scores to everyone in the hall. Free lanes show the five best scores.

### Playing the arcade machines

| Machine | Game | Keys |
|---|---|---|
| Go Go Space Monkey | Shoot saucers and rocks, collect bananas for better guns. A boss comes after every third level | Arrows or `W` `A` `S` `D`, hold `Space` to shoot |
| Bee Bee Gone! | Lead your bees to the flowers. Every flower adds a bee. Don't hit the hedges, your own bees or a wasp, then fly to the hive | Arrows or `W` `A` `S` `D` |
| Duality | A race against the clock. Smash cars that have your colour, avoid the others and the trucks. Gates give more time | Left and right, down to brake, `Space` changes your colour |

- A game costs $2 in the hall. The money goes to the Government. There is nothing to win but a place in the list of the five best scores.
- `E` plays again, `Backspace` leaves. Your points count then too. The game pauses while you type in the chat.
- Others see your name and your score on the machine.
- The machines are the objects 2681, 2778, 2779 and 2872. They also work when you place them somewhere else with `/mapeditor`, and cost nothing there.

The price is in `activities/arcade/g_arcade.lua`. The scores are in `activities/arcade/records.json`; delete the file while the resource is stopped to start a new list.

## Los Santos Observatory

The building with the domes on Verdant Bluffs, west of the airport. The place outside appears by itself. The rooms behind the door need `/setupobservatory` once. The meteor nights come later.

| Command or key | What it does | Who |
|---|---|---|
| `/observatory` | Marks the observatory on your map for 5 minutes | Everyone |
| `/starbook` | Opens your star book | Everyone |
| `E` at one of the 8 telescopes | Looks through it for $2 | Everyone |
| `/setupobservatory` | Opens the front door: makes the government property with the rooms. If there is a property at the door already, it tells its ID | Scripters |
| `/setupobservatory [property ID]` | Gives a government property that is there already the rooms of the observatory | Scripters |
| `/delstar [name]` | Takes the name of a star away, for example when it's rude | Trial Admin and up, Scripters |

At the telescope:

| Key | What it does |
|---|---|
| Mouse and mouse wheel | Turn and zoom |
| `T` | Changes between the city and the night sky |
| `C` | Shows or hides the lines of the constellations |
| `B` | Star book |
| `N` | Names the star in the middle, once, when your star book is full |
| `Backspace` or `E` | Leaves the telescope |

### Inside

A day ticket costs $15 in cash at the desk of Stella Marsh. It's for everything inside and valid until 6:00 in the morning (real time), also after you leave. The barrier opens by itself for those with a ticket. All money goes to the Government.

| Place | What you can do there |
|---|---|
| Star Hall | `E` at a seat: sit down and look up. `SPACE` in a seat, or `E` at the desk by the door, starts the show (about 3 minutes, everybody in the hall sees it). Without a show the dome shows the sky of this moment |
| Telescope Dome | `E` at the controls: look through the big telescope, for one player at a time. Only this one finds Uranus, Neptune, the Crab Nebula and the Whirlpool Galaxy, so a full star book needs it. Everybody else sees the picture on the big screen |
| Space Museum | Walk to a thing and read its card. `E` on the blue scale shows your weight on other planets |
| Orbit Cafe | `E` at the counter: coffee, water, softdrink, juice, sandwich, donut and cookie |

### Rules of the sky

- The night sky works between 20:00 and 6:00, and only without clouds, rain or fog.
- The sky turns with the time of the server. The list on the right shows what you can find now and in which direction.
- To find something, bring it into the middle, zoom in and hold still. There are 16 objects, and one secret.
- The Space Station crosses the sky every few minutes. Some objects only come up late in the night.
- A full star book gives $10,000 once, and you can name a star. Everybody sees it in the telescopes.
- The Planet Walk are the planets along the main path. Stand beside one to read about it. The walls and the domes are lit at night.

The money of the telescopes goes to the Government. Prices, places and texts are in `activities/observatory/g_observatory.lua`, and the objects of the sky in `g_sky.lua`. The star books are saved in `activities/observatory/books.json`.

## Verdant Isle Golf Club

A golf course with nine holes and a driving range on its own island in the sea of Los Santos, beside Verdant Bluffs. It appears by itself, there is nothing to set up. A bridge leads from the coast road to the island: look for the turquoise sign "Verdant Isle".

### Who can use what

| What | What it does | Who |
|---|---|---|
| `/golf` | Marks the bridge to the island on your map. During a round: shows or hides the scorecard | Everyone |
| `E` at Marisol Vega in the club house | Starts or joins a round, rents a golf cart, shows the best rounds | Everyone |
| `E` at the tee or at your ball | Puts the ball on the tee, or hits it | Players of a round |
| `E` at the machine beside the parking lot | Sells 20 balls for the driving range | Everyone |
| `E` at a mat of the driving range | Hits one of these balls | Everyone with balls |
| `E` on the green beside the club house | Practice putting, for free | Everyone |

### Prices

| What | Price |
|---|---|
| A round of nine holes, clubs and balls included | $150 for each player |
| Golf cart for 30 minutes | $40 |
| 20 balls for the driving range | $15 |

Everything is paid in cash, and the money goes to the Government. The prices are at the top of `activities/golf/g_golf.lua`.

### Playing a round

1. One player makes a round at the desk and may choose a bet, up to $5,000 for each player. Up to three others join it there. Then the first player presses **Start**.
2. A mark on the screen shows the tee. Press `E` there, then `E` again at the ball.
3. Hit the ball until it is in the hole, then go to the next tee.

Everybody plays the own ball and doesn't have to wait for the others. The fewest strokes win, and the best player gets all bets. If two are the best, they share them.

| Key | What it does |
|---|---|
| Mouse, or `A` and `D` | Aims. Hold `Shift` to turn slowly |
| Mouse wheel | Another club. The right one for the distance is already chosen |
| Hold right click | Looks at the place where the ball should land |
| Left click, three times | Starts the swing, sets the power, hits the ball |
| `Backspace` | Steps back from the ball |

- **The swing:** the first click starts the bar. The second click sets the power; the small flag on the bar shows how much you need. The third click should be on the white line. Too early sends the ball to the right, too late to the left.
- **Wind** moves the ball while it flies. The arrow shows where it blows. Every hole has its own wind.
- **Rough, tall grass, sand and bunkers** take away power.
- **Putting:** the points on the green run downhill.
- **Water:** one stroke more, and the ball lies where it left the land. **Out of bounds,** on the roads and parking lots: one stroke more, and you play from the same place again.
- Five strokes over par, and you pick up the ball and go to the next hole.
- **Whoever leaves the round, disconnects or is away from the island for more than three minutes loses the bet.** Before the start you get your money back.
- The golf carts stay on the island. If you drive one away, the club takes it back.

The five best rounds are saved in `activities/golf/records.json`. Delete this file while the resource is stopped to start again.

This golf course replaces the old golf script in Las Venturas and its command `/resetgolf`.

## Mansion above the Vinewood Sign

A big modern house on the hill above the Vinewood Sign. You walk in through its doors, there is no loading screen. It has a hall, living room, kitchen, dining room, bar, cinema, gym, spa, office with a hidden panic room, six bedrooms and a game room. Outside: an Olympic pool, a terrace over the city, a pool bar, tennis, a guest house, three helipads and a ramp to the garage under the house.

### Setting it up

**Access:** Trial Admin or Mapper for the property, Trial Supporter or Scripter for the garage

1. Stand outside at the gate and type `/addint 1 4 [price] [name]`. Type 4 is "House (Real Rooms)". The number 1 doesn't matter here. The server shows the ID of the property.
2. Go into the house, stand where the owner should start, and type `/setintexit [ID]`.
3. Stand near the house with the player who gets it and type `/sell [player]`. They get the key.
4. **Garage:** make the garage interior as its own property. Stand at the garage door at the end of the ramp and type `/addev`, then go to the place inside the garage and type `/addev` again.

The property with the ID 20 is the mansion, if it stands on the plot. Without it, the mansion belongs to the type 4 property on the plot. The ID is `HOUSE_ID` in `activities/mansion/g_mansion.lua`.

Without an owner, nobody can open the gate and the doors from the outside. Admins on duty can still use `/mansion open`.

### Who can do what

| What | What it does | Who |
|---|---|---|
| `/gate` at the gate or at a door | Opens it, and `/gate` again closes it. The gate works from the car too. They close by themselves after the last one has gone through | From the outside only the owner. From the inside everyone |
| `E` at a tablet on the wall | Opens the Smart Home | Owner, key holders |
| `E` at the bell | Rings. The people in the house see who it is and press `H` to open or `K` to look at the camera | Everyone |
| `E` at Winston, the butler | Who is here, party, close the house for the night, good morning. For guests: tells the owner that they are here | Everyone |
| `E` at the bookshelf in the office | Opens the panic room. In the panic room: cameras and a button that calls the LSPD | Owner, key holders. From the inside everyone |
| `E` at beds, seats, hot tubs, sun beds, sauna, gym | Lie down, sit, train. `E` again to stand up | Everyone |
| `E` in the walk-in closet | Shows your clothes, click to change | Everyone |
| `E` at a bar | Takes a drink, against thirst | Everyone |
| Right click on the safe in the office | Opens the safe | Key holders |
| `E` at a locked glass door | Forces the door. It takes 20 seconds and sets off the alarm, if it is on | Everyone without a key |
| `/mansion` | Shows the name of the house and the commands | Owner, key holders |
| `/mansion open` | Opens the gate and the front door for 20 seconds, from anywhere | Owner |
| `/mansion alarm` | Turns the alarm on or off, or stops the siren | Owner, key holders |

Admins on duty can use everything too, except `/gate` from the outside.

### The Smart Home

- **Lights and music:** all lamps on or off, the color of the light strips, calm music, party mode.
- **Gate and doors:** keep the gate open, keep the doors downstairs open for a party, let somebody in.
- **Alarm and cameras:** the alarm, if it calls the LSPD after 15 seconds, and 11 cameras. Arrow keys change the camera, the mouse wheel zooms, `Backspace` goes back.
- **Garden and windows:** curtains, fountain and waterfall, color of the pool.
- **Cinema:** three films, or a link to a page or a video. MTA asks each player once if the page may open.

### Houses with real rooms (type 4)

This type is for every building that you can walk into, not only for the mansion.

- `/setintexit [ID]` sets the spawn point. `/gotointi [ID]` goes there too.
- The owner and everybody with a key can start at the spawn point, see [Where characters start](#where-characters-start).
- `/sell`, `/sellproperty`, `/setintprice`, `/setinttype`, `/setintfaction` and `/changelock` work near the house.

The places, cameras and colors are in `activities/mansion/g_mansion.lua`. The settings of the Smart Home are saved in `activities/mansion/state.json`.

## VIP Airport

The Los Santos VIP Airport is north of Richman, above the highway, which goes through a tunnel under the runway. The road to it starts at the highway, below the sign. It appears by itself after a restart of `activities`, no setup is needed.

| Command or key | What it does | Who can use it |
|---|---|---|
| `E` at Olivia in the reception | Membership ($50,000 a week), hangars ($75,000 a week, one for each member), cash or bank | Everyone, hangars only members |
| `E` at Grace in the showroom | Shows 8 aircraft in 3D with colors and sells them, members pay 5% less | Everyone |
| `E` at Danny, the valet | Parks the car that stands in front of the entrance, or brings it back. $100 for guests | Everyone |
| `E` at the bar, a bar stool or the buffet | Drinks and food, free for members and $25 for guests | Everyone |
| `E` at the lift of the tower | Up to the tower or down again | Everyone |
| `E` at a radar in the tower | Shows all aircraft with a pilot. Clear them to land or take off, close the runway | Looking: everyone. Talking: airport faction (47), pilots with a license |
| `E` at the door of a hangar | Opens or closes it. It opens by itself for the aircraft of the renter | The renter. From the inside everyone |
| `E` in an aircraft on the FUEL stand | Fills the tank, $3 for a litre. The engine must be off | Pilots |
| `E` in an aircraft at AIRCRAFT SERVICE | Repairs it, from $500. The engine must be off | Pilots |
| `E` at the piano | Plays it, everybody in the lounge hears it | Everyone |
| `/podium [text]` | Speaks into the microphone of the press room, the whole building hears it | Who stands at the podium |
| `/vipairport` | Shows the members, the hangars and the money since the last restart | Government of Los Santos from rank 15, Lead Admins and Lead Scripters |
| `/vipairport give [player] [weeks]` | Gives a free membership | Lead Admins and Lead Scripters |
| `/vipairport remove [player]` | Takes the membership away | Lead Admins and Lead Scripters |

### Who gets in

- The reception, the press room, the meeting room and the showroom are open for everybody.
- The security door and the gate for cars open for members, for police, Government and medics on duty, and for admins on duty.
- A guest gets in while a member is within 10 metres. Members may carry weapons, their guests can't.
- Who buys an aircraft gets in for one hour without a membership.
- Everybody can leave through the exit door next to the security.

### Flying

- The tower tells pilots the wind and which runway is free when they come closer than one kilometre.
- Two white and two red lamps next to the runway mean that the height is right. More red is too low, more white is too high.
- Who takes off without a pilot license from the police computer is reported to the LSPD. Police, Government and medics on duty are not.
- When a member parks on one of the two VIP stands behind the terminal after landing, the stairs, the red carpet and the lights come. The stairs only come to the Shamal.
- The flight board uses the callsign from `/setcallsign`, or else the plate.
- When the rent of a hangar ends, the door still opens for the last renter until the hangar is empty.

All money goes to the Government. Places, prices and aircraft are in `activities/airport/g_airport.lua`. Members and hangars are saved in `activities/airport/state.json`.

## Bank

The Bank of Los Santos: a building in Rodeo, ATMs and online banking with the phone, all with the same window. The bank is faction 17 and gets what the cards cost, the rent of the deposit boxes and the interest of the loans.

### Where you use it

| Place | How | What you can do |
|---|---|---|
| The bank in Rodeo | **E** at the person you need, see below | Everything |
| ATM | Right click it, choose your card, type the PIN | Take out, send, history, change the PIN. Some ATMs also take money |
| Phone and computer | App "Banking", or the website `bankofsa.sa` | Everything but cash, new cards, the PIN, new loans and the deposit box |

Whoever may manage the finances of a faction also chooses its account on the left. Leaders give this permission in F3.

### The window

| Page | What it does |
|---|---|
| Overview | Card, money, a chart of the last 4 weeks, and what the money went to or came from. Point at a bar to see the day |
| Cash | Takes money out and pays it in. `5k` and `1.5m` also work as an amount |
| Send money | Sends to a person or a faction, also when they are offline. The star keeps somebody in your contacts |
| Standing orders | The bank pays by itself: every day, week, 2 weeks or 4 weeks. Without enough money it tries again on the next days, and stops after 3 times |
| Requests | Asks somebody for money. They get a message and choose **Pay** or **No** within 7 days |
| History | Every booking of the last 28 days, with a search |
| Card | A new card, locking it, and the PIN |
| Savings | Up to 4 goals with a name and an amount. 0.5% interest every real day, 0.75% with a black card, for up to $250,000 in each goal. Only money that stays the whole day earns interest |
| Loans | Your credit score, a new loan, and paying one back |
| Deposit box | Your own box in the vault |
| Customers | Only for the bank faction: all loans, and giving a customer one week more |

Sending and asking for money needs 12 hours of playing. Money between two characters of the same player is refused, and the staff gets a message.

### The cards

| Card | Limit at ATMs in 5 hours | Price |
|---|---|---|
| Normal | $10,000 | $50 |
| Gold | $50,000 | $5,000 once |
| Black | None | Free with $5,000,000 on the account and in the savings together. With less money it becomes a gold card. It opens the private lounge |

- Everyone has one card. A new one of the same kind costs $50, and the old one stops working.
- Three wrong PINs lock the card, and the ATM keeps it.
- Taking money out of an ATM costs $2. At the counter it is free.

### The building in Rodeo

The bronze door on the street is marked with a $ on the map. **E** does everything inside.

| Room | What is there |
|---|---|
| Hall | Jonathan Smith (account), Maxime Du Trieux (cards) and 3 ATMs without a limit |
| Loans | Evelyn Hart signs loans |
| Vault | Walter Briggs rents out deposit boxes. The table behind the round door opens your box |
| Private lounge | Opens with a black card, for the bank faction and for admins on duty. Guests can walk in with you. Victoria Sterling does private banking, Oscar Lane pours free drinks (one every 5 minutes) |
| Security room | For the bank faction, the LSPD and admins on duty. The desk shows 9 live cameras: arrow keys change the camera, the wheel zooms, Backspace ends it |

The bank faction and admins on duty can also open the bars before the gold and close the round vault door.

### Deposit boxes

| Box | Holds | Price for a week |
|---|---|---|
| Small | 10 kg | $750 |
| Medium | 25 kg | $2,000 |
| Large | 60 kg | $5,000 |

Drag things from your bag to the box and back, or click them. Money and bank cards can't go in. The rent comes from your account each week. When it isn't paid, the box stays closed, but nothing inside is ever lost.

### Loans

| Loan | Score you need | Up to | The bank pays | Weeks |
|---|---|---|---|---|
| Car | 480 | $1,500,000 | 80% of the price | 4, 8, 12 |
| House | 520 | $5,000,000 | 85% of the price | 8, 16, 24 |
| Business | 520 | $3,000,000 | 75% of the price | 8, 12, 16 |
| Cash | 560 | $150,000 | Everything, on your account | 2, 4, 8 |

1. Sign the loan at Evelyn's desk. For a car, a house or a business the bank promises you the money for 7 days.
2. Buy the thing and choose to pay **by bank**. You pay your part, the bank pays the rest. It works in all car shops, at Premium Cars, and for houses and businesses.
3. The bank takes one payment from your account every week. You can also pay earlier, that saves interest.

- The credit score goes from 300 to 850. Time in the city, money in the bank and payments on time make it better. Late payments, things that were taken back and open loans make it worse. Bad things are forgotten after 60 days.
- A better score means a higher limit and less interest.
- Everyone can have 3 loans, but only one of each kind. It needs 12 hours of playing.
- Not paying: a warning by SMS, 3 days later the last warning, and 3 days later the bank takes the car or the house back. What is left over after the debt goes to your account. For a cash loan the bank takes a payment from your account each day.
- A car or a house with an open loan can't be sold.

### Commands

| Command | Access | What it does |
|---|---|---|
| `/atmfast` | Trial Admin and higher | Makes a normal ATM where you stand |
| `/addatm [limit, 0 = none] [deposit: 0 or 1]` | Trial Admin and higher | Makes an ATM with your own settings |
| `/nearbyatms` | Trial Admin and higher | Shows the IDs of the ATMs near you |
| `/delatm [ID]` | Admin and higher | Deletes an ATM |

Prices, limits, interest and the people of the bank are in `bank/g_bank.lua`.

## Stock exchange

The Los Santos Stock Exchange (LSX) is the big building with the columns and the golden bull on the west side of Pershing Square. Players buy shares of 20 famous companies like Sprunk, Grotti or Ammu-Nation. It is always open, there are no commands.

| What you do | How | Who |
|---|---|---|
| Go in and out | **E** at the door | Everyone |
| Trade | **E** at Penny, Gordon or a trading desk, or the app "Stocks" on the phone | Everyone |
| Ring the opening bell | **E** on the balcony. Everybody inside hears it, and the name is on the news screen. Once in 90 seconds | Everyone |
| Go to the VIP trader floor | **E** at the glass door on the balcony | Who has $500,000 in shares and bets, admins on duty. Guests can walk in with you |
| Order a drink | **E** at the bar of the VIP floor, for free, one every 5 minutes | Who is there |
| Touch the golden bull | **E** at the bull, just for luck | Everyone |

### The window

| Page | What it does |
|---|---|
| Market | All companies with a chart of the last hour, day or week. Type how many shares, or use **1/4**, **1/2** and **Max** |
| My shares | What you have, what it is worth, and your profit |
| News | The last 40 headlines. A click shows the company |

### How it works

- The prices move every 15 seconds by luck. Every 8 to 20 minutes there is a headline that moves one company, or a whole group of them, at once. On a normal day a price moves by about 14%, on a wild day by 30% and more. Trades of players don't move it.
- The money comes from your bank account and goes back there. Each trade costs 1%, for the Government.
- You can put at most $100,000 into one company.
- **Weekly payout:** each share that you keep for a whole week pays you 0.9% to 2.2% of its price.
- **Bet on falling:** you win what the price loses, and lose what it gains. When the price has doubled, the money is gone and the bet ends. Bets have no weekly payout.
- While the server is off, the prices stand still. "Today" means the last 24 hours in which the server was running.

The companies, the limit, the fee and the people are in `bank/exchange/g_exchange.lua`, the headlines in `bank/exchange/s_news.lua`, and how wild the prices are in `bank/exchange/s_market.lua`.

## Casino

Slot machines, blackjack, roulette and wheels of fortune in the casino interior (interior 10, dimension 8). They use the tables and machines that already stand there. Everything is played with in-game cash.

### Who can use what

| What | Who |
|---|---|
| Play the games | Everyone |
| `/casino` | Government of Los Santos (leaders, and ranks with "Manage Faction Finances"), Lead Admins and higher, Scripters |

### How to play

1. Stand in front of a machine or table and press **E**.
2. Click a chip to choose its value, then click where to bet. Right click takes a chip back. At blackjack, clicking the chips adds them to your bet.
3. Press the **Bet** or **Spin** button, or **Space**.
4. **Leave** or **Esc** ends the game. Bets that are already placed still count, and wins are paid even if you leave the server.

### The games

| Game | Tables | Players | Bets | What it pays |
|---|---|---|---|---|
| Slot machine | 92 | 1 | $50 to $1,000 | Up to 200 times the bet. On average 94.5% goes back to the players |
| Blackjack | 2 normal, 2 high roller | 5 | $100 to $5,000, high roller $5,000 to $50,000 | 2 times the bet, a blackjack 2.5 times |
| Roulette | 3 normal, 1 high roller | 8 | $100 to $5,000, high roller $5,000 to $50,000 | 36 times on a number, 3 times on a dozen or column, 2 times on the rest |
| Wheel of fortune | 3 | 10 | $100 to $5,000 | 2 to 25 times, depending on the color |

What a game pays includes your own bet.

- **Slot machine:** three of a kind wins. Two cherries give 2 times the bet, and one cherry gives the bet back.
- **Blackjack:** the first bet starts a countdown of 15 seconds. Every turn takes 20 seconds at most, then the dealer stands for you. The dealer stands on 17. You can double on your first two cards and split once. Split aces get one card each.
- **Roulette:** one zero. The first bet starts a countdown of 25 seconds, and the wheel spins earlier when everyone at the table has bet. One number takes up to $500, or $5,000 at the high roller table.
- **Wheel of fortune:** the countdown is 20 seconds, and everyone in the casino can watch the wheel turn. Red and Jackpot take up to $1,000.

### The money

- What players lose goes to the bank account of the Government of Los Santos, and wins are paid from it. The finances of the Government show it as one line every 10 minutes.
- If the Government doesn't have enough money for the highest possible win, the casino refuses the bet before taking it.
- A win of $25,000 or more is told to everyone in the casino, and so are three sevens or three diamonds.
- When the `activities` resource is restarted, open bets are paid back.
- Whoever doesn't bet for 4 minutes has to stand up, so the place is free.

### `/casino [open or close]`

Shows how much was bet and paid out since the last restart. With `open` or `close` it also opens or closes the casino. Rounds that already started are finished.

The place, the limits and what the games pay are at the top of `activities/casino/g_casino.lua`.

## Custom skins

Melina Dupont sells custom skins: skins of the game with other clothes and another face. There is no command. Right-click her and choose **Talk**.

**Access:** Everyone. Adding and removing skins: Scripter and higher

### The shop

| Part | What it does |
|---|---|
| Click a skin | Melina puts it on. Only you can see it |
| Turn | Turns Melina around |
| Show the face | Moves the camera close to the face, and back |
| Buy | You pay in cash and get the clothes in your inventory. Use them there to put them on |
| My own designs | The old menu for designs that players make themselves |
| Close | Melina gets her own clothes back |

| Type | Who sees it | Price |
|---|---|---|
| Public | Everyone | $500 |
| Private | Only the character it was made for. Scripters see it too, but can't buy it | $1 |

There are no discounts, also not with a donator perk.

### For scripters

| Button | What it does |
|---|---|
| Add new custom skin | Asks for a name, the skin ID, the link to the picture and who can buy it |
| Remove from shop | Takes the chosen skin out of the shop, after a second click. Players who already bought it keep it |

- The picture is a PNG or JPG, up to 2048 x 2048 and 2 MB. It replaces the game's own picture of that skin, so it needs the same layout: face, shirt and trousers in the same places.
- The link has to lead to the picture itself, not to a web page. The server keeps a copy, so the link is only needed once.
- For a private skin, type the name of the character, for example `Jizzy_dev`. The character has to exist.

### The skins that come with it

| Skin | Skin ID | Type |
|---|---|---|
| Turn Back Crime | 308 | Private, for `Jizzy_dev` |
| Vinewood Holiday | 308 | Public |
| Los Santos Racing 99 | 299 | Public |
| San Andreas Rider | 299 | Public |

## Illegal NPCs

Three NPCs that sell illegal things: Stevie (guns, by phone), Hunter (tools for crime) and Rook (drug ingredients).

### Who can use what

| What | Who |
|---|---|
| Buy from Hunter and Rook, and the street package of Stevie | Everyone, except police on duty |
| Gang package | Members and leaders of a gang or mafia |
| Leader package | Leaders of a gang or mafia |
| `/makeped` | Trial Admin and higher |
| `/settrust`, `/steviespot` | Scripter (not Trial Scripter) |

### Placing them

Stand at the place, look the way the NPC should look, and type one of these. The name and the skin are filled in. To change them, right-click the NPC and choose **ADM: Edit**.

- `/makeped mission.pullman` for Stevie
- `/makeped mission.hunter` for Hunter
- `/makeped mission.rook` for Rook

### Stevie

1. Right-click him and choose **Talk**. After a short talk he gives a card with his phone number. Talk to him again if the card is lost.
2. Call the number. Say the package with `/p street`, `/p gang` or `/p leader`.
3. He hides a bag somewhere in the city. The place is on the map, and there are 15 minutes to get there.
4. Stand at the bag and press **E**. This leaves the cash, takes the bag and shows what was in it.

**Street package, $1,500**

| Level | Prize | Chance |
|---|---|---:|
| Common | Gas mask + 2 flashbangs | 15% |
| Common | Radar detector + ski mask | 15% |
| Common | Katana + handcuffs + blindfold | 15% |
| Uncommon | Colt 45 + 2 boxes of ammo | 20% |
| Uncommon | Thin body armor + ski mask + gloves | 15% |
| Rare | Silenced pistol + 2 boxes + ski mask | 8% |
| Rare | Desert Eagle + 1 box | 8% |
| Jackpot | Tec-9 + 2 boxes + thin body armor | 3% |
| Legendary | LS Government Badge "Secret Service" | 1% |

**Gang package, $3,000**

| Level | Prize | Chance |
|---|---|---:|
| Common | Desert Eagle + 2 boxes + ski mask | 14% |
| Common | Silenced pistol + 2 boxes + gloves | 14% |
| Common | Colt 45 + 1 box + handcuffs + blindfold + rope | 14% |
| Uncommon | Shotgun + 2 boxes | 12% |
| Uncommon | Sawed-off shotgun + 2 boxes + ski mask | 12% |
| Uncommon | Thin body armor + gas mask + 3 flashbangs + radar detector | 11% |
| Rare | Tec-9 + 2 boxes | 7% |
| Rare | Uzi + 2 boxes | 7% |
| Rare | Silenced pistol + 2 boxes + Kevlar body armor | 5% |
| Jackpot | AK-47 + 2 boxes + thin body armor | 4% |

**Leader package, $6,000**

| Level | Prize | Chance |
|---|---|---:|
| Common | Tec-9 + 3 boxes + thin body armor | 14% |
| Common | Uzi + 3 boxes + thin body armor | 14% |
| Common | Desert Eagle + 2 boxes + Kevlar body armor + gas mask + 3 flashbangs | 14% |
| Uncommon | MP5 + 3 boxes + gas mask | 18% |
| Uncommon | Combat shotgun + 3 boxes + ski mask + handcuffs | 17% |
| Rare | AK-47 + 3 boxes + Kevlar body armor | 17% |
| Jackpot | M4A1 + 3 boxes + military body armor | 2% |
| Jackpot | Sniper rifle + 3 boxes + military body armor | 2% |
| Legendary | LSPD Badge "[LSPD] Investigator \| #32179", with a random number | 2% |

- **Body armor:** thin protects 49%, Kevlar 74%, military 100%. Each one can be used once.
- **Radar detector:** works when it is in the inventory of a car.
- **Fake badges:** they look the same as real ones when worn, but give no police duty. They do open what the badge item opens: the LSPD badge the locked toll booths, and both badges the gates that are set to accept them.
- **Bad luck:** after 5 common packages in a row, the next one is always better.
- **Waiting:** one package every 6 hours. After 5 deals Stevie trusts the character, then every 3 hours.
- **Not picking it up:** costs no money, but counts as one deal less, and the next order has to wait 30 minutes.
- **Leaving the server:** cancels the order without a penalty.

### Hunter and Rook

Right-click them and choose **Talk**. They hand over the item right away, for cash. They sell more after more deals, and only one deal per hour counts.

| Hunter | Price | Deals needed |
|---|---:|---:|
| Gloves | $10 | 0 |
| Rope | $30 | 0 |
| Ski Mask | $40 | 0 |
| Thin Body Armor (49%) | $2,500 | 5 |
| Kevlar Body Armor (74%) | $5,000 | 10 |

| Rook | Price | Deals needed |
|---|---:|---:|
| Cannabis Sativa | $100 | 0 |
| Lysergic Acid | $250 | 3 |
| Cocaine Alkaloid | $400 | 5 |
| Unprocessed PCP | $500 | 8 |

### The police

- On-duty police are always sent away, also on the phone.
- Some deals give the LSPD an anonymous tip. Everyone in the LSPD with a turned-on radio hears it 10 to 30 seconds later, with only the part of the city.
- The chance of a tip: street package 10%, gang package 25%, leader package 40%, Hunter 3%, Rook 5%.
- The guns and the ammo have a serial number that belongs to the buyer. All deals are in the logs.

### `/settrust [player] [stevie / hunter / rook] [deals]`

**Access:** Scripter (not Trial Scripter)

Sets how many deals a character has with an NPC. It also ends the waiting time for the next package of Stevie, so it is handy for testing.

Example: `/settrust Jizzy_dev stevie 0`

### `/steviespot [1-26]`

**Access:** Scripter (not Trial Scripter)

Brings you to one of the hiding places of Stevie, to check whether players can get there.

The packages, prices, chances, waiting times and hiding places are in `ped-system/dealers/g_dealers.lua`.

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

Put the `.dff` and `.txd` in `modloader/vehicles`, both with the original file name of the game in lowercase, such as `infernus.dff` and `infernus.txd`. Then type `restart modloader` in the server console. The modloader adds them to its `meta.xml` and restarts once more by itself.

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

Opens the cameras of the LSPD. The first tab lists every CCTV, showing which are online and which are offline. Select an online one and click **View**, or double-click it, to watch it. Offline ones can't be watched. The other tabs are for [body cams, dash cams and recordings](#body-cams-and-dash-cams).

You must be on foot, and you can't move while watching. Typing `/checkcctv` again while watching exits the camera.

| Key while watching | What it does |
|---|---|
| Mouse | Looks around |
| Mouse wheel | Zooms in (up to about 8x) and out |
| Right arrow / Left arrow | Goes to the next / previous online CCTV |
| Backspace | Exits back to the list |

The camera disconnects by itself if you go off duty, leave the LSPD, die or change character, or if the CCTV is set offline or deleted.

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
| Body & dash cams | Watch live | Shows what the officer or car sees now |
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

A normal car, such as a Sultan, only blinks with one of the two items inside. After you put an item in or take it out, the driver has to get in again before the lights change.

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

About the LSPD map:

- **The boss office has no door in the game.** The map adds one on both sides and closes the room with four walls that players can't see. They look like faint fences in the editor. To make the door work, do this once: `/setxyz 236.1 71.2 1005.1` (in front of the door), `/adde`, `/setxyz 236.1 69 1005.1` (inside the office), `/adde`. After that, F takes players in and out.
- The weapons in the armory are only for looks.
- The old furniture disappears in every dimension of this interior, but the new furniture is only in dimension 6.

About the City Hall map:

- **The shops behind City Hall disappear.** If there are interiors with an entrance in those shops, move them first with `/setintentrance`. If not, their markers stand in the parking lot.
- **Helipad:** the door on the roof is only for looks, so make an elevator. Outside, type `/setxyz 1436.6 -1790.2 33.4`, then `/adde`. Type `/setxyz 1481.5 -1764 18.8` to get down to the front door, go inside, stand where the elevator should be, and type `/adde` again.
- **Roof terrace:** the same, with `/setxyz 1527.1 -1790.2 33.4` for the first point.
- **Barrier of the staff parking:** the two orange posts are in the map, the arm is not, so that it can open. Make it with `/newgate`: model 968, closed position X 1558.604, Y -1845.05, Z 13.28 and turn 0, 270, 90. For the open position, turn 0, 0, 90. For "Opens for", choose Faction and type 3, the Government.
- The public part has a way in on the west side and a way out to the south road. A fence keeps the staff part apart.
- The guard huts can't be entered. The microphones, cameras and food carts are only for looks.
- Newspaper boxes, lamps and signs can be knocked over by cars, like the ones in the city.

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

## Tesla taxi

A self-driving taxi that players order with the Tesla app ("T") on their phone. There is no command for it. It is the vehicle with ID 37 of the Government of Los Santos.

### Who can use what

| What | Who |
|---|---|
| Order a ride | Everyone with a phone |
| Drive the car by hand while nobody has ordered it | Government of Los Santos, Scripters, Trial Admins and higher |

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

## Casino

Slot machines, blackjack, roulette and wheels of fortune in the casino interior (interior 10, dimension 8). They use the tables and machines that already stand there. Everything is played with in-game cash.

### Who can use what

| What | Who |
|---|---|
| Play the games | Everyone |
| `/casino` | Government of Los Santos from rank 15, Lead Admins and higher, Scripters |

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

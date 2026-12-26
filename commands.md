# Commands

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

Places a new CCTV where you are standing, looking the way you are facing. It is online straight away and stays after a server restart.

- `name` is optional, up to 50 characters. Without one, the list shows the CCTV's number, such as "CCTV #4".
- The location shown in the list is filled in automatically from where you are standing.
- To put it on a wall, stand with your back against the wall.
- It also works inside interiors.

Examples:

```text
/addcctvlspd
/addcctvlspd Bank Entrance
```

### `/showcctvlspd`

**Access:** Scripter (not Trial Scripter)

Opens the management window, which lists every CCTV with its ID, name, location and status.

| Button | What it does |
|---|---|
| Set online / Set offline | Changes the status of the selected CCTV. Setting it offline disconnects any officer watching it. |
| Delete | Permanently removes the selected CCTV. Click twice to confirm. |
| Close | Closes the window. |

### `/checkcctv`

**Access:** LSPD members who are on duty

Opens the list of every CCTV, showing which are online and which are offline. Select an online one and click **View**, or double-click it, to watch it. Offline ones can't be watched.

You must be on foot, and you can't move while watching. Typing `/checkcctv` again while watching exits the camera.

| Key while watching | What it does |
|---|---|
| Mouse | Looks around |
| Mouse wheel | Zooms in (up to about 8x) and out |
| Right arrow / Left arrow | Goes to the next / previous online CCTV |
| Backspace | Exits back to the list |

The camera disconnects by itself if you go off duty, leave the LSPD, die or change character, or if the CCTV is set offline or deleted.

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

## Handling

Makes a vehicle drive the way you want. The car can drive itself, measure how fast it is, and find the right values.

### Who can use what

| Role | Open the handling editor | Change and save handling | Load default |
|---|:---:|:---:|:---:|
| Vehicle Consultant, Admin and higher | Yes | Yes | Yes |
| Vehicle Team member | Yes | No | Yes |
| Trial Admin | Yes | No | No |
| Everyone else | No | No | No |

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

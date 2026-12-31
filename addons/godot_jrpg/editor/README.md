# Editor tools

Enable the plugin "Godot JRPG" in the project settings. It adds the screen **Database** next to 2D, 3D and Script, the
panels **Event**, **Pieces** and **Ground** at the bottom, and the buttons **Add event**, **Build** and **Ground** above the
3D view of a map.

![The event editor below a map](../assets/screenshots/editor_events.png)

## Your first game, without code

1. **New game** (Database > Home): choose the title, the first character and how the first map looks. It makes the
   character, a party and the map, and the project starts with them. The demo stays there, and everything of it can be
   used: it is at the end of the lists, in grey.
2. **Add event > Person**, and click on the ground. Select the person: the panel *Event* has what they say.
3. **New map**, for the second one, with the look of a village, a road or some ruins, or an empty one to
   [build yourself](#building-a-map). Save both.
4. On the first map, **Add event > Exit to > your second map**, and on the second one an exit to the first. Each exit also
   makes the place to come back to, next to it: *FromCave* is where the player appears after leaving *Cave*. Move it if it
   is in a bad spot. *Spawn Point*, in the inspector, chooses another place.
5. Database > **Enemies** > **New enemy**, choose how it looks, and then change its *Stats*.
6. Database > **Battles** > **New battle**, **Add enemy**, and drag it to its place. **Play** tries it, and **Simulate**
   says how hard it is for a party that only attacks, for one that plays well and for one that is fully charged, at that level and near it. The page
   **Balance** has all of them.
7. On the second map, **Add event > Enemy > your battle**. Turn off *Comes Back* for a boss.
8. **Check the project** (Database > Home), and press F5.

## Database

![The start page of the Database](../assets/screenshots/editor_home.png)

- **Home** has the choices of the game (its first map, its party, its sounds...), what you opened last, and the problems of
  the project. The categories below it have everything else, with how many there are.
- **Ctrl+P**, or *Find anything*, looks for a word in every map and every file. Ctrl+F looks in the open category, and Ctrl+N
  makes a new one. The right button on the list has the rest, like *Where is it used?*.
- **The form** is the inspector of Godot, with the properties in order and lists that can be read: click a line like
  *Damage: power 10, Fire* to change it there. The arrow next to a skill or a class opens it, and the rubber leaves it empty.
  Lists can be dragged. What is wrong with the open file is in yellow above its form.

![A character in the Database](../assets/screenshots/editor_form.png)

- **Table**, next to the search of the enemies, players, equipment, items and skills, shows all of them side by side. Higher numbers
  have more colour, and a click on a title sorts by it. Double-click a number to write another. To change many, choose them
  with Shift or Ctrl, or a whole column with the right button on its title, and write below `25`, `+5`, `x1.2` or `+10%`.

  ![The equipment as a table](../assets/screenshots/editor_table.png)

- What comes with the framework for every game, like its status, sounds and weapon types, is hidden. **Show the framework's**,
  below each list, shows it, and each category remembers it. You can choose those things anywhere anyway, and
  *Find anything* finds them.
- **New**, **Duplicate** and **Delete** work on files. Deleting says first who uses the file, and moves it to the trash
  of the computer.
- `(*)` marks what is not saved. **Save**, or Ctrl+S, saves everything. Ctrl+Z works.
- New things go next to the others of their type, or to `res://game/`. Don't put yours in `addons/`: an update would
  replace them.
- **How an enemy thinks** is its *Who decides > Brain*. *Tactics* is a list: attack, defend or use a skill, on whom
  (the weakest, the next to act...), when (its HP, the target's HP, from turn 3, every 4 turns) and how often. *Before the rest*
  goes first. A tactic that would do nothing, like healing who is well, is skipped.
- **Moments**, beside the places of a battle, are what happens in the middle of it: a boss that talks at half of its HP, calls
  for help, changes the music or uses a skill. The list says when each one happens and what it does; the chosen one is below
  it, and what is said is in *Lines*. *Simulate* has them too.

  ![The moments of a battle](../assets/screenshots/editor_moments.png)

- **Balance**, below Home, has every battle in the order of its level, with how hard each one is, how long it takes and how
  many like it give a level. Write the *Level* that the party will have there, and press **Try**: the computer plays them
  in the background, a hundred times in each way. When you change an enemy, a skill or the party, the battles that have it
  become *Changed*, and *Try* repeats only those.
  Below are the **random battles**: each list is an area with a *Level* of its own, and its battles are tried at that level, with
  how often each one comes out. An area is as hard as its hardest battle, and its numbers are the average.

  ![The page Balance](../assets/screenshots/editor_balance.png)

- **How hard**, the last tab of a battle, has the details. *Simulate* tries it two levels below and above too, and says who does the
  most harm. *Fully charged* starts with the charge of everybody full and with every team attack that the party could learn:
  it warns you when that ends the battle in one turn, and says with what. The party has the equipment it starts with. *Easy* is right for the
  battles on the way, *Fair* for the ones that guard something, and *Hard* for a boss. After a defeat the player can try the
  same battle again, with the party as it was: *Can be tried again* turns that off. How different two equal blows can be is
  the *Damage Spread* of the rules.
- **Monster book** is the list of enemies that the player can read about, by number. Drag them to change the order. When the
  battles have enemies without a page, a button adds them; leave out the ones that are a secret. Choose the book of your
  game in *Home*.
- **Party orders** are what the player can tell the members to do alone, like *Heal first*. In their *Brain*, higher numbers of
  *Damage*, *Care* and *Support* make them prefer that. **Orders of the game** is the list to choose from, and the project
  setting *Godot Jrpg > Game > Orders* says which list the game uses.
- **How a skill looks**: *Animation*, *Runs to the target* and *Visual effect*, which can have a *Projectile*.
- **Import character** makes a character from a 3D model (`.glb`, `.gltf`, `.fbx`), which must already be in the project.
  It guesses the animations by their names, sets the height, and changes the materials for the PS2 ones.
- **Check the project** finds exits to nowhere, battles without enemies, missing files, animations and dialogue parts,
  maps without a way in, traits and effects that do nothing, and switches that nothing changes. It looks at the saved files.

- **Classes**: *Levels* say how many class points each one takes and which skills it teaches. *Mastery traits* stay when all
  are done. *Equipment* says what the class can wear; empty is everything. The commands *Teach a class* and *Change a
  class* use them in the story, and the player changes them in the menu.
- **Equipment**: *Model* is what the character holds. A weapon can have *Elements*, a *Visual effect*, need both hands, or give a
  skill or a status with its *Traits*. New kinds of weapon are in **Weapon types**.
- **Speakers** has the faces and the colours of who talks. The one of a new game is chosen in the project settings,
  *Godot Jrpg > Game > Cast*.

![A battle in the Database](../assets/screenshots/editor_battles.png)

## Events

- With nothing selected, the panel has every event of the map: click one to go to it. Later, the button with its name goes to another.
- Next to the name is what starts the commands and what is left of the event after them.
- **Add command** (Insert) has a search: write *money*, *shop* or *camera*. The right button on a command has the rest.
- A command goes after the selected one, or inside the selected branch. Drag it, or use the arrows, to move it.
- *If*, *Ask with choices* and *Repeat* have their own commands inside.
- The commands of a save point come with its scene. *Change it only here* makes a copy for this map.
- To use the same commands in many places, make a **Shared event** in the Database, and run it with *Run a shared event*.
- In the list: Ctrl+C, Ctrl+V and Ctrl+D copy, paste and duplicate, Alt+Up and Alt+Down move, and Delete deletes. Copied
  commands can be pasted in another event or map.

## Building a map

![A village made of pieces](../assets/screenshots/editor_pieces.png)

- **Build** opens the panel *Pieces*: houses, walls, fences, trees, paths, floors, furniture. Choose one and click on the map.
  Drag to make a row of walls, a floor or a wood. *New map* has empty meadows, a valley and ruins to start from.
- **R** turns the piece, **Esc** lets it go, and *Erase* takes out what you click or drag over. Ctrl+Z works: a drag is one step.
- A row that starts on the ground goes up and down with its hills. To see a house well on a slope, *Flatten* its place.
- Pieces go on a **grid**, so walls and paths meet. Trees and rocks are free, and *Different each time* turns and sizes each
  one a bit differently. Both can be changed after choosing a piece.
- Things can go on top of others: a crate on a table, a house on a *Platform*. *Stairs* go up to a platform behind them.
- All of them are in the node *Pieces* of the map. With nothing in the hand, click one to move it, turn it or delete it
  with the tools of Godot.
- If the fog hides the map from far away, turn off *View Environment* in the menu of the 3D view.
- **Your own pieces**: put a scene or a model (`.glb`) in a folder called `pieces` of your game, like
  `res://game/pieces/castle/gate.glb`. The folder is its group. A model stands on its origin and needs something to collide with:
  in Blender, a simple mesh whose name ends in `-colonly`.
- The more pieces are seen at once, the more the game has to draw. Some hundreds are fine; for thousands, use one model.

### Hills and paths

![The panel Ground](../assets/screenshots/editor_ground.png)

- **Ground** opens the panel. *Raise* and *Lower* work while the button of the mouse is held, *Smooth* makes slopes softer,
  and *Flatten* brings the ground to the height where you press. **Shift** turns raising into lowering.
- Choose a texture and drag to **paint** it: a path, cobbles, sand. The first texture cleans the paint.
- **[** and **]** change the size of the brush, and **Esc** ends. Each drag is one step for Ctrl+Z.
- Houses, trees, people and exits go up and down with the ground that they stand on.
- Steep places become **rock** alone, and nobody can climb where it is all rock. That is the way to close a map.
- *Look* changes the textures: a meadow, a desert, snow, dry land. For your own, copy a file of `demo/world/grounds/` to a
  folder called `grounds` of your game, and change its textures in the inspector.
- The valley of *New map* has hills, a wood and a path already.
- The maps that look like the village, the road or the ruins of the demo have a model as their ground, which can't be shaped.
  *Add ground* puts another one just below it, to go on from there.

### Water

![A river with a bridge](../assets/screenshots/editor_water.png)

- In the panel *Ground*, turn on **Water**: all the ground below the *Level* is under it. *Lower* the ground to make a lake or a
  river. Where the water touches the border of the map, it goes on to the horizon, like the sea.
- People walk through shallow water and stop where it is deeper than half a metre (*Wade Depth* of the node *Ground*). Enemies
  don't follow them into it either.
- *Build > On the Water* has a **bridge**, a **pier**, steps from the pier to the shore, a boat and lily pads. They stay on the
  water when its level or the ground below them changes. The bridge goes over ten metres, along Z: **R** turns it.
- *Lake*, *Sea* and *Swamp* are looks. For your own, copy a file of `demo/world/waters/` to a folder called `waters` of your game.
- *Lake and river* of *New map* has all of this to start from.

## The world

![The page World map](../assets/screenshots/editor_world.png)

One large outdoor map can join the towns and the dungeons, with a map of it in the menu. *New map* has two to start from: *World with a
coast* and *Huge empty meadow*, both of 256 metres. They have haze far away: what it hides isn't drawn, and that lets the game run.

*Database > Story > World map* is what the player sees with **M** (or the Select button of a gamepad), or in the menu:

- **Draw it** makes the picture from the ground, the water, the trees and the houses of the map. Draw it again after changing them.
  It reads the saved scene. Your own picture works too: put it in *Picture*.
- **Find places** adds the maps that the exits lead to, and the regions with a name. **Add place** makes any other. Drag them.
- The player can **travel** to a town after being there once. They arrive at the marker `From<name of the town's map>` of the world, or
  at the one in *Arrival*. Turn off *From far away* for a dungeon, and *Allows Travel* of a map that nobody may leave this way.
- A **spell or an item that flies** does the same with an animation, and also out of a dungeon: give it the effect *Flies to a known
  place*, and use it on the map. The player pays when they choose the place. The demo has the spell *Homeward* and the item
  *Swallow's Feather*. Turn off *They can fly away* in a map that has to keep the party, like before a boss. To make it the only way
  to travel, turn off *The player can travel* in the world map.
- *Hidden until visited* is for secrets, and *Condition* for places that the story opens.
- A step of a quest with a *Map* puts a star on the place of that map.

**Regions** are nodes `EncounterZone3D`, with a shape and a list of battles. The one with a *Display Name* shows it when the party comes in.
In the list, turn on *Seen on the map*: its enemies walk around the player instead of starting battles from nowhere. *Groups around* is
how many. A region without a list is safe.

Many equal trees, rocks and plants from *Build* are drawn together, so a world can have a thousand of them. Nothing has to be done for it.
Your own pieces are too, if they are models (`.glb`) and not scenes.

`demo/maps/kingdom.tscn` is the one of the demo. A script made its ground and its trees (`demo/world/source/make_kingdom.gd`).

### The corner map

While the player walks, a small round map in the corner shows what is around: the exits, the people (with a "!" if their *News*
say so), and a star where the quests go on. It needs no work: the game takes its picture from above when the player arrives, and in the
land of *World map* it uses that one. The player chooses in the settings whether the north is up, it turns with them, or it is off.

- *Map* of a step of a quest is where the star leads: to the exit, or to the right place if the player is there and *Who or what is there* has the
  name of a node of that map, like `Hunter` or a marker.
- *Corner map* of a map has your own picture (with what it shows, in metres) and a switch to do without it, like in a labyrinth.
- For a cave or a house with a roof, write in *Map Ceiling* a height below the roof, in metres.
- The leaves of the demo's trees are too thin to be seen from above, so only what is below them is in the picture.

## Horses

*Database > Characters > Horses* has what the party can ride: how fast it is, how it turns and how it sounds. A new one looks
like Clover, the horse of the demo. The party has one at a time.

- The command *Party > Give a horse* gives it, and tells the player which button calls it (**F**, or the left button of a gamepad:
  the action `mount` of the project). A party can also start with one.
- It comes when it is called, and waits where the player gets off. Talking, reading and opening chests make the player get off.
- Turn off *Allows Mount* of a map where nobody rides, like a house or a cave.
- At full speed it knocks over the enemies who are weak: the ones whose battle gives less than a part of the XP that the leader needs for the
  next level (*Knocks over below*, 0.2). *Trample* of an enemy on the map decides it for that one: always, or never.
- *Random battles* is how often they start while riding: 0.5 is half as often.
- For another animal, make a scene with a `MountVisual3D` and the model below it, looking to +Z, with the animations `idle`, `walk` and
  `run`, and a bone `saddle` where the rider sits. People need no animation to ride, if their bones have the names of KayKit's.
  `demo/mounts/source/make_horse.py` makes the horse.

## Skill boards

Database > **Skill boards** draws the hexagons that a character learns with skill points. Put the board in *Skill Board* of the character.

![A skill board in the Database](../assets/screenshots/editor_board.png)

- Click an empty hexagon to make a panel, and drag a panel to move it. Delete removes the chosen one. The wheel zooms, and the
  right button moves the view.
- A panel gives a skill, adds to a stat, or has any trait. Yellow ones are open from the start, and red ones do nothing yet or
  can't be reached.
- Below the board is the level that pays for all of it.

## Conversations

*Add > Talk > Conversation* shows a row for each line, with the face of who says it. A new person already has one.

![A conversation in the event editor](../assets/screenshots/editor_talk.png)

- **Enter** makes the next line, for who answers. Shift+Enter is a new row in the same line, and Alt+Up and Alt+Down move it.
- **Paste a script** reads a text from anywhere, with a name before each line: `Lyra: The stones are warm.`
- The list of names has the speakers of the game and the characters of the party. *Another name...* is for anyone else. Faces and
  moods are in Database > **Speakers**.
- After the gesture is the **emote**: a bubble over the head of who talks, like "!" or a drop of worry.
- **Aa** changes how the chosen words are seen: waves, shaking, bigger, another colour or a pause.
- **Then ask something** adds a question. Write the answers on the right, and add what each one does below it on the left.
- For conversations with many branches, use *Start a dialogue* with a file made in the screen Dialogue.
- Database > **Party talks** is what the party says when the player presses T. Each talk can have a condition, like a part of the
  story, and only needs its speakers to be in the party. Put a list in *Party Talks* of a map, or in the project settings for
  the whole game.

- A duplicated event shares its commands with the original, and the panel says so. *Change it only here* separates them.

## People

Select a person, and the panel **Event** has three tabs.

![The day of the people of a village](../assets/screenshots/editor_people.png)

- **Commands** is what happens when the player talks to them.
- **Person** is the rest. *Change the look* chooses the model. *Give a job* adds the commands of a shopkeeper, an innkeeper or
  someone with a quest, with its "!". Click the gestures to try them. Each line of the remarks is said when the player
  passes by. *News* shows a "!" while it is true, and *Is here if* says when they are on the map.
- **Draw the route**: click on the ground for each corner, and press Enter. A click on a place that exists uses it, and
  the places can be moved later like anything else. The map shows the route, and the circle of who walks around.
- **Day** has everybody on the map. Drag where a part of the day starts to change its hour, and click a part to edit it. Drag
  the line at the top to see on the map where everybody is at that hour, like whether the shop is still open.
- *Goes home at night* makes a day in one click: then draw the way to their door.
- The time only passes in a map with a *Time Speed* and a *Day Look*: *Turn on day and night* sets both. **Add event >
  Street lamp** lights up in the evening.
- Everything can be undone with Ctrl+Z.

## Random battles and quests

- Database > **Random battles** is a list of battles, with a weight for each: 20 comes out twice as often as 10.
  *Average distance* is how far the player walks between two of them.
- Put it in *Encounters* of the map, or use **Add event > Area of random battles** for a part of it. An area without
  a list is a safe place.
- Database > **Quests** has the steps and the rewards of a quest. A step with an *Enemy* is a hunt, and one with a
  *Condition* ends when it is true. A step without them ends with *Change a quest > Next step*, like when the player
  has to go back to someone.
- *Change a quest* starts it, and *If* with *Quest* makes people talk about it. The hunter of the demo's town does both.
- *Something to bring*, in a step, asks for a thing and how many. Having it doesn't end the step: the player hands it over at a
  notice board, or to someone with *Change a quest > Hand in*. *If* > *Quest* > *Is ready* is true when they have everything.
- *Take items or money* is for the events that ask for something without a quest.

## Notice boards

- Database > **Notice boards** is a list of requests, like the ones that hang in the towns of Dragon Quest XI. Each paper is a
  quest: a hunt, something to bring, or a dish to cook. *If* decides when it appears, and *Again after these days* makes it
  come back, for the ones that people always need.
- *Add event > Notice board* puts one on the map: choose its *Board*. It shows a paper for each request, and a "!" when one is new
  or ready. *Open a notice board* does the same from any event, like for somebody behind a desk.
- The board starts the quests, takes what they ask to bring and gives the reward. A hunt can end with a step without anything to do,
  like "Go back to the board": it ends when the player comes back.
- When the party cooks a dish that somebody asked for, the player can pack it instead of eating it.
- To put a star on the corner map, give the step the *Map* of the town and the name of the board in *Who or what is there*.

## Gathering and recipes

- *Add event > Something to gather* puts a plant on the map. *Finds* are the things it can give: a higher *Chance* means more
  often. *Regrow Distance* is how many metres the player walks before it grows again. Enemies give ingredients with *Loot*.
- An ingredient is an item without effects. Its *Ingredient Kinds* say what it counts as (make them in Database >
  **Ingredient kinds**), and its *Quality* makes the results better. Any item or equipment can be one too.
- Database > **Recipes**: each *Part* asks for one thing or for anything of a kind. Each *Result* has the quality that the
  ingredients must add up to, and the best one that is reached is made. The first needs 0.
- The party starts with the *Recipes* of its file. *Party > Teach a recipe* gives others.
- *Add event > Cauldron*, or the command *Party > Mix ingredients*, opens the menu. With *Recipes* in the command, only those
  can be made there, like in a forge.

## Thieves

- An enemy has *Things to steal*, below what it leaves. The *Chance* of each one is for a normal thief. An effect *Steal*
  makes any skill take them, and an enemy with that skill takes things from the party until it falls.
- Who has the trait *Thievery* opens locks and picks pockets up to a level. Give it to a class, a panel or a thing to wear.
  *Steal rate* makes stealing work more often.
- *Lock*, in any event of a map, closes it: with a *Key*, a *Level* or both. A chest behind a house, a door, a person who
  only talks to who has the letter.
- *Pockets*, in a person, are what a thief can take from them. *Caught Text* is what they say when they notice, and *Caught
  Commands* can do more: call a guard, close a shop, turn on a switch.
- *Check the project* finds locks that nobody could ever open.

## Bonds and romance

- Database > **Bonds**: one for each friend, with a *Player*, or a *Person* of a town by their name. Add levels with their
  points. The pencil next to *Scene* opens what they say in the dock "Event", and it is saved with the bond.
- *Loves*, *Likes* and *Dislikes* are gifts. A gift is any item, and one without effects is only that. Sell it somewhere.
- *They can be together* is for a romance, from the number of hearts that you choose. Only for adults.
- Database > **Team attacks**: what two or more do together. *Who starts* has the first one and its effects, and *Who follows* a
  skill for each of the others, which can be one they already have. A level of a bond teaches it with *Team attack*, or an event
  with *Teach a team attack*. The validator tells if nobody does.
- Database > **Bonds of the game**: the hero, who has a bond, and how many points a battle or a gift gives.
- The members of the party talk at a camp. For someone in a town, put the command *Spend time with someone* in their
  commands and choose the same *Bond* in the inspector.
- The condition *Bond* opens something for close friends or for a couple: a talk, a chest, a shop.

## Dates and other outings

- In a bond, *Going out together* has the places. Choose the map and write the name of a marker of it: they stand there and look
  where the marker looks. The pencil next to *Scene* opens what happens.
- In the scene, use *Ask with choices*, and in each answer *Change the mood of a date*. The numbers of *What happens* say how
  much mood a nice or a wonderful time needs.
- To see one at once, put the command *Go out with someone* in any event.

## Crafting, cooking and fishing

- Database > **Recipes** > *How it is made*: mixed in a cauldron, forged on an anvil, or cooked over a fire. *Add event* has the
  *Cauldron* and the *Anvil*, and a *Campfire* cooks.
- Database > **Meals**: what a meal gives, for how many battles, and the same in words for the player. A recipe of cooking makes it.
- Database > **Fish** and **Fish book**. *Add event* > *Fishing place* goes at the edge of the water: move its marker *Water* to
  where the bobber falls, and fill *What bites*.
- A fishing rod is an item: *New* > *Fishing rod*. Give it with the command *Give*, or sell it.

## Difficulty

- Database > **Difficulties**: traits for all the enemies, and how much XP and money they leave. *Difficulties of the game*
  has the ones that the player can choose. Without a list there are Easy, Normal and Hard, and with only one nobody asks.
- Make the battles for *Normal*: it is what the page *Balance* tries.

## Camping

- *Add event > Campfire* puts a fire with a tent. The party can rest until morning or evening, talk and mix. *Make camp* has
  the hours, the texts, and in *Talks* what the party says there (make a list in Database > **Party talks**).
- The places to sit and the camera are the markers in *Seats* and *View*: turn on *Editable Children* to move them.
- *Add event > Statue* saves the game and lets a character choose their skill panels again.

## Sound

- A map has *Music*, *Ambience* (the sound of the place) and *Footstep*. A battle has its *Music*.
- Database > **Music** and **Sounds** are the files with their volume. *Loop Start* is where a tune goes on after its end.
- Database > **Sounds of the game** has what the menus, the battles and the short tunes use. To have your own, duplicate
  it and choose the copy in the project settings: *Godot Jrpg > Game > Sounds*.
- Weapon types, visual effects, exits and speakers have their own sound too. A speaker's *Voice Pitch* is how deep they talk.
- Events can play and stop music, go back to the music of the map, and play a short tune or a sound.

## Camera and dialogues

- *Show a place or someone* moves the camera to a **Marker3D** (which looks to its -Z) or in front of
  a character. It comes back when the event ends, or before with *Back to the player*. *Fade* covers the screen.
- **Add event > Fixed camera** makes an area that is seen from its *View*. Change the size of its *Shape*.
- *Shows Speakers*, in *Start a dialogue*, puts the camera beside the two who talk.
- In a dialogue, `Maro: Get out! [#mood=angry]` uses another face of the speaker, `[#emote=surprise]` shows a bubble over them, and `[#animation=victory]` plays an
  animation of their character. For others than the party, the event has the name of the speaker or is the one running.

## Scenes

The button **Scene**, in the panel *Event*, shows the commands of an event in time, with a preview of what the player will see.

![The opening of the demo as a scene](../assets/screenshots/editor_scene.png)

- There is a row for the camera, for each character, for the words and for the sounds. Click a command to change it on the
  right, and drag it to put it before or after others. Drag the right side of a shot, a wait or a fade to change its time.
- Click or drag on the seconds to see any moment, or press play. Ctrl and the wheel make the rows wider or narrower.
- **New shot**: fly in the 3D view to what the camera must show, and press it. The first shot is a cut, and to the next ones the
  camera travels. **Retake** moves the chosen shot to what you see now.
- **Walk**: choose who, and click on the ground for each corner. The walks and the shots are drawn on the map, and their
  markers can be moved like anything else.
- **With the next** makes two commands happen together: a camera that moves while someone walks. They have a white side.
- **Ready-made** adds a small scene to change: two people who talk, someone who comes, a place, or a surprise.
- Double click a question or an *If* to see one of its branches, and *Back* to leave it. A branch starts with everybody in their
  place on the map, not where the commands before it left them.
- The time of the words is a guess, because the player decides when to go on. Sounds are not played, and battles, shops
  and menus take no time.
- Deleting a shot leaves its marker in *Shots*, because another command could use it.

## Games for tokens

- Database > **Games** has the slot machines and the poker tables, like the ones of a casino in Dragon Quest. A slot machine is a
  list of symbols: how many are on each reel, and what they give. The check warns when one gives back more than it takes.
- *Add event > Slot machine* or *Card table* puts one on the map: choose its *Game*. *Play for tokens* does the same from any event.
- *Sell tokens* lets somebody sell them for money, and *Give items or money* can give some. Nobody changes them back.
- Database > **Prize counters** is what they are good for. *Open a shop* opens one. A prize with *Only one of them* isn't there while
  the party has it.
- The demo has them all in `demo/maps/hall.tscn`: the house in the town with a golden star at the door.

## Arenas

- Database > **Arenas** has the places where the party fights for a rank, like the one of Dragon Quest VIII. A rank is a list of
  battles in a row, with *Healed between two battles* after each one, what it costs, and its prizes: one for the first time and
  another one for the rest. A rank opens when the one before was won, and a defeat only ends it.
- Turn off *The party can run away* in its battles. The **Balance** page tells how hard each one is alone: in a row they are harder.
- *Give a job > Runs an arena* makes somebody of the map offer it, and *Open an arena* does the same from any event.
- A rank that was won is the switch `arena/<file>/<number>`, from 1, for the people who talk about it. Add new ranks at the end.
- The demo has one in `demo/maps/pit.tscn`, down the stairs of the Lucky Hare.

### Arenas of monsters

- Database > **Monsters that join** has who the player can recruit. Each one is an enemy with a name of its own: it looks, fights and
  is as strong as that enemy, and grows a bit with its victories.
- *Add event > Monster that joins* puts one on a map: the player fights it, and then can take it along. To make its battle harder,
  give it another one in *Settings*. *Recruit a monster* does the same from any event, also without a fight.
- In an arena, *Who fights* says whether it is for the party or for the monsters. They fight three at a time and alone, and
  only their victories there give them levels.
- In a battle, *Party > Monster team* calls the ones that fight: they take the place of the party for some turns, once per battle, and the
  party rests meanwhile. How many turns and how much rest are in the group *Monster team* of the battle rules. Turn off *The monster team
  can be called* in a battle that the party must win alone.
- What certain monsters do together is a *Team attack* too: choose enemies in *Leader* and in each partner, also the same one twice, and
  add it to *What it does with others* of one of the monsters. The menu of the team tells the player which ones are possible.
- The demo has five of them, with four attacks for two or three, and the Bone League of Fenn in the pit.

## Adding to the tools

They are made from the classes of the project, so most things need no change here.

- **A command or condition:** extend `Command` or `Condition`. `EDITOR_MENU`, `EDITOR_TEXT` and `EDITOR_REQUIRED` say where
  it is in the menu, how it reads and what can't be empty. See `resources/events/commands/command.gd`.
- **A type in the Database:** add it to `TABS` in `database/database.gd`, and what a new one starts with to
  `JRPGLibrary.create_filled()`.
- **A rule of the check:** `validator/validator.gd`.

The scripts of the game are not `@tool`, so in the editor their objects only have their exported values: read and write
them with `get()` and `set()`, and never call their methods. `library.gd`, `validator.gd`, `project_setup.gd` and
`character_import.gd` don't need the editor, and `tests/unit/` tests them.

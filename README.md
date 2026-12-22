# [BotsHub]
BotsHub is an **AutoIt-based automation hub for Guild Wars**, written in AutoIt 😎

It provides a **single framework and interface** to run multiple bot scripts, with shared systems, consistent behavior, and easy extensibility.

> ⚠️ This bot operates autonomously (selling, salvaging, storing items, etc.).  
> Make sure valuable items are safely stored before running it.  
> The authors are not responsible for lost items or unintended behavior.

> ⚠️ Disclaimer: This project is not affiliated with or endorsed by ArenaNet - Guild Wars.

---

## Usage
To use it:

0. Run the game with no add-ons: NO Toolbox, NO cartography, NO reshade, nothing. Also use lowest graphics if possible.
1. Install **AutoIt (≥ 3.3.16.1)** 🛠️
2. Clone or download the repository (`<> Code → Download ZIP`) 📥
3. Extract the archive if needed
4. Run `BotsHub.au3` **using AutoIt** ▶️
5. Select a bot and press **Start** ✅

⚠️ Do **not** run individual bot files from `/src/`.  
⚠️ Make sure the Guild Wars client is running and logged in.

---

## Features
- Unified interface shared by all bots 🖥️
- Shared inventory, loot, farm, and title tracking 🎯
- Configurable item handling (pickup, identify, salvage, sell, buy, store) 📦
- Farm UI with build, equipment, and contextual information 🛡️
- Modular, plug-and-play bot system 🔌

---

## Existing Bots

### Farms

| Farm									| Purpose / Drops																|
| ------------------------------------- | ----------------------------------------------------------------------------- |
| A Chance Encounter					| Ministerial Commendations, faction skins										|
| Auspicious Beginnings					| War Supplies, festive items, gold, Vanguard points							|
| Cathedral of Flames (Cryptos)			| Rin Relics, Diessa Chalices, bones											|
| Dajkah Inlet Challenge				| Sunspear armor hero pieces													|
| Drake Flesh							| Drake flesh (kebob), golds													|
| Drazach Thicket (DragonMoss)			| Fibers, Gothic Defender, Echovald Shield, Ornate Shield						|
| Elite Tomes							| Elite tome of the chosen profession, from a hard mode boss					|
| Fish in a Barrel (Kournans)			| Q8 items, runes																|
| Glint’s Challenge						| Cloth of Brotherhood, hero armor, Destroyer cores								|
| Jaya Bluffs (Sensali)					| Feathers, bones																|
| Kappa									| Kappa shields, Celestial weapons, bones										|
| Minotaurs								| Materials																		|
| Missing Daughter (Jade Brotherhood)	| Q8 items, jade bracelets														|
| Moddok Crevice (Corsairs)				| Runes, Colossal Scimitar, Q8													|
| Nexus Challenge						| Mysterious armor hero pieces													|
| Presearing Iris						| Iris																			|
| Raptors								| Festive items, golds, materials, Asura points									|
| Skale Fins							| Skale fins (soup), low reqs													|
| Skrees								| Spears, feathers, paragon normal and elite tomes								|
| Spirit Slaves							| Q8 items, dust, bones															|
| Vaettirs								| Festive items, golds, materials, Norn points									|
| Wajjun Bazaar (Mantids)				| Celestial weapons, chitin, dust												|
| Zodiac								| Zodiac weapons, Ironwing bows, Vertebreakers, Nephilim Gavels, Amber chunks	|

### Vanquishes / Titles

| Area							| Title / Points						|
| ----------------------------- | ------------------------------------- |
| Ferndale						| Kurzick								|
| Drazach						| Kurzick								|
| Mount Qinkai					| Luxon									|
| Silent Surf					| Luxon									|
| Sulfurous Wastes				| Sunspear, Lightbringer				|
| Mirror of Lyss				| Lightbringer							|
| Magus Stones					| Asura									|
| Varajar Fells					| Norn									|
| Dalada Uplands				| Vanguard								|
| Secret Lair of the Snowmen	| Deldrimor								|
| Pre-Searing					| Legendary Defender of Ascalon (LDOA)	|

### Dungeons / Elite Zones

| Area							| Drops																	|
| ----------------------------- | --------------------------------------------------------------------- |
| Bogroot						| Froggy																|
| Shards of Orr (SoO)			| Dragon Bone Staff														|
| Slaver’s Exile				| Voltaic Spears														|
| FoW							| Obsidian Shards, Obsidian Edge, Shadow weapons						|
| FoW – Tower of Courage		| Obsidian Shards, dust													|
| Domain of Anguish				| Gemstones																|
| City of Torc'qua				| Margonite Gemstones													|
| Ravenheart Gloom				| Torment Gemstones														|
| Stygian Veil					| Stygian Gemstones														|
| Tunnels of the Forsaken		| E-blade																|
| Underworld					| Globs of Ectoplasm													|
| Underworld Pantheon			| Globs of Ectoplasm													|
| Kilroy						| Alcohol, Glacial Blades, Stone Summit Shield, Summit Warlord Shield	|

### Chest Runs

| Area		| Possible Drops											|
| --------- | --------------------------------------------------------- |
| Boreal	| Glacial Blades											|
| Pongmei	| Faction skins, Q8											|
| Tasca		| Magma Shield, Stone Summit Shield, Summit Warlord Shield	|

### Others
- Follower bot
- Inventory management
- Automatic Tonic consumer

---

## Repository Structure
- `BotsHub.au3`: Main launcher script that acts as a hub for all bots.
- `/lib/`: Common shared utility files and GWA2 interfacing logic.
- `/src/`: Plug-and-play bots. Each one is modular and can be independently added or removed.
- `CREDITS.md`, `LICENSE`, `README.md`

---

## Adding Your Own Bots
1. Add `<Name of your bot>.au3` to `src/<folder>/` 📂
2. Add an include line in `BotsHub.au3`:
	```autoit
	#include 'src/<folder>/<Name>.au3'
	```
3. Add the farm to the `$AVAILABLE_FARMS` list with its name <Name> (use | as a separator) ✏️
4. Add a line in `FillFarmMap` with your farm function, inventory space, and duration:
	```autoit
	AddFarmToFarmMap('Asuran', AsuranTitleFarm, 5, $ASURAN_FARM_DURATION)
	```
And that’s it! 🎉 No duplicated logic required.

### Recorded bots
A recording made with **Action Recorder** (saved in `conf/recordings`) becomes a bot once it is moved to
`src/farms`, `src/missions`, `src/runs`, `src/vanquishes`, `src/titles` or `src/utilities`: it is listed in
that category and plays exactly what was recorded (the Action Playback settings are only for testing).
Press **Reload** next to the bot search box to pick up new files without restarting.

### Title bots
**Titles > Vanquisher**, **Titles > Cartographer** and **Titles > Cartographer + Vanquisher** (both at once) read from the game which areas are vanquished and which parts of
the world map are uncovered, travel to the next map left to do and run the Auto bot it needs.
- `conf/title_routes.ini`: which exit leads where, learned while playing.
- `conf/title_skipped.ini`: maps that failed twice, always skipped for every character. Remove a line to try that map again.
- Missions are not played by themselves: put a recording in `src/titles/missions`, named `<map ID>_<name>.json`.
  The Cartographer lists the missions left to uncover with their map ID.

### Campaign chains
The **Campaign** category lists Prophecies, Factions, Nightfall and EotN (plus any other campaign found in the file names). Recordings in `src/campaign` (subfolders allowed) are chained into the bot of their campaign.
Name the files `<index>_<campaign>_<class or faction>_<name>.json`, which Action Recorder does for you
when a campaign is chosen on its Main tab:
- `0001_Prophecies_All_Leaving Ascalon.json`: step 1, played by every class (`All`, or no class part at all)
- `0002_Prophecies_Warrior_Warrior Test.json`: step 2, for warriors
- `0040_Factions_Kurzick_Kurzick Side.json`, `0041_Factions_Warrior-Kurzick_Quest.json`: steps for one faction

The steps are played in index order. At each index, the character plays the recording made for its class
and faction, else the one for every class, and skips the step when there is none. The Main tab of a
Campaign bot sets the class (the character's own by default), the faction and the step to stop after.
Click a step in its list to resume from it.

Progress is kept for each character: completed steps get a checkmark in the list of steps, an arrow marks the step
being played (or the next one), and a bar shows how much of the campaign is done. **Clear checkmarks** starts over.

**EotN** comes with its whole storyline, from Kaineng Center to the Great Destroyer (steps 1 to 29). These steps are
written instead of recorded: they find their way on the map and use the party of the Team tab, in normal mode.
The format is described in `src/campaign/README.md`, to change them or write others.
**Dev tools > Campaign Tests** plays a small fake campaign (`src/devtools/campaign-tests`) that checks how these steps find their way.

When a dialog does not work, tick **Debug log** in the Options tab: each run then writes a file in `logs/runs` with the console,
the maps, every dialog window with all the options it offers, and the dialogs sent. A dialog the NPC did not offer is marked
`*** NOT OFFERED`. Run the Action Recorder with it to log the dialogs while you play yourself.

### Take over
**Take over**, next to the start button, holds any bot in the middle of a run so that you can play yourself. **Continue bot** lets it go
on from where it was. The debug log and the recording of the written campaign steps go on in the meantime, with what you do.

---

## FAQ
Before reporting bugs, make sure you are using the latest version of AutoIt and BotsHub ⚡

<details>
<summary><strong>Q: The bot is stuck and does not continue or return to town.</strong></summary>

Too many possible causes. Please provide:
- Bot name
- When it stopped (during farm, inventory, travel, etc.)
- Last console logs
- Whether it happens consistently
</details>

<details>
<summary><strong>Q: The game crashes or disconnects.</strong></summary>

Some degree of crash or disconnect is normal and happens to all bots.
If it happens too often, make sure you are running the game at lowest quality and with no add-ons.
</details>

<details>
<summary><strong>Q: My character's name does not appear in the left dropdown.</strong></summary>

Check your system locale. Set it to English and that should fix the problem.
</details>

<details>
<summary><strong>Q: How can I change what items the bot sells?</strong></summary>

Most options are configurable in the interface.  
Advanced customization requires manual file edits ✏️
</details>

<details>
<summary><strong>Q: Heroes are not added or skill bars are not set.</strong></summary>

Not all farms auto-configure heroes.  
Make a team for 4, 6 and 8-man parties in the **Team** tab, by hand or with **Import current party**, and tick automatic setup for the bot:
it uses the team made for the party size of the outpost it is in. The teams are shared by all bots (`conf/teams.json`) 🛡️
</details>

<details>
<summary><strong>Q: Error: 'Variable subscript badly formatted' (`Local $map[]`).</strong></summary>

Your AutoIt version is too old.  
Update to **AutoIt ≥ 3.3.16.1** 🆙
</details>

<details>
<summary><strong>Q: Error: 'not accessible variable' in `/lib/Utils.au3`.</strong></summary>

Reinstall AutoIt 🔄
</details>

<details>
<summary><strong>Q: The bot sold an expensive item. Can it be recovered?</strong></summary>

No. Items cannot be recovered.  
Always store valuable items before running the bot 💎
</details>

<details>
<summary><strong>Q: Data tracking does not work ('Failed to load sqlite').</strong></summary>

SQLite must be installed and accessible by AutoIt.  
DLL and UDF files are included in the repository
</details>

<details>
<summary><strong>Q: Do you have a 'YYY' bot?</strong></summary>

If it is not listed, it does not exist ❌  
PvP bots will not be added  
You are welcome to create and contribute new bots 👍
</details>

---

## 📌 Planned Features

- 💡🕓 **Improve the Pongmei chest farm with Tasca chest farm capabilities**
- 💡💭 **Pahnai Salad - Iboga Petals farm**
- 💡💭 **Bandit raid**
- 🧠💭 **Nicholas the traveler items (gifties)**
- 🧠💭 **Improve crash recovery**

**Legend:**  
Priority → 🔥 High | ⚡ Medium | 💡 Low | 🧠 None  
Status → ✅ Done | 🔄 In progress | 🛠️ Broken | 🕓 Planned | 💭 Wishlist

---

## Dependencies
- [AutoIt JSON UDF](https://github.com/Sylvan86/autoit-json-udf) 📝
- [SQLite UDF](https://www.autoitscript.com/autoit3/pkgmgr/sqlite/) 💾

---

## License
Apache License 2.0 ⚖️ — see the [LICENSE](LICENSE) file

---

## Author

Made by caustic-kronos 😎  
Also known as: Kronos, Night, Svarog

Feel free to reach out or contribute! 💬
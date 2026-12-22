#CS ===========================================================================
; Licensed under the Apache License, Version 2.0 (the 'License');
; you may not use this file except in compliance with the License.
; You may obtain a copy of the License at
; http://www.apache.org/licenses/LICENSE-2.0
;
; Unless required by applicable law or agreed to in writing, software
; distributed under the License is distributed on an 'AS IS' BASIS,
; WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
; See the License for the specific language governing permissions and
; limitations under the License.
;
; Title tour: the Vanquisher and Cartographer title bots. They go from map to map by themselves, and run on each
; the Auto bot it needs: Auto Vanquish, or Auto Explore limited to what is left to uncover on the world map.
;
; - What is left to do is read from the game (Utils-Completion.au3): areas vanquished, squares of the world map explored.
; - Which exit of a map leads where is not in the game memory. The bot learns it: the exits of each map it enters are
;   read from the game, and where they lead is written down when it goes through them. An exit not taken yet
;   is tried when it is close, on the world map, to a map that is left to do.
; - What was learned is kept in conf/title_routes.ini, for every character: [map ID] exits = x|y|world x|world y|map, ...
;   (map: 0 not known yet), squares = column|row, ... that can be uncovered from the map, missed = those that could not be.
; - A map that failed $TITLE_TOUR_MAX_FAILURES times (wipes, foes left, stuck, too long) is written to conf/title_skipped.ini and always skipped
;   from then on. Removing its line there makes the bot try it again.
; - Each step goes to the cheapest thing to do: a map left to do that is known to be a few exits away, or an exit to try.
; - Missions: recordings of Action Recorder in src/titles/missions, named <map ID>_<name>.json, are played by the
;   Cartographer once the rest is done, when their part of the world map is not uncovered. Missions without a recording are listed.
#CE ===========================================================================

#include-once
#RequireAdmin
#NoTrayIcon

#include <Array.au3>
#include <File.au3>
#include '../../lib/GWA2.au3'
#include '../../lib/GWA2_ID.au3'
#include '../../lib/GWA2_ID_Maps.au3'
#include '../../lib/Utils.au3'
#include '../../lib/Utils-Agents.au3'
#include '../../lib/Utils-Storage.au3'
#include '../../lib/Utils-Party.au3'
#include '../../lib/Utils-Pathing.au3'
#include '../../lib/Utils-Completion.au3'
#include '../auto/AutoSweep.au3'
#include '../auto/AutoVanquish.au3'
#include '../utilities/ActionPlayback.au3'
#include '../utilities/SharedLootFilter.au3'

Opt('MustDeclareVars', True)

Global Const $VANQUISHER_INFORMATIONS = 'Works on the Vanquisher titles: vanquishes the areas not vanquished yet, one after the other.' & @CRLF _
	& '- The areas already vanquished are read from the game.' & @CRLF _
	& '- It travels to an outpost, walks through the exits to the next area, and runs Auto Vanquish there.' & @CRLF _
	& '- Exits it has not taken before are tried when they are close to an area to vanquish. Where they lead is remembered' & @CRLF _
	& '  (conf/title_routes.ini), so it wanders less and less.' & @CRLF _
	& '- Only outposts you have unlocked are used. Areas it finds no way to are listed at the end.' & @CRLF _
	& '- An area that failed twice is written to conf/title_skipped.ini and always skipped. Remove its line there to try it again.' & @CRLF _
	& '- Needs hard mode, and a team with builds that can be played from skill 1 to 8.' & @CRLF _
	& '- Outposts have places for 4, 6 or 8. Make a team for each in the Team tab and tick automatic team setup: the bot' & @CRLF _
	& '  uses the one that fits. Without it, heroes kicked by a small outpost are added again in the next one.'
Global Const $CARTOGRAPHER_INFORMATIONS = 'Works on the Cartographer titles: goes to the maps that are not fully uncovered on the world map.' & @CRLF _
	& '- What is uncovered is read from the game, so only the parts left to uncover are walked to.' & @CRLF _
	& '- Cartographer: towns and explorable areas are explored, in normal mode. Foes are only fought when they come close.' & @CRLF _
	& '- Cartographer + Vanquisher: explorable areas not vanquished yet are vanquished first, in hard mode, towns are explored.' & @CRLF _
	& '- Exits it has not taken before are tried when they are close to a map to uncover. Where they lead is remembered' & @CRLF _
	& '  (conf/title_routes.ini), so it wanders less and less.' & @CRLF _
	& '- Only outposts you have unlocked are used. Maps it finds no way to are listed at the end.' & @CRLF _
	& '- A map that failed twice is written to conf/title_skipped.ini and always skipped. Remove its line there to try it again.' & @CRLF _
	& '- Outposts have places for 4, 6 or 8. Make a team for each in the Team tab and tick automatic team setup: the bot' & @CRLF _
	& '  uses the one that fits.' & @CRLF _
	& '- Missions need a recording: record one with Action Recorder, starting in its outpost, and move the file to' & @CRLF _
	& '  src/titles/missions as <map ID>_<name>.json. The missions left to uncover are listed with their map ID.'
Global Const $TITLE_TOUR_DURATION = 4 * 60 * 60 * 1000

Global Const $TITLE_TOUR_ROUTES_FILE = @ScriptDir & '\conf\title_routes.ini'
; Maps always skipped: [vanquish] and [explore] map ID = name, reason, date; [failures] vanquish or explore and map ID = failures so far
Global Const $TITLE_TOUR_SKIPPED_FILE = @ScriptDir & '\conf\title_skipped.ini'
Global Const $TITLE_TOUR_MISSIONS_FOLDER = @ScriptDir & '\src\titles\missions\'

; Title farms: farm name, vanquish, explore, campaign (0: all, but no vanquishes in Eye of the North, which has no Vanquisher title), continent to explore (-1: all)
Global Const $TITLE_TOUR_FARMS[][5] = [ _
	['Vanquisher',							True,	False,	0,								-1], _
	['Vanquisher Prophecies',				True,	False,	$ID_CAMPAIGN_PROPHECIES,		-1], _
	['Vanquisher Factions',					True,	False,	$ID_CAMPAIGN_FACTIONS,			-1], _
	['Vanquisher Nightfall',				True,	False,	$ID_CAMPAIGN_NIGHTFALL,			-1], _
	['Vanquisher EotN',						True,	False,	$ID_CAMPAIGN_EOTN,				-1], _
	['Cartographer',						False,	True,	0,								-1], _
	['Cartographer Prophecies',					False,	True,	$ID_CAMPAIGN_PROPHECIES,								$ID_Continent_Kryta], _
	['Cartographer Factions',					False,	True,	$ID_CAMPAIGN_FACTIONS,								$ID_Continent_Cantha], _
	['Cartographer Nightfall',					False,	True,	$ID_CAMPAIGN_NIGHTFALL,								$ID_Continent_Elona], _
	['Cartographer EotN',					False,	True,	$ID_CAMPAIGN_EOTN,								$ID_Continent_Kryta], _
	['Cartographer + Vanquish',				True,	True,	0,								-1], _
	['Cartographer + Vanquish Prophecies',		True,	True,	$ID_CAMPAIGN_PROPHECIES,								$ID_Continent_Kryta], _
	['Cartographer + Vanquish Factions',		True,	True,	$ID_CAMPAIGN_FACTIONS,								$ID_Continent_Cantha], _
	['Cartographer + Vanquish Nightfall',		True,	True,	$ID_CAMPAIGN_NIGHTFALL,								$ID_Continent_Elona], _
	['Cartographer + Vanquish EotN',		True,	True,	$ID_CAMPAIGN_EOTN,								$ID_Continent_Kryta] _
]
; Continent, campaign it is named after, index of its cartographer title. Eye of the North is on the continent of Prophecies.
Global Const $TITLE_TOUR_CONTINENTS[][3] = [ _
	[$ID_Continent_Kryta, 'Prophecies', 1], _
	[$ID_Continent_Cantha, 'Factions', 2], _
	[$ID_Continent_Elona, 'Nightfall', 18] _
]

; Festival versions of towns count as the town: they have its place on the world map and its exits
Global Const $TITLE_TOUR_FESTIVAL_MAPS[][2] = [ _
	[$ID_LIONS_ARCH_HALLOWEEN, $ID_LIONS_ARCH_DEFAULT], _
	[$ID_LIONS_ARCH_WINTERSDAY, $ID_LIONS_ARCH_DEFAULT], _
	[$ID_LIONS_ARCH_CANTHANS_NEW_YEAR, $ID_LIONS_ARCH_DEFAULT], _
	[$ID_ASCALON_CITY_WINTERSDAY, $ID_ASCALON_CITY_DEFAULT], _
	[$ID_DROKNARS_FORGE_HALLOWEEN, $ID_DROKNARS_FORGE_DEFAULT], _
	[$ID_DROKNARS_FORGE_WINTERSDAY, $ID_DROKNARS_FORGE_DEFAULT], _
	[$ID_TOMB_OF_THE_PRIMEVAL_KINGS_HALLOWEEN, $ID_TOMB_OF_THE_PRIMEVAL_KINGS_DEFAULT], _
	[$ID_SHING_JEA_MONASTERY_DRAGON_FESTIVAL, $ID_SHING_JEA_MONASTERY_DEFAULT], _
	[$ID_SHING_JEA_MONASTERY_CANTHAN_NEW_YEAR, $ID_SHING_JEA_MONASTERY_DEFAULT], _
	[$ID_KAINENG_CENTER_ANNIVERSARY_AND_DRAGON_FESTIVAL, $ID_KAINENG_CENTER_DEFAULT], _
	[$ID_KAMADAN_JEWEL_OF_ISTAN_HALLOWEEN, $ID_KAMADAN_JEWEL_OF_ISTAN_DEFAULT], _
	[$ID_KAMADAN_JEWEL_OF_ISTAN_WINTERSDAY, $ID_KAMADAN_JEWEL_OF_ISTAN_DEFAULT], _
	[$ID_KAMADAN_JEWEL_OF_ISTAN_CANTHAN_NEW_YEAR, $ID_KAMADAN_JEWEL_OF_ISTAN_DEFAULT], _
	[$ID_EYE_OF_THE_NORTH_WINTERSDAY, $ID_EYE_OF_THE_NORTH_DEFAULT] _
]
; The version of those towns that is open today
Global Const $TITLE_TOUR_TOWNS_TODAY[][2] = [ _
	[$ID_LIONS_ARCH_DEFAULT, $ID_LIONS_ARCH], _
	[$ID_ASCALON_CITY_DEFAULT, $ID_ASCALON_CITY], _
	[$ID_DROKNARS_FORGE_DEFAULT, $ID_DROKNARS_FORGE], _
	[$ID_TOMB_OF_THE_PRIMEVAL_KINGS_DEFAULT, $ID_TOMB_OF_THE_PRIMEVAL_KINGS], _
	[$ID_SHING_JEA_MONASTERY_DEFAULT, $ID_SHING_JEA_MONASTERY], _
	[$ID_KAINENG_CENTER_DEFAULT, $ID_KAINENG_CENTER], _
	[$ID_KAMADAN_JEWEL_OF_ISTAN_DEFAULT, $ID_KAMADAN_JEWEL_OF_ISTAN], _
	[$ID_EYE_OF_THE_NORTH_DEFAULT, $ID_EYE_OF_THE_NORTH] _
]

Global Const $TITLE_TOUR_MAP_COUNT = 877
; Kinds of maps
Global Const $TITLE_TOUR_OTHER = 0
Global Const $TITLE_TOUR_AREA = 1
Global Const $TITLE_TOUR_TOWN = 2
Global Const $TITLE_TOUR_MISSION = 3
; Columns of the table of maps
Global Enum $TITLE_MAP_KIND, $TITLE_MAP_CAMPAIGN, $TITLE_MAP_CONTINENT, $TITLE_MAP_VANQUISHABLE, _
	$TITLE_MAP_LEFT, $TITLE_MAP_TOP, $TITLE_MAP_RIGHT, $TITLE_MAP_BOTTOM, $TITLE_MAP_PARTY, $TITLE_MAP_COLUMNS
; Columns of the exits of a map
Global Enum $TITLE_EXIT_X, $TITLE_EXIT_Y, $TITLE_EXIT_WORLD_X, $TITLE_EXIT_WORLD_Y, $TITLE_EXIT_TO, $TITLE_EXIT_COLUMNS

; Cost of a step: an exit to take is 1
Global Const $TITLE_TOUR_COST_TRAVEL = 1.5
Global Const $TITLE_TOUR_COST_SMALL_PARTY = 0.25
Global Const $TITLE_TOUR_COST_UNKNOWN = 1
; World map units that are as costly as an exit, when guessing where an unknown exit leads
Global Const $TITLE_TOUR_COST_DISTANCE = 75
; An exit not taken yet is tried when a map left to do is closer than this on the world map, an outpost not seen yet
; is gone to when one is closer than this
Global Const $TITLE_TOUR_EXIT_REACH = 96
Global Const $TITLE_TOUR_OUTPOST_REACH = 400
; Failures on a map before it is left out
Global Const $TITLE_TOUR_MAX_FAILURES = 2
Global Const $TITLE_TOUR_INVENTORY_SPACE = 5
Global Const $TITLE_TOUR_WALK_TIMEOUT_MS = 20 * 60 * 1000
Global Const $TITLE_TOUR_MAX_STUCK = 10
; Next to an exit: the rest is walked straight through it
Global Const $TITLE_TOUR_EXIT_CLOSE = 500
; An exit further than this from the walkable area is not one that can be walked to
Global Const $TITLE_TOUR_EXIT_FAR = 1500

Global $title_tour_vanquish = False
Global $title_tour_explore = False
Global $title_tour_campaign = 0
Global $title_tour_continent = -1
; Maps of the game: [map ID][$TITLE_MAP_...]
Global $title_tour_maps[1][1]
Global $title_tour_maps_ready = False
; What was learned: String(map ID) -> exits array, squares array [n][2], squares that could not be uncovered 'column|row' -> True
Global $title_tour_exits[]
Global $title_tour_squares[]
Global $title_tour_missed[]
; Maps always skipped, from the file: 'vanquish <map ID>' or 'explore <map ID>' -> True
Global $title_tour_skipped[]
; This run: maps done, outposts and exits that failed
Global $title_tour_done[]
Global $title_tour_closed_outposts[]
Global $title_tour_closed_exits[]
; True when the map the player is in cannot be gone on from (failed, or wrong mode): travel first
Global $title_tour_must_travel = False
; Names of the heroes in the party at the start
Global $title_tour_heroes[0]
; Read once per plan
Global $title_tour_vanquished_bits = Null
Global $title_tour_unlocked_bits = Null


#Region Bot
;~ Vanquisher and Cartographer bots
Func TitleTourFarm()
	Local $row = -1
	For $i = 0 To UBound($TITLE_TOUR_FARMS) - 1
		If $TITLE_TOUR_FARMS[$i][0] == $farm_name Then $row = $i
	Next
	If $row == -1 Then
		Error('Unknown title bot: ' & $farm_name)
		Return $PAUSE
	EndIf
	If TitleTourIsPresearing(GetMapID()) Then
		Error('Not possible in pre-Searing Ascalon')
		Return $PAUSE
	EndIf
	$title_tour_vanquish = $TITLE_TOUR_FARMS[$row][1]
	$title_tour_explore = $TITLE_TOUR_FARMS[$row][2]
	$title_tour_campaign = $TITLE_TOUR_FARMS[$row][3]
	$title_tour_continent = -1
	Local $none[]
	$title_tour_done = $none
	$title_tour_closed_outposts = $none
	$title_tour_closed_exits = $none
	$title_tour_must_travel = False
	Local $heroes[GetHeroCount()]
	For $i = 0 To UBound($heroes) - 1
		$heroes[$i] = PartyHeroName(PartyHeroCatalogID($i + 1))
	Next
	$title_tour_heroes = $heroes
	TitleTourReadMaps()
	TitleTourLoadRoutes()
	TitleTourLoadSkipped()

	Local $result = $SUCCESS
	If Not $title_tour_explore Then
		$result = TitleTourRun()
	Else
		For $i = 0 To UBound($TITLE_TOUR_CONTINENTS) - 1
			If $TITLE_TOUR_FARMS[$row][4] <> -1 And $TITLE_TOUR_FARMS[$row][4] <> $TITLE_TOUR_CONTINENTS[$i][0] Then ContinueLoop
			$title_tour_continent = $TITLE_TOUR_CONTINENTS[$i][0]
			$title_tour_must_travel = False
			Notice('Uncovering ' & ($title_tour_campaign == $ID_CAMPAIGN_EOTN ? 'Eye of the North' : $TITLE_TOUR_CONTINENTS[$i][1]))
			If Not $title_tour_vanquish And $title_tour_campaign <> $ID_CAMPAIGN_EOTN And IsTitleMaxed($TITLE_TOUR_CONTINENTS[$i][2]) Then
				Notice('The Cartographer title of ' & $TITLE_TOUR_CONTINENTS[$i][1] & ' is already complete')
				ContinueLoop
			EndIf
			If Not CartographyLoadMask($title_tour_continent) Or Not TitleTourGoToContinent() Then
				If $runtime_status <> 'RUNNING' Then Return $PAUSE
				Warn('No unlocked outpost to go to in ' & $TITLE_TOUR_CONTINENTS[$i][1] & ', leaving it out')
				ContinueLoop
			EndIf
			$result = TitleTourRun()
			If $result <> $SUCCESS Then ExitLoop
			$result = TitleTourMissions()
			If $result <> $SUCCESS Then ExitLoop
		Next
	EndIf
	; Nothing left to do: no point in starting over
	If $result == $SUCCESS Then $runtime_status = 'WILL_PAUSE'
	Return $result
EndFunc


;~ Goes from map to map until nothing is left to do that can be got to
Func TitleTourRun()
	Local $lastMap = -1
	While $runtime_status == 'RUNNING'
		If Not TitleTourWaitLoaded() Then
			Error('The map does not load, stopping')
			Return $FAIL
		EndIf
		If $title_tour_explore And Not CartographyRead() Then
			Error('The explored part of the world map cannot be read, stopping')
			Return $FAIL
		EndIf
		TitleTourReadCompletion()

		; Bags: the inventory is only cleared in town
		If CountSlots(1, _Min($bags_count, 4)) < $TITLE_TOUR_INVENTORY_SPACE Then
			InventoryManagementBeforeRun(SharedLootShouldSellItem, SharedLootShouldStoreItem, True)
			If CountSlots(1, $bags_count) < $TITLE_TOUR_INVENTORY_SPACE Then
				Notice('Inventory full, pausing.')
				Return $PAUSE
			EndIf
			ContinueLoop
		EndIf

		Local $mapID = TitleTourMap(GetMapID())
		Local $inTown = GetMapType() == $ID_OUTPOST
		If $inTown Then
			$title_tour_must_travel = False
			If Not TitleTourPrepareTown() Then Return $PAUSE
		ElseIf $title_tour_vanquish And Not GetIsHardMode() Then
			$title_tour_must_travel = True
		EndIf
		If $mapID <> $lastMap Then TitleTourLearnMap($mapID)
		$lastMap = $mapID

		If Not $title_tour_must_travel And TitleTourNeeds($mapID) Then
			Local $done = TitleTourDoMap($mapID)
			If $runtime_status <> 'RUNNING' Then Return $PAUSE
			If Not $done And Not $inTown Then $title_tour_must_travel = True
			ContinueLoop
		EndIf

		; [outpost to travel to, 0 for none; index of the exit to take; text]
		Local $step = TitleTourPlan($mapID)
		If Not IsArray($step) Then
			TitleTourReport()
			Return $SUCCESS
		EndIf
		Info($step[2])
		If $step[0] <> 0 Then
			If TravelToOutpost(TitleTourTownToday($step[0]), $district_name) == $FAIL Then
				$title_tour_closed_outposts[String($step[0])] = True
			EndIf
			$lastMap = -1
		Else
			TitleTourTakeExit($mapID, $step[1])
			; Even when the exit leads back to the same map
			$lastMap = -1
		EndIf
	WEnd
	Return $PAUSE
EndFunc


;~ Runs the Auto bot the map needs, True when the map is done
Func TitleTourDoMap($mapID)
	Local $name = PathingMapName($mapID)
	Local $result = $SUCCESS
	Local $kind = 'vanquish'
	Local $here = GetMapID(), $type = GetMapType()
	If TitleTourNeedsVanquish($mapID) Then
		Notice('Next: vanquishing ' & $name)
		$result = AutoVanquishFarm()
		If $runtime_status <> 'RUNNING' Then Return False
		If $result == $SUCCESS Then
			; The game marks the area as vanquished a moment later
			$title_tour_done[String($mapID) & ' vanquish'] = True
		EndIf
	EndIf
	If $result == $SUCCESS And TitleTourNeedsExploration($mapID) Then
		$kind = 'explore'
		Notice('Next: exploring ' & $name & ', ' & UBound(TitleTourSquaresLeft($mapID)) & ' square(s) of the world map to uncover')
		$result = AutoSweepCartography('Cartographer')
		If $runtime_status <> 'RUNNING' Then Return False
		; Left the map, or kicked out of it: not explored to the end
		If GetMapID() <> $here Or GetMapType() <> $type Then $result = $FAIL
		If $result == $SUCCESS Then
			CartographyRead()
			TitleTourKeepMissed($mapID)
			$title_tour_done[String($mapID) & ' explore'] = True
		EndIf
	EndIf
	If $result == $SUCCESS Then
		Notice($name & ' is done')
		Return True
	EndIf
	; Disconnected: not the fault of the map
	If GetMapID() == 0 Then Return False
	Local $reason = 'gave up after ' & Round(100 * $auto_sweep_seen_count / _Max(1, $pathing_walkable_count)) & '% of the map'
	If $auto_sweep_wipes > 0 Then $reason &= ', ' & $auto_sweep_wipes & ' wipe(s)'
	If GetMapID() <> $here Or GetMapType() <> $type Then
		$reason &= ', out of the map before the end'
	ElseIf $kind == 'vanquish' Then
		$reason &= ', ' & GetFoesToKill() & ' foe(s) left'
	EndIf
	TitleTourNoteFailure($mapID, $kind, $reason)
	Return False
EndFunc


;~ Mode and team, in town. False when the bot cannot go on.
Func TitleTourPrepareTown()
	If GetIsHardMode() <> $title_tour_vanquish Then
		SwitchMode($title_tour_vanquish ? $ID_HARD_MODE : $ID_NORMAL_MODE)
		Local $timer = TimerInit()
		While GetIsHardMode() <> $title_tour_vanquish And TimerDiff($timer) < 5000
			Sleep(250)
		WEnd
		If $title_tour_vanquish And Not GetIsHardMode() Then
			Error('Could not switch to hard mode: this character has to unlock it first')
			Return False
		EndIf
	EndIf
	If IsTeamAutoSetup() Then
		EnsureTeamForCurrentMap()
	Else
		TitleTourAddHeroesAgain()
	EndIf
	Return True
EndFunc


;~ Without automatic team setup: small outposts kick heroes, those the bot started with are added again in the next one
Func TitleTourAddHeroesAgain()
	Local $wanted = _Min(UBound($title_tour_heroes), MapPartySize() - 1)
	If GetHeroCount() >= $wanted Then Return
	Info('Adding the heroes again: ' & GetHeroCount() & ' of ' & $wanted & ' in the party')
	Local $joined[0]
	For $i = 0 To UBound($title_tour_heroes) - 1
		If GetHeroCount() < $wanted And AddHeroAndWait($title_tour_heroes[$i]) == 0 Then
			; Not tried again at every outpost
			Warn($title_tour_heroes[$i] & ' could not be added')
			ContinueLoop
		EndIf
		_ArrayAdd($joined, $title_tour_heroes[$i])
	Next
	$title_tour_heroes = $joined
EndFunc


;~ Travels to an unlocked outpost of the continent to uncover, unless already there: the game only holds the world map of one continent
Func TitleTourGoToContinent()
	TitleTourWaitLoaded()
	If $title_tour_maps[TitleTourMap(GetMapID())][$TITLE_MAP_CONTINENT] == $title_tour_continent Then Return True
	TitleTourReadCompletion()
	Local $tries = 0
	; The largest party first: the bigger towns
	For $party = 8 To 1 Step -1
		For $mapID = 1 To $TITLE_TOUR_MAP_COUNT - 1
			If $title_tour_maps[$mapID][$TITLE_MAP_CONTINENT] <> $title_tour_continent Or $title_tour_maps[$mapID][$TITLE_MAP_PARTY] <> $party Then ContinueLoop
			If Not TitleTourCanTravelTo($mapID) Then ContinueLoop
			If $runtime_status <> 'RUNNING' Or $tries >= 3 Then Return False
			If TravelToOutpost(TitleTourTownToday($mapID), $district_name) <> $FAIL Then Return True
			$title_tour_closed_outposts[String($mapID)] = True
			$tries += 1
		Next
	Next
	Return False
EndFunc


;~ Missions with something left to uncover: those with a recording are played, the others are listed
Func TitleTourMissions()
	CartographyRead()
	Local $missing = ''
	For $mapID = 1 To $TITLE_TOUR_MAP_COUNT - 1
		If $title_tour_maps[$mapID][$TITLE_MAP_KIND] <> $TITLE_TOUR_MISSION Or $title_tour_maps[$mapID][$TITLE_MAP_CONTINENT] <> $title_tour_continent Or Not TitleTourInCampaign($mapID) Then ContinueLoop
		If $runtime_status <> 'RUNNING' Then Return $PAUSE
		Local $left = UBound(TitleTourSquaresOnMap($mapID))
		If $left == 0 Then ContinueLoop
		Local $recordings = _FileListToArray($TITLE_TOUR_MISSIONS_FOLDER, $mapID & '_*.json', $FLTA_FILES)
		If @error Or Not IsArray($recordings) Then
			$missing &= @CRLF & '  ' & PathingMapName($mapID) & ' (map ID ' & $mapID & '): ' & $left & ' square(s)'
			ContinueLoop
		EndIf
		TitleTourReadCompletion()
		If Not TitleTourCanTravelTo($mapID) Then
			Info(PathingMapName($mapID) & ' is recorded, but its outpost is not unlocked')
			ContinueLoop
		EndIf
		For $i = 1 To $recordings[0]
			Notice('Playing the mission ' & PathingMapName($mapID) & ', ' & $left & ' square(s) of the world map to uncover')
			Local $result = ActionPlaybackPlayFile($TITLE_TOUR_MISSIONS_FOLDER & $recordings[$i], False)
			If $runtime_status <> 'RUNNING' Then Return $PAUSE
			If $result <> $SUCCESS Then Warn('The recording ' & $recordings[$i] & ' failed')
			TitleTourWaitLoaded()
			; Back on the continent: the recording may end elsewhere
			If Not TitleTourGoToContinent() Then Return $FAIL
			CartographyRead()
			$left = UBound(TitleTourSquaresOnMap($mapID))
			If $left == 0 Then ExitLoop
		Next
		If $left > 0 Then Info($left & ' square(s) left to uncover around ' & PathingMapName($mapID))
	Next
	If $missing <> '' Then Notice('Not uncovered around these missions, which have no recording in src/titles/missions:' & $missing)
	Return $SUCCESS
EndFunc


;~ Lists the maps left to do that no way was found to, or that failed
Func TitleTourReport()
	Local $count = 0, $names = ''
	For $mapID = 1 To $TITLE_TOUR_MAP_COUNT - 1
		If $title_tour_maps[$mapID][$TITLE_MAP_KIND] <> $TITLE_TOUR_AREA Then ContinueLoop
		If Not TitleTourNeedsVanquish($mapID) And Not TitleTourNeedsExploration($mapID) Then ContinueLoop
		$count += 1
		$names &= @CRLF & '  ' & PathingMapName($mapID) & ' (no way found from the unlocked outposts)'
	Next
	TitleTourReportSkipped()
	If $count == 0 Then
		Notice('Every area is done, except the skipped ones if any')
	Else
		Warn('Nothing left that can be got to, ' & $count & ' area(s) not done:' & $names)
	EndIf
EndFunc
#EndRegion Bot


#Region Maps
;~ Table of the maps of the game, read once from the game client
Func TitleTourReadMaps()
	If $title_tour_maps_ready Then Return
	Local $maps[$TITLE_TOUR_MAP_COUNT][$TITLE_MAP_COLUMNS]
	For $mapID = 1 To $TITLE_TOUR_MAP_COUNT - 1
		Local $info = GetAreaInfoByID($mapID)
		Local $flags = DllStructGetData($info, 'flags')
		Local $rectangle = WorldMapRectangle($info)
		$maps[$mapID][$TITLE_MAP_KIND] = $TITLE_TOUR_OTHER
		$maps[$mapID][$TITLE_MAP_CAMPAIGN] = DllStructGetData($info, 'campaign')
		$maps[$mapID][$TITLE_MAP_CONTINENT] = DllStructGetData($info, 'continent')
		$maps[$mapID][$TITLE_MAP_VANQUISHABLE] = BitAND($flags, $AREA_FLAG_VANQUISHABLE) <> 0
		$maps[$mapID][$TITLE_MAP_LEFT] = $rectangle[0]
		$maps[$mapID][$TITLE_MAP_TOP] = $rectangle[1]
		$maps[$mapID][$TITLE_MAP_RIGHT] = $rectangle[2]
		$maps[$mapID][$TITLE_MAP_BOTTOM] = $rectangle[3]
		$maps[$mapID][$TITLE_MAP_PARTY] = DllStructGetData($info, 'max_party_size')
		If TitleTourIsPresearing($mapID) Or TitleTourMap($mapID) <> $mapID Or $mapID == $ID_WAR_IN_KRYTA_TALMARK_WILDERNESS Then ContinueLoop
		If BitAND($flags, $AREA_FLAG_NOT_ON_WORLD_MAP) Or BitAND($flags, $AREA_FLAG_PVP) Then ContinueLoop
		If $rectangle[2] <= $rectangle[0] Or $rectangle[3] <= $rectangle[1] Then ContinueLoop
		If $maps[$mapID][$TITLE_MAP_CONTINENT] == $ID_Continent_BattleIsles Then ContinueLoop
		Switch DllStructGetData($info, 'regiontype')
			Case $ID_REGIONTYPE_EXPLORABLEZONE
				$maps[$mapID][$TITLE_MAP_KIND] = $TITLE_TOUR_AREA
			Case $ID_REGIONTYPE_CITY, $ID_REGIONTYPE_OUTPOST
				$maps[$mapID][$TITLE_MAP_KIND] = $TITLE_TOUR_TOWN
			Case $ID_REGIONTYPE_MISSIONOUTPOST, $ID_REGIONTYPE_COOPERATIVEMISSION
				$maps[$mapID][$TITLE_MAP_KIND] = $TITLE_TOUR_MISSION
		EndSwitch
	Next
	$title_tour_maps = $maps
	$title_tour_maps_ready = True
EndFunc


Func TitleTourIsPresearing($mapID)
	Return ($mapID >= $ID_THE_CATACOMBS And $mapID <= $ID_ASCALON_ACADEMY_EXPLORABLE) Or ($mapID >= $ID_GREEN_HILLS_COUNTY And $mapID <= $ID_FORT_RANIK_PRESEARING)
EndFunc


;~ Map a festival version stands for, the map itself otherwise. 0 for a map that is not in the table.
Func TitleTourMap($mapID)
	For $i = 0 To UBound($TITLE_TOUR_FESTIVAL_MAPS) - 1
		If $TITLE_TOUR_FESTIVAL_MAPS[$i][0] == $mapID Then Return $TITLE_TOUR_FESTIVAL_MAPS[$i][1]
	Next
	Return ($mapID > 0 And $mapID < $TITLE_TOUR_MAP_COUNT) ? $mapID : 0
EndFunc


Func TitleTourTownToday($mapID)
	For $i = 0 To UBound($TITLE_TOUR_TOWNS_TODAY) - 1
		If $TITLE_TOUR_TOWNS_TODAY[$i][0] == $mapID Then Return $TITLE_TOUR_TOWNS_TODAY[$i][1]
	Next
	Return $mapID
EndFunc


Func TitleTourReadCompletion()
	$title_tour_vanquished_bits = CompletionReadBits($COMPLETION_VANQUISHED)
	$title_tour_unlocked_bits = CompletionReadBits($COMPLETION_UNLOCKED_MAPS)
EndFunc


;~ True for a town or outpost the character has unlocked, unless travelling there failed
Func TitleTourCanTravelTo($mapID)
	If $title_tour_maps[$mapID][$TITLE_MAP_KIND] <> $TITLE_TOUR_TOWN And $title_tour_maps[$mapID][$TITLE_MAP_KIND] <> $TITLE_TOUR_MISSION Then Return False
	If MapExists($title_tour_closed_outposts, String($mapID)) Then Return False
	Return CompletionBit($title_tour_unlocked_bits, $mapID) Or CompletionBit($title_tour_unlocked_bits, TitleTourTownToday($mapID))
EndFunc


;~ True when the map is left to do
Func TitleTourNeeds($mapID)
	If $mapID == 0 Then Return False
	Return TitleTourNeedsVanquish($mapID) Or TitleTourNeedsExploration($mapID)
EndFunc


;~ True for the maps of the campaign of the bot. Maps shared by the campaigns go with Prophecies.
Func TitleTourInCampaign($mapID)
	If $title_tour_campaign == 0 Then Return True
	Local $campaign = $title_tour_maps[$mapID][$TITLE_MAP_CAMPAIGN]
	If $campaign == $ID_CAMPAIGN_CORE Then $campaign = $ID_CAMPAIGN_PROPHECIES
	Return $campaign == $title_tour_campaign
EndFunc


Func TitleTourNeedsVanquish($mapID)
	If Not $title_tour_vanquish Or $title_tour_maps[$mapID][$TITLE_MAP_KIND] <> $TITLE_TOUR_AREA Or Not $title_tour_maps[$mapID][$TITLE_MAP_VANQUISHABLE] Then Return False
	If $title_tour_explore And $title_tour_maps[$mapID][$TITLE_MAP_CONTINENT] <> $title_tour_continent Then Return False
	If Not TitleTourInCampaign($mapID) Then Return False
	; Eye of the North has no Vanquisher title: only when asked for
	If $title_tour_maps[$mapID][$TITLE_MAP_CAMPAIGN] == $ID_CAMPAIGN_EOTN And $title_tour_campaign <> $ID_CAMPAIGN_EOTN Then Return False
	If MapExists($title_tour_done, String($mapID) & ' vanquish') Or MapExists($title_tour_skipped, 'vanquish ' & $mapID) Then Return False
	Return Not CompletionBit($title_tour_vanquished_bits, $mapID)
EndFunc


Func TitleTourNeedsExploration($mapID)
	If Not $title_tour_explore Or $title_tour_maps[$mapID][$TITLE_MAP_KIND] == $TITLE_TOUR_OTHER Then Return False
	If $title_tour_maps[$mapID][$TITLE_MAP_CONTINENT] <> $title_tour_continent Or Not TitleTourInCampaign($mapID) Then Return False
	If MapExists($title_tour_done, String($mapID) & ' explore') Or MapExists($title_tour_skipped, 'explore ' & $mapID) Then Return False
	Local $known = MapExists($title_tour_squares, String($mapID))
	Switch $title_tour_maps[$mapID][$TITLE_MAP_KIND]
		Case $TITLE_TOUR_AREA
			; Versions of areas that only exist during quests are not vanquishable: only when the bot happened to enter them
			If Not $known And Not $title_tour_maps[$mapID][$TITLE_MAP_VANQUISHABLE] Then Return False
		Case Else
			If Not TitleTourCanTravelTo($mapID) And TitleTourMap(GetMapID()) <> $mapID Then Return False
	EndSwitch
	Return UBound(TitleTourSquaresLeft($mapID)) > 0
EndFunc


;~ Squares left to uncover from a map: those known from a visit, otherwise all those in its rectangle
Func TitleTourSquaresLeft($mapID)
	If Not MapExists($title_tour_squares, String($mapID)) Then Return TitleTourSquaresOnMap($mapID)
	Local $squares = $title_tour_squares[String($mapID)]
	Local $missed = $title_tour_missed[String($mapID)]
	Local $left[UBound($squares)][2], $count = 0
	For $i = 0 To UBound($squares) - 1
		If CartographyIsExplored($squares[$i][0], $squares[$i][1]) Then ContinueLoop
		If MapExists($missed, $squares[$i][0] & '|' & $squares[$i][1]) Then ContinueLoop
		$left[$count][0] = $squares[$i][0]
		$left[$count][1] = $squares[$i][1]
		$count += 1
	Next
	ReDim $left[$count][2]
	Return $left
EndFunc


;~ Squares left to uncover in the rectangle of a map on the world map, whichever map they can be uncovered from
Func TitleTourSquaresOnMap($mapID)
	Local $firstColumn = CartographyColumn($title_tour_maps[$mapID][$TITLE_MAP_LEFT]), $lastColumn = Ceiling($title_tour_maps[$mapID][$TITLE_MAP_RIGHT] / $CARTOGRAPHY_SQUARE) - 1
	Local $firstRow = Floor($title_tour_maps[$mapID][$TITLE_MAP_TOP] / $CARTOGRAPHY_SQUARE), $lastRow = Ceiling($title_tour_maps[$mapID][$TITLE_MAP_BOTTOM] / $CARTOGRAPHY_SQUARE) - 1
	Local $left[_Max(1, ($lastColumn - $firstColumn + 1) * ($lastRow - $firstRow + 1))][2], $count = 0
	For $row = $firstRow To $lastRow
		For $column = $firstColumn To $lastColumn
			If CartographyIsExplored($column, $row) Or Not CartographyCanUncover($column, $row) Then ContinueLoop
			$left[$count][0] = $column
			$left[$count][1] = $row
			$count += 1
		Next
	Next
	ReDim $left[$count][2]
	Return $left
EndFunc
#EndRegion Maps


#Region Skipped maps
;~ Reads the maps to always skip
Func TitleTourLoadSkipped()
	Local $skipped[]
	Local $kinds[] = ['vanquish', 'explore']
	For $kind In $kinds
		Local $lines = IniReadSection($TITLE_TOUR_SKIPPED_FILE, $kind)
		If @error Or Not IsArray($lines) Then ContinueLoop
		For $i = 1 To $lines[0][0]
			$skipped[$kind & ' ' & Number($lines[$i][0])] = True
		Next
	Next
	$title_tour_skipped = $skipped
	TitleTourReportSkipped()
EndFunc


;~ Counts a failure of a map, for good: failures add up over the runs. After $TITLE_TOUR_MAX_FAILURES the map is written down as skipped.
Func TitleTourNoteFailure($mapID, $kind, $reason)
	Local $key = $kind & ' ' & $mapID
	Local $failures = Number(IniRead($TITLE_TOUR_SKIPPED_FILE, 'failures', $key, '0')) + 1
	Local $name = PathingMapName($mapID)
	If $failures < $TITLE_TOUR_MAX_FAILURES Then
		If Not IniWrite($TITLE_TOUR_SKIPPED_FILE, 'failures', $key, $failures) Then Warn('Could not write ' & $TITLE_TOUR_SKIPPED_FILE)
		Warn($name & ': ' & $kind & ' failed (' & $failures & '/' & $TITLE_TOUR_MAX_FAILURES & '), ' & $reason & '. It will be tried again')
		Return
	EndIf
	; Skipped in this run even if the file cannot be written
	$title_tour_skipped[$key] = True
	Local $written = IniWrite($TITLE_TOUR_SKIPPED_FILE, $kind, String($mapID), $name & ', ' & $reason & ', ' & @YEAR & '-' & @MON & '-' & @MDAY)
	; The count starts over if the line is removed to try the map again
	IniDelete($TITLE_TOUR_SKIPPED_FILE, 'failures', $key)
	If $written Then
		Warn($name & ': ' & $kind & ' failed ' & $failures & ' times, ' & $reason & '. Always skipped from now on, remove it from conf/title_skipped.ini to try it again')
	Else
		Warn($name & ': ' & $kind & ' failed ' & $failures & ' times. Skipped in this run only: could not write ' & $TITLE_TOUR_SKIPPED_FILE)
	EndIf
EndFunc


Func TitleTourReportSkipped()
	Local $keys = MapKeys($title_tour_skipped)
	If UBound($keys) == 0 Then Return
	Local $names = ''
	For $key In $keys
		Local $parts = StringSplit($key, ' ')
		$names &= @CRLF & '  ' & PathingMapName(Number($parts[2])) & ' (' & $parts[1] & ')'
	Next
	Info('Always skipped, from conf/title_skipped.ini:' & $names)
EndFunc
#EndRegion Skipped maps


#Region Routes
;~ Reads what was learned in previous runs
Func TitleTourLoadRoutes()
	Local $exits[], $squares[], $missed[]
	Local $sections = IniReadSectionNames($TITLE_TOUR_ROUTES_FILE)
	If Not @error And IsArray($sections) Then
		For $i = 1 To $sections[0]
			Local $key = $sections[$i]
			$exits[$key] = TitleTourParseTable(IniRead($TITLE_TOUR_ROUTES_FILE, $key, 'exits', ''), $TITLE_EXIT_COLUMNS)
			Local $known = IniRead($TITLE_TOUR_ROUTES_FILE, $key, 'squares', '?')
			If $known == '?' Then ContinueLoop
			$squares[$key] = TitleTourParseTable($known, 2)
			Local $table = TitleTourParseTable(IniRead($TITLE_TOUR_ROUTES_FILE, $key, 'missed', ''), 2)
			Local $set[]
			For $j = 0 To UBound($table) - 1
				$set[$table[$j][0] & '|' & $table[$j][1]] = True
			Next
			$missed[$key] = $set
		Next
	EndIf
	$title_tour_exits = $exits
	$title_tour_squares = $squares
	$title_tour_missed = $missed
EndFunc


;~ Numbers written as 'a|b|c,a|b|c' to a [n][columns] array
Func TitleTourParseTable($text, $columns)
	Local $none[0][$columns]
	If $text == '' Then Return $none
	Local $rows = StringSplit($text, ',')
	Local $table[$rows[0]][$columns], $count = 0
	For $i = 1 To $rows[0]
		Local $fields = StringSplit($rows[$i], '|')
		If $fields[0] <> $columns Then ContinueLoop
		For $j = 0 To $columns - 1
			$table[$count][$j] = Number($fields[$j + 1])
		Next
		$count += 1
	Next
	ReDim $table[$count][$columns]
	Return $table
EndFunc


Func TitleTourWriteTable($mapID, $key, ByRef $table)
	Local $text = ''
	For $i = 0 To UBound($table) - 1
		If $i > 0 Then $text &= ','
		For $j = 0 To UBound($table, 2) - 1
			$text &= ($j > 0 ? '|' : '') & $table[$i][$j]
		Next
	Next
	If Not IniWrite($TITLE_TOUR_ROUTES_FILE, String($mapID), $key, $text) Then Warn('Could not write ' & $TITLE_TOUR_ROUTES_FILE)
EndFunc


;~ Learns the map the player is in: its exits, and the squares of the world map that can be uncovered from it
Func TitleTourLearnMap($mapID)
	If $mapID == 0 Then Return
	If Not PathingLoadMap() Then Return
	Local $key = String($mapID)
	Local $anchor = WorldMapAnchor()
	If Not MapExists($title_tour_exits, $key) Or (UBound($title_tour_exits[$key]) == 0 And UBound($pathing_exits) > 0) Then
		Local $exits[UBound($pathing_exits)][$TITLE_EXIT_COLUMNS], $count = 0
		For $i = 0 To UBound($pathing_exits) - 1
			Local $x = Round($pathing_exits[$i][0]), $y = Round($pathing_exits[$i][1])
			Local $known = False
			For $j = 0 To $count - 1
				If ComputeDistance($x, $y, $exits[$j][$TITLE_EXIT_X], $exits[$j][$TITLE_EXIT_Y]) < $PATHING_SAME_EXIT Then $known = True
			Next
			If $known Then ContinueLoop
			$exits[$count][$TITLE_EXIT_X] = $x
			$exits[$count][$TITLE_EXIT_Y] = $y
			$exits[$count][$TITLE_EXIT_WORLD_X] = IsArray($anchor) ? Round($anchor[0] + $x / $WORLD_MAP_UNIT) : 0
			$exits[$count][$TITLE_EXIT_WORLD_Y] = IsArray($anchor) ? Round($anchor[1] - $y / $WORLD_MAP_UNIT) : 0
			$exits[$count][$TITLE_EXIT_TO] = 0
			$count += 1
		Next
		ReDim $exits[$count][$TITLE_EXIT_COLUMNS]
		$title_tour_exits[$key] = $exits
		TitleTourWriteTable($mapID, 'exits', $exits)
		Info(PathingMapName($mapID) & ' has ' & $count & ' exit(s)')
	EndIf
	If $title_tour_explore And Not MapExists($title_tour_squares, $key) And $title_tour_maps[$mapID][$TITLE_MAP_CONTINENT] == $title_tour_continent Then
		If Not AutoSweepTilesInit() Then Return
		Local $squares = AutoSweepTilesToUncover()
		Local $none[]
		$title_tour_squares[$key] = $squares
		$title_tour_missed[$key] = $none
		TitleTourWriteTable($mapID, 'squares', $squares)
	EndIf
EndFunc


;~ After exploring a map to the end, the squares still not uncovered cannot be from it: they no longer count
Func TitleTourKeepMissed($mapID)
	Local $key = String($mapID)
	If Not MapExists($title_tour_squares, $key) Then Return
	Local $left = TitleTourSquaresLeft($mapID)
	If UBound($left) == 0 Then Return
	Local $missed = $title_tour_missed[$key]
	For $i = 0 To UBound($left) - 1
		$missed[$left[$i][0] & '|' & $left[$i][1]] = True
	Next
	$title_tour_missed[$key] = $missed
	Local $text = ''
	For $square In MapKeys($missed)
		$text &= ($text == '' ? '' : ',') & $square
	Next
	IniWrite($TITLE_TOUR_ROUTES_FILE, $key, 'missed', $text)
	Info(UBound($left) & ' square(s) of the world map could not be uncovered from ' & PathingMapName($mapID) & ', they are left out from now on')
EndFunc


;~ Writes down where an exit leads
Func TitleTourLearnExit($mapID, $exit, $to)
	Local $exits = $title_tour_exits[String($mapID)]
	If $exits[$exit][$TITLE_EXIT_TO] == $to Then Return
	$exits[$exit][$TITLE_EXIT_TO] = $to
	$title_tour_exits[String($mapID)] = $exits
	TitleTourWriteTable($mapID, 'exits', $exits)
	Info('Learned: ' & PathingMapName($mapID) & ' leads to ' & PathingMapName($to))
EndFunc
#EndRegion Routes


#Region Plan
;~ Next step towards the cheapest thing to do: [outpost to travel to or 0, exit to take, text], Null when there is nothing.
;~ Maps are searched from the current one and from every unlocked outpost, through the exits known.
Func TitleTourPlan($current)
	; Maps left to do
	Local $targets[$TITLE_TOUR_MAP_COUNT], $targetCount = 0
	Local $isTarget[$TITLE_TOUR_MAP_COUNT]
	For $mapID = 1 To $TITLE_TOUR_MAP_COUNT - 1
		If $mapID == $current And Not $title_tour_must_travel Then ContinueLoop
		If Not TitleTourNeeds($mapID) Then ContinueLoop
		$targets[$targetCount] = $mapID
		$targetCount += 1
		$isTarget[$mapID] = True
	Next
	If $targetCount == 0 Then Return Null

	; Cheapest way to every map: cost, first step (outpost travelled to, exit of the current map)
	Local $cost[$TITLE_TOUR_MAP_COUNT], $done[$TITLE_TOUR_MAP_COUNT], $travel[$TITLE_TOUR_MAP_COUNT], $firstExit[$TITLE_TOUR_MAP_COUNT]
	For $mapID = 0 To $TITLE_TOUR_MAP_COUNT - 1
		$cost[$mapID] = -1
		$firstExit[$mapID] = -1
		$travel[$mapID] = 0
		If $mapID == 0 Then ContinueLoop
		If $mapID == $current And Not $title_tour_must_travel Then
			$cost[$mapID] = 0
		ElseIf TitleTourCanTravelTo($mapID) Then
			$cost[$mapID] = $TITLE_TOUR_COST_TRAVEL + $TITLE_TOUR_COST_SMALL_PARTY * _Max(0, 8 - $title_tour_maps[$mapID][$TITLE_MAP_PARTY])
			$travel[$mapID] = $mapID
		EndIf
	Next

	Local $best = Null, $bestCost = -1
	While True
		Local $mapID = -1
		For $i = 1 To $TITLE_TOUR_MAP_COUNT - 1
			If $done[$i] Or $cost[$i] < 0 Then ContinueLoop
			If $mapID == -1 Then
				$mapID = $i
			ElseIf $cost[$i] < $cost[$mapID] Then
				$mapID = $i
			EndIf
		Next
		If $mapID == -1 Then ExitLoop
		; Everything after costs more
		If $bestCost >= 0 And $cost[$mapID] >= $bestCost Then ExitLoop
		$done[$mapID] = True

		If $isTarget[$mapID] Then
			$bestCost = $cost[$mapID]
			$best = TitleTourStep($travel[$mapID], $firstExit[$mapID], 'On the way to ' & PathingMapName($mapID))
			ContinueLoop
		EndIf

		If Not MapExists($title_tour_exits, String($mapID)) Then
			; Not seen yet: its exits are not known
			If $travel[$mapID] <> $mapID Then ContinueLoop
			Local $target = 0
			Local $distance = TitleTourNearestTarget($targets, $targetCount, $mapID, _
				($title_tour_maps[$mapID][$TITLE_MAP_LEFT] + $title_tour_maps[$mapID][$TITLE_MAP_RIGHT]) / 2, _
				($title_tour_maps[$mapID][$TITLE_MAP_TOP] + $title_tour_maps[$mapID][$TITLE_MAP_BOTTOM]) / 2, $target)
			If $distance < 0 Or $distance > $TITLE_TOUR_OUTPOST_REACH Then ContinueLoop
			Local $guess = $cost[$mapID] + 2 * $TITLE_TOUR_COST_UNKNOWN + $distance / $TITLE_TOUR_COST_DISTANCE
			If $bestCost < 0 Or $guess < $bestCost Then
				$bestCost = $guess
				$best = TitleTourStep($mapID, -1, 'Looking for a way to ' & PathingMapName($target) & ' from ' & PathingMapName($mapID))
			EndIf
			ContinueLoop
		EndIf

		Local $exits = $title_tour_exits[String($mapID)]
		For $exit = 0 To UBound($exits) - 1
			If MapExists($title_tour_closed_exits, $mapID & ' ' & $exit) Then ContinueLoop
			Local $first = ($mapID == $current And $travel[$mapID] == 0) ? $exit : $firstExit[$mapID]
			Local $to = $exits[$exit][$TITLE_EXIT_TO]
			If $to > 0 And $to < $TITLE_TOUR_MAP_COUNT Then
				If $done[$to] Or ($cost[$to] >= 0 And $cost[$to] <= $cost[$mapID] + 1) Then ContinueLoop
				$cost[$to] = $cost[$mapID] + 1
				$travel[$to] = $travel[$mapID]
				$firstExit[$to] = $first
				ContinueLoop
			EndIf
			; Not taken yet: worth trying next to a map left to do
			If $exits[$exit][$TITLE_EXIT_WORLD_X] == 0 Then ContinueLoop
			Local $target = 0
			Local $distance = TitleTourNearestTarget($targets, $targetCount, $mapID, $exits[$exit][$TITLE_EXIT_WORLD_X], $exits[$exit][$TITLE_EXIT_WORLD_Y], $target)
			If $distance < 0 Or $distance > $TITLE_TOUR_EXIT_REACH Then ContinueLoop
			Local $guess = $cost[$mapID] + 1 + $TITLE_TOUR_COST_UNKNOWN + $distance / $TITLE_TOUR_COST_DISTANCE
			If $bestCost < 0 Or $guess < $bestCost Then
				$bestCost = $guess
				$best = TitleTourStep($travel[$mapID], $first, 'Trying an exit of ' & PathingMapName($mapID) & ', maybe to ' & PathingMapName($target))
			EndIf
		Next
	WEnd
	Return $best
EndFunc


Func TitleTourStep($travel, $exit, $text)
	Local $step[] = [Number($travel), $exit, $text]
	Return $step
EndFunc


;~ Distance on the world map from a position to the nearest map left to do on the same continent, -1 when there is none
Func TitleTourNearestTarget(ByRef $targets, $targetCount, $from, $x, $y, ByRef $target)
	Local $best = -1
	For $i = 0 To $targetCount - 1
		Local $mapID = $targets[$i]
		If $mapID == $from Or $title_tour_maps[$mapID][$TITLE_MAP_CONTINENT] <> $title_tour_maps[$from][$TITLE_MAP_CONTINENT] Then ContinueLoop
		; Towns can be travelled to: exits are for the areas
		If $title_tour_maps[$mapID][$TITLE_MAP_KIND] <> $TITLE_TOUR_AREA Then ContinueLoop
		Local $dx = _Max(0, _Max($title_tour_maps[$mapID][$TITLE_MAP_LEFT] - $x, $x - $title_tour_maps[$mapID][$TITLE_MAP_RIGHT]))
		Local $dy = _Max(0, _Max($title_tour_maps[$mapID][$TITLE_MAP_TOP] - $y, $y - $title_tour_maps[$mapID][$TITLE_MAP_BOTTOM]))
		Local $distance = Sqrt($dx * $dx + $dy * $dy)
		If $best >= 0 And $distance >= $best Then ContinueLoop
		$best = $distance
		$target = $mapID
	Next
	Return $best
EndFunc
#EndRegion Plan


#Region Travel
;~ Walks through an exit of the current map, and learns where it leads. An exit that cannot be taken is not tried again in this run.
Func TitleTourTakeExit($mapID, $exit)
	Local $exits = $title_tour_exits[String($mapID)]
	Local $x = $exits[$exit][$TITLE_EXIT_X], $y = $exits[$exit][$TITLE_EXIT_Y]
	Local $here = GetMapID(), $type = GetMapType()
	Local $left = TitleTourWalkOut($x, $y, $here, $type)
	If $runtime_status <> 'RUNNING' Then Return
	If Not $left Then
		Warn('Could not leave ' & PathingMapName($mapID) & ' through the exit at (' & $x & ', ' & $y & ')')
		$title_tour_closed_exits[$mapID & ' ' & $exit] = True
		; The exit is avoided again
		If GetMapID() == $here And GetMapType() == $type Then PathingLoadMap(True)
		Return
	EndIf
	If Not TitleTourWaitLoaded() Then Return
	Local $arrival = TitleTourMap(GetMapID())
	; Kicked back to town after a wipe rather than through the exit
	If $arrival == 0 Then Return
	TitleTourLearnExit($mapID, $exit, $arrival)

	; The exit next to the player leads back
	TitleTourLearnMap($arrival)
	If Not MapExists($title_tour_exits, String($arrival)) Then Return
	Local $me = GetMyAgent()
	Local $back = $title_tour_exits[String($arrival)]
	Local $nearest = -1, $nearestDistance = 3000
	For $i = 0 To UBound($back) - 1
		Local $distance = ComputeDistance(DllStructGetData($me, 'X'), DllStructGetData($me, 'Y'), $back[$i][$TITLE_EXIT_X], $back[$i][$TITLE_EXIT_Y])
		If $distance >= $nearestDistance Then ContinueLoop
		$nearest = $i
		$nearestDistance = $distance
	Next
	If $nearest <> -1 And $back[$nearest][$TITLE_EXIT_TO] == 0 Then TitleTourLearnExit($arrival, $nearest, $mapID)
EndFunc


Func TitleTourHasLeft($mapID, $type)
	Return GetMapID() <> $mapID Or GetMapType() <> $type
EndFunc


;~ Walks to an exit, fighting the foes on the way, and through it. True once out of the map by the exit.
Func TitleTourWalkOut($x, $y, $mapID, $type)
	If Not PathingLoadMap() Then Return False
	PathingUnblockAll()
	PathingOpenExit($x, $y)
	$auto_sweep_hunt_foes = False
	$auto_sweep_vanquish = False
	$auto_sweep_cartography = False
	$auto_sweep_name = 'Title tour'
	AutoSweepReset()
	Local $timer = TimerInit()
	Local $stuck = 0, $pushes = 0
	Local $distance = -1
	While $runtime_status == 'RUNNING' And TimerDiff($timer) < $TITLE_TOUR_WALK_TIMEOUT_MS
		; Out of the map from somewhere else than the exit: back in town after a wipe
		If TitleTourHasLeft($mapID, $type) Then Return $distance >= 0 And $distance < 3000
		If AutoSweepWaitWhileDead() == $FAIL Then Return False
		MaintainOptionalBoosts()
		Local $me = GetMyAgent()
		$distance = ComputeDistance(DllStructGetData($me, 'X'), DllStructGetData($me, 'Y'), $x, $y)
		Local $start = AutoSweepAgentCell($me)
		If $start == -1 Then
			$stuck += 1
			If $stuck > $TITLE_TOUR_MAX_STUCK Then Return False
			TryToGetUnstuck(DllStructGetData($me, 'X'), DllStructGetData($me, 'Y'), 6000)
			ContinueLoop
		EndIf
		PathingSearchFrom($start)
		If AutoSweepFoesInFightRange() > 0 Then
			If AutoSweepFight() == $FAIL Then Return False
			ContinueLoop
		EndIf

		; Reached cell nearest to the exit
		Local $target = -1, $targetDistance = 0
		For $i = 0 To $pathing_order_count - 1
			Local $cell = $pathing_order[$i]
			Local $cellDistance = ComputeDistance(PathingCellX($cell), PathingCellY($cell), $x, $y)
			If $target <> -1 And $cellDistance >= $targetDistance Then ContinueLoop
			$target = $cell
			$targetDistance = $cellDistance
		Next
		If $target == -1 Or $targetDistance > $TITLE_TOUR_EXIT_FAR Then
			Warn('No way on foot to the exit at (' & $x & ', ' & $y & ')')
			Return False
		EndIf
		If $distance < $targetDistance + $TITLE_TOUR_EXIT_CLOSE Then
			If TitleTourPushThrough($x, $y, $mapID, $type) Then Return True
			$pushes += 1
			If $pushes >= 4 Then Return False
			AutoSweepSidestep(GetMyAgent())
			Sleep(1000)
			ContinueLoop
		EndIf
		Local $result = AutoSweepWalkPath(PathingPathTo($target), -1, 0)
		If $result == $AUTO_SWEEP_WALK_STUCK Then
			$stuck += 1
			If $stuck > $TITLE_TOUR_MAX_STUCK Then Return False
			AutoSweepBlockAhead()
		EndIf
		; The walk usually ends in the exit
		If TitleTourHasLeft($mapID, $type) Then
			; Last position known in the map: far from the exit, the party was sent back to town instead
			If $auto_sweep_crumb_count == 0 Then Return $distance < 3000
			Local $last = Mod($auto_sweep_crumb_next - 1 + $AUTO_SWEEP_CRUMBS, $AUTO_SWEEP_CRUMBS)
			Return ComputeDistance($auto_sweep_crumb_positions[$last][0], $auto_sweep_crumb_positions[$last][1], $x, $y) < 3000
		EndIf
	WEnd
	Return False
EndFunc


;~ Walks straight to an exit and past it, True once out of the map
Func TitleTourPushThrough($x, $y, $mapID, $type)
	Local $me = GetMyAgent()
	Local $fromX = DllStructGetData($me, 'X'), $fromY = DllStructGetData($me, 'Y')
	Local $distance = _Max(1, ComputeDistance($fromX, $fromY, $x, $y))
	Local $past[] = [0, 600, 1500]
	For $i = 0 To UBound($past) - 1
		If TitleTourHasLeft($mapID, $type) Then Return True
		PathingMove($x + ($x - $fromX) / $distance * $past[$i], $y + ($y - $fromY) / $distance * $past[$i])
		Local $timer = TimerInit()
		While TimerDiff($timer) < 3500
			If $runtime_status <> 'RUNNING' Then Return False
			If TitleTourHasLeft($mapID, $type) Then Return True
			Sleep(100)
		WEnd
	Next
	Return TitleTourHasLeft($mapID, $type)
EndFunc


;~ Waits for the map to be loaded, False when it takes too long
Func TitleTourWaitLoaded()
	Local $timer = TimerInit()
	Local $waited = False
	While GetMapType() == $ID_LOADING Or GetMapID() == 0 Or GetMyID() == 0 Or GetMaxAgents() == 0
		If TimerDiff($timer) > 90000 Then Return False
		$waited = True
		Sleep(250)
	WEnd
	If $waited Then RandomSleep(2000)
	Return True
EndFunc
#EndRegion Travel

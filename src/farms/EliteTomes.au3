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
; Elite tome farms: one hard mode boss per profession, killed over and over.
; Bosses, outposts and rough routes come from the Elite Tome Farmer of XLeek (Py4GW Reforged), for a party of heroes.
;
; The routes only have a few points each, far apart, so the ways between them are searched on the walkable area of the
; map (Utils-Pathing.au3), walked and fought along with the engine of the Auto bots (AutoSweep.au3):
; 1. walk the points of the route, then the places where the boss was killed before (conf/tome_bosses.ini);
; 2. no boss there: search the rest of the map, nearest unseen part first;
; 3. as soon as a boss of the profession is on the compass and can be walked to: go kill it, pick up, resign.
; Any boss of the profession will do: tomes are those of the profession of the foe.
#CE ===========================================================================

#include-once
#RequireAdmin
#NoTrayIcon

#include '../../lib/GWA2.au3'
#include '../../lib/GWA2_ID.au3'
#include '../../lib/GWA2_ID_Items.au3'
#include '../../lib/GWA2_ID_Maps.au3'
#include '../../lib/Utils.au3'
#include '../../lib/Utils-Agents.au3'
#include '../../lib/Utils-Party.au3'
#include '../../lib/Utils-Pathing.au3'
#include '../../lib/Utils-Storage.au3'
#include '../auto/AutoSweep.au3'
#include '../titles/TitleTour.au3'

Opt('MustDeclareVars', True)

Global Const $ELITE_TOME_INFORMATIONS = 'Farms elite tomes: goes from the outpost to a boss of the chosen profession, kills it,' & @CRLF _
	& 'picks up the tome, resigns and starts over. Always in hard mode.' & @CRLF _
	& '- Pick the profession of the tome with the buttons above. You need the outpost unlocked and hard mode.' & @CRLF _
	& '- Have a full hero team that clears hard mode, and a build that can be played from skill 1 to 8 (no combos).' & @CRLF _
	& '- The way is searched on the walkable area of the map; foes on the way are fought.' & @CRLF _
	& '- If the boss is not where it is expected, the rest of the map is searched for it.' & @CRLF _
	& '- Places where bosses were killed are kept in conf/tome_bosses.ini and checked first in the next runs.' & @CRLF _
	& '- Ritualist and Paragon: no known place, the first runs search the map and take longer.'
Global Const $ELITE_TOME_DURATION = 15 * 60 * 1000
Global Const $ELITE_TOME_INVENTORY_SPACE = 5
Global Const $ELITE_TOME_BOSSES_FILE = @ScriptDir & '\conf\tome_bosses.ini'
Global Const $ELITE_TOME_MAX_RUN_MS = 90 * 60 * 1000
; Parts of the map closer than this, walking, are seen: a boss there would be on the compass
Global Const $ELITE_TOME_COVER_RANGE = 3500
; A boss gone for a while this close to the player was killed (its body can be used up by minions)
Global Const $ELITE_TOME_GONE_RANGE = 2500
Global Const $ELITE_TOME_GONE_MS = 3000
; Fights look at the boss this often at most
Global Const $ELITE_TOME_TRACK_MS = 400
; Boss places closer than this to each other are one place
Global Const $ELITE_TOME_SAME_PLACE = 2500
Global Const $ELITE_TOME_MAX_PLACES = 5
; Failed walks to a point or to a boss before giving it up
Global Const $ELITE_TOME_MAX_FAILURES = 8

; Farm name, profession, outpost, explorable area, exit of the outpost (x, y), route (x|y,x|y...), boss, tome.
; Left out of the original data: the Ritualist route (a copy of the Monk one, nowhere near a way in Morostav Trail), the
; Paragon route (the exit of the outpost) and the first point of the Elementalist route (the last one of the Mesmer).
Global Const $ELITE_TOME_FARMS[][9] = [ _
	['Elite Tome Warrior', $ID_WARRIOR, $ID_ZOS_SHIVROS_CHANNEL, $ID_BOREAS_SEABED_EXPLORABLE, 3528, 7393, _
		'13348|-8770,10377|-9455,9255|-8512', 'Geoffer Pain Bringer', $ID_WARRIOR_ELITETOME], _
	['Elite Tome Ranger', $ID_RANGER, $ID_ZOS_SHIVROS_CHANNEL, $ID_BOREAS_SEABED_EXPLORABLE, 3528, 7393, _
		'13348|-8770,14135|-7148,19533|-9350,21159|-6510', 'Milodestus the Wrangler', $ID_RANGER_ELITETOME], _
	['Elite Tome Monk', $ID_MONK, $ID_LUTGARDIS_CONSERVATORY, $ID_MELANDRUS_HOPE, -7622, 1811, _
		'-10570|9687', 'Byzzr Wingmender', $ID_MONK_ELITETOME], _
	['Elite Tome Necromancer', $ID_NECROMANCER, $ID_RILOHN_REFUGE, $ID_THE_FLOODPLAIN_OF_MAHNKELON, -15418, 8852, _
		'-15215|7701,-18430|3372', 'Terob Roundback', $ID_NECROMANCER_ELITETOME], _
	['Elite Tome Mesmer', $ID_MESMER, $ID_TARNISHED_HAVEN, $ID_ALCAZIA_TANGLE, 19430, -10784, _
		'11594|-7013,7911|-9104,4916|-10775,3654|-12346,1732|-10734', 'Kemil the Inept', $ID_MESMER_ELITETOME], _
	['Elite Tome Elementalist', $ID_ELEMENTALIST, $ID_CHANTRY_OF_SECRETS, $ID_YATENDI_CANYONS, -6277, -1723, _
		'1229|-5505,-3647|-7161,-7123|-9547,-8897|-10774', 'Hajok Earthguardian', $ID_ELEMENTALIST_ELITETOME], _
	['Elite Tome Assassin', $ID_ASSASSIN, $ID_BAI_PAASU_REACH, $ID_MAISHANG_HILLS, -16459, 13664, _
		'-20784|8636,-21481|5989,-19301|3070', 'Ssaresh', $ID_ASSASSIN_ELITETOME], _
	['Elite Tome Ritualist', $ID_RITUALIST, $ID_UNWAKING_WATERS_KURZICK_MISSION, $ID_MOROSTAV_TRAIL, -13852, -7808, _
		'', 'Ritualist''s Construct', $ID_RITUALIST_ELITETOME], _
	['Elite Tome Paragon', $ID_PARAGON, $ID_HONUR_HILL, $ID_RESPLENDENT_MAKUUN, -18684, 13496, _
		'', 'Jishol Darksong', $ID_PARAGON_ELITETOME], _
	['Elite Tome Dervish', $ID_DERVISH, $ID_VENTA_CEMETERY, $ID_SUNWARD_MARCHES, 22979, 14102, _
		'20771|11922,16658|6768,18271|5551,18543|-11', 'Dabineh Deathbringer', $ID_DERVISH_ELITETOME] _
]

Global $elite_tome_profession = 0
Global $elite_tome_model = 0
; Boss being gone after: agent ID (0: none seen yet), last known position, killed
Global $elite_tome_boss_id = 0
Global $elite_tome_boss_x = 0, $elite_tome_boss_y = 0
Global $elite_tome_boss_dead = False
; Last time the boss gone after was on the compass, last time it was looked at
Global $elite_tome_boss_seen_timer = 0, $elite_tome_track_timer = 0
; The player was close to the boss when it was last on the compass: it can only have died, not walked off
Global $elite_tome_boss_near = False
; Bosses met on the map: agent ID -> True when of the profession, False otherwise
Global $elite_tome_bosses[]
; Bosses that could not be killed: agent ID -> True
Global $elite_tome_given_up[]
; Per farm name, since the hub was started: bosses killed, tomes picked up
Global $elite_tome_kills[], $elite_tome_drops[]


;~ Elite tome farm: one run, outpost to boss and back
Func EliteTomeFarm()
	Local $row = -1
	For $i = 0 To UBound($ELITE_TOME_FARMS) - 1
		If $ELITE_TOME_FARMS[$i][0] == $farm_name Then $row = $i
	Next
	If $row == -1 Then
		Error('Unknown elite tome farm: ' & $farm_name)
		Return $PAUSE
	EndIf
	Local $outpost = $ELITE_TOME_FARMS[$row][2], $area = $ELITE_TOME_FARMS[$row][3]
	$elite_tome_profession = $ELITE_TOME_FARMS[$row][1]
	$elite_tome_model = $ELITE_TOME_FARMS[$row][8]

	If TravelToOutpost($outpost, $district_name) == $FAIL Then
		Error('Could not travel to ' & PathingMapName($outpost) & ': this character has to unlock it first')
		Return $PAUSE
	EndIf
	If Not EliteTomePrepare() Then Return $PAUSE
	If Not EliteTomeLeaveOutpost($area, $ELITE_TOME_FARMS[$row][4], $ELITE_TOME_FARMS[$row][5]) Then Return $runtime_status == 'RUNNING' ? $FAIL : $PAUSE

	Notice('Going to ' & $ELITE_TOME_FARMS[$row][7] & ' in ' & PathingMapName($area))
	UseConset()
	UseSummoningStone()
	Local $tomes = GetInventoryItemCount($elite_tome_model)
	; The goal stops the walks and the search of the Auto bots engine once a boss is found. Other bots must not have it.
	; The fight goal ends fights once it is dead.
	$auto_sweep_goal = EliteTomeBossFound
	$auto_sweep_fight_goal = EliteTomeBossDied
	Local $result = EliteTomeHunt($area, $ELITE_TOME_FARMS[$row][6])
	$auto_sweep_goal = Null
	$auto_sweep_fight_goal = Null
	If $result == $PAUSE Then Return $PAUSE

	If $result == $SUCCESS Then
		EliteTomeSavePlace($area)
		EliteTomePickUp()
		$tomes = GetInventoryItemCount($elite_tome_model) - $tomes
		$elite_tome_kills[$farm_name] = Int($elite_tome_kills[$farm_name]) + 1
		$elite_tome_drops[$farm_name] = Int($elite_tome_drops[$farm_name]) + _Max(0, $tomes)
		Notice('Boss killed' & ($tomes > 0 ? ', elite tome picked up!' : ', no tome') & ' (' & $elite_tome_drops[$farm_name] & ' tome(s) in ' & $elite_tome_kills[$farm_name] & ' kill(s))')
	EndIf
	If $runtime_status == 'RUNNING' And GetMapID() == $area Then ResignAndReturnToOutpost($outpost)
	Return $result
EndFunc


;~ Hard mode and team, in the outpost. False when the bot cannot go on.
Func EliteTomePrepare()
	If Not GetIsHardMode() Then
		SwitchMode($ID_HARD_MODE)
		Local $timer = TimerInit()
		While Not GetIsHardMode() And TimerDiff($timer) < 5000
			Sleep(250)
		WEnd
		If Not GetIsHardMode() Then
			Error('Could not switch to hard mode: elite tomes only drop there, this character has to unlock it first')
			Return False
		EndIf
	EndIf
	If IsTeamAutoSetup() Then EnsureTeamForCurrentMap()
	If GetHeroCount() == 0 Then WarnOnce('There are no heroes in the party: add them, or turn on the automatic team setup in the Team tab')
	Return True
EndFunc


;~ Walks out of the outpost into the area of the boss
Func EliteTomeLeaveOutpost($area, $x, $y)
	Local $outpost = GetMapID(), $type = GetMapType()
	; Read again: the exit may have been opened by a try that failed
	If Not PathingLoadMap(True) Then Return False
	; The exit as the game has it, when it is known: only the ground around that one gets walkable
	Local $nearest = 2500, $exitX = $x, $exitY = $y
	For $i = 0 To UBound($pathing_exits) - 1
		Local $distance = ComputeDistance($x, $y, $pathing_exits[$i][0], $pathing_exits[$i][1])
		If $distance >= $nearest Then ContinueLoop
		$nearest = $distance
		$exitX = $pathing_exits[$i][0]
		$exitY = $pathing_exits[$i][1]
	Next
	Info('Leaving ' & PathingMapName($outpost) & ' through the exit at (' & Round($exitX) & ', ' & Round($exitY) & ')')
	If Not TitleTourWalkOut($exitX, $exitY, $outpost, $type) Then
		If $runtime_status == 'RUNNING' Then Error('Could not leave ' & PathingMapName($outpost))
		Return False
	EndIf
	If Not TitleTourWaitLoaded() Then Return False
	; The map ID changes before the map type does
	Local $timer = TimerInit()
	While (GetMapID() <> $area Or GetMapType() <> $ID_EXPLORABLE) And TimerDiff($timer) < 15000
		If $runtime_status <> 'RUNNING' Then Return False
		Sleep(250)
	WEnd
	If Not TitleTourWaitLoaded() Then Return False
	If GetMapID() <> $area Or GetMapType() <> $ID_EXPLORABLE Then
		Error('The exit led to ' & PathingMapName(GetMapID()) & ' instead of ' & PathingMapName($area))
		Return False
	EndIf
	Return True
EndFunc


;~ Finds and kills the boss: $SUCCESS once it is dead
Func EliteTomeHunt($area, $route)
	If Not PathingLoadMap() Then Return $FAIL
	PathingUnblockAll()
	$auto_sweep_hunt_foes = False
	$auto_sweep_vanquish = False
	$auto_sweep_cartography = False
	$auto_sweep_cover_range = $ELITE_TOME_COVER_RANGE
	$auto_sweep_name = $farm_name
	AutoSweepReset()
	Local $none[]
	$elite_tome_given_up = $none
	$elite_tome_bosses = $none
	$elite_tome_boss_id = 0
	$elite_tome_boss_dead = False

	Local $places = EliteTomePlaces($area, $route)
	Local $next = 0, $failures = 0, $bossFailures = 0, $offGrid = 0
	Local $timer = TimerInit()
	While $runtime_status == 'RUNNING'
		If GetMapID() <> $area Or GetMapType() <> $ID_EXPLORABLE Then
			Error('Left ' & PathingMapName($area) & ' before the boss was killed')
			Return $FAIL
		EndIf
		If TimerDiff($timer) > $ELITE_TOME_MAX_RUN_MS Then
			Error('Took too long to kill the boss')
			Return $FAIL
		EndIf
		If AutoSweepWaitWhileDead() == $FAIL Then Return $FAIL
		MaintainOptionalBoosts()

		Local $me = GetMyAgent()
		Local $start = AutoSweepAgentCell($me)
		If $start == -1 Then
			$offGrid += 1
			If $offGrid > 5 Then
				Error('The player keeps being out of the walkable area')
				Return $FAIL
			EndIf
			TryToGetUnstuck(DllStructGetData($me, 'X'), DllStructGetData($me, 'Y'), 6000)
			ContinueLoop
		EndIf
		$offGrid = 0
		PathingSearchFrom($start)

		EliteTomeTrackBoss()
		; Done, even with foes left around
		If $elite_tome_boss_dead Then Return $SUCCESS
		If AutoSweepFoesInFightRange() > 0 Then
			AutoSweepFight()
			ContinueLoop
		EndIf

		If $elite_tome_boss_id <> 0 Then
			If EliteTomeGoToBoss() Then
				$bossFailures = 0
				ContinueLoop
			EndIf
			$bossFailures += 1
			If $bossFailures < $ELITE_TOME_MAX_FAILURES Then ContinueLoop
			Warn('Could not get to the boss, looking for another one')
			$elite_tome_given_up[String($elite_tome_boss_id)] = True
			$elite_tome_boss_id = 0
			$bossFailures = 0
			ContinueLoop
		EndIf

		If $next < UBound($places) Then
			Local $x = $places[$next][0], $y = $places[$next][1]
			Local $target = PathingNearestWalkableCell($x, $y)
			If $target == -1 Or Not PathingIsReached($target) Then
				Info('No way on foot to (' & $x & ', ' & $y & '), leaving that point out')
				$next += 1
				$failures = 0
				ContinueLoop
			EndIf
			Local $result = AutoSweepWalkPath(PathingPathTo($target), -1, 0)
			If $result == $AUTO_SWEEP_WALK_STUCK Then
				AutoSweepBlockAhead()
				$failures += 1
			EndIf
			If $result == $AUTO_SWEEP_WALK_ARRIVED Or $failures >= $ELITE_TOME_MAX_FAILURES Then
				$next += 1
				$failures = 0
				If $next == UBound($places) Then Info('No boss so far, searching the rest of the map')
			EndIf
			ContinueLoop
		EndIf

		; Stops when a boss is found, or when the whole map has been seen
		If AutoSweepRun() <> $SUCCESS Then Return $runtime_status == 'RUNNING' ? $FAIL : $PAUSE
		EliteTomeTrackBoss()
		If $elite_tome_boss_id == 0 And Not $elite_tome_boss_dead Then
			Error('Searched the whole map without finding the boss')
			Return $FAIL
		EndIf
	WEnd
	Return $PAUSE
EndFunc


;~ Walks to the boss, or to where it was last seen. False when that failed.
Func EliteTomeGoToBoss()
	Local $id = $elite_tome_boss_id
	; A fight that timed out or a failed walk does not count for the boss
	If MapExists($auto_sweep_ignored_foes, String($id)) Then
		MapRemove($auto_sweep_ignored_foes, String($id))
		Return False
	EndIf
	Local $boss = GetAgentByID($id)
	Local $inSight = DllStructGetData($boss, 'ID') == $id
	Local $target = PathingNearestWalkableCell($elite_tome_boss_x, $elite_tome_boss_y, 6, $inSight ? DllStructGetData($boss, 'Plane') : -1)
	If $target == -1 Or Not PathingIsReached($target) Then
		Sleep(500)
		Return False
	EndIf
	; The boss is already found: the walk only stops for fights, or when it dies
	$auto_sweep_goal = EliteTomeBossDied
	Local $result = AutoSweepWalkPath(PathingPathTo($target), -1, $inSight ? $id : 0)
	$auto_sweep_goal = EliteTomeBossFound
	If $result == $AUTO_SWEEP_WALK_STUCK Then
		AutoSweepBlockAhead()
		Return False
	EndIf
	If $result == $AUTO_SWEEP_WALK_ARRIVED Then
		EliteTomeTrackBoss()
		$boss = GetAgentByID($id)
		If Not $elite_tome_boss_dead And DllStructGetData($boss, 'ID') <> $id Then
			; Maybe dead: known a moment later
			If $elite_tome_boss_near And TimerDiff($elite_tome_boss_seen_timer) < $ELITE_TOME_GONE_MS Then
				Sleep(500)
				Return True
			EndIf
			Info('The boss is no longer there, looking for it')
			$elite_tome_boss_id = 0
			Return True
		EndIf
		Sleep(500)
		Return $elite_tome_boss_dead
	EndIf
	Return True
EndFunc


;~ Goal of the walks and of the search: a boss was found, or is dead
Func EliteTomeBossFound()
	EliteTomeTrackBoss()
	Return $elite_tome_boss_dead Or $elite_tome_boss_id <> 0
EndFunc


;~ Goal of the fights: the boss is dead
Func EliteTomeBossDied()
	If TimerDiff($elite_tome_track_timer) > $ELITE_TOME_TRACK_MS Then EliteTomeTrackBoss()
	Return $elite_tome_boss_dead
EndFunc


;~ Looks for bosses of the profession on the compass, and notices when one is dead
Func EliteTomeTrackBoss()
	$elite_tome_track_timer = TimerInit()
	If $elite_tome_boss_dead Or GetMapType() <> $ID_EXPLORABLE Then Return
	Local $agents = GetAgentArray($ID_AGENT_TYPE_NPC)
	Local $found = Null
	For $agent In $agents
		If Not EliteTomeIsWantedBoss($agent) Then ContinueLoop
		Local $id = DllStructGetData($agent, 'ID')
		If GetIsDead($agent) Or BitAND(DllStructGetData($agent, 'TypeMap'), $ID_TYPEMAP_DEATH_STATE) Then
			Info('The boss is dead')
			EliteTomeNoteBoss($agent)
			$elite_tome_boss_dead = True
			Return
		EndIf
		; ID used again by an ally
		If DllStructGetData($agent, 'Allegiance') <> $ID_ALLEGIANCE_FOE Then ContinueLoop
		If $id == $elite_tome_boss_id Then
			$found = $agent
		ElseIf $elite_tome_boss_id == 0 And $found == Null And Not MapExists($elite_tome_given_up, String($id)) And AutoSweepCanReach($agent) Then
			$found = $agent
		EndIf
	Next
	If $found <> Null Then
		EliteTomeNoteBoss($found)
		Return
	EndIf
	; Gone for a while with the player next to where it was: killed, and its body used up
	If $elite_tome_boss_id == 0 Or Not $elite_tome_boss_near Or TimerDiff($elite_tome_boss_seen_timer) < $ELITE_TOME_GONE_MS Or Not IsPlayerAlive() Then Return
	If GetDistanceToPoint(GetMyAgent(), $elite_tome_boss_x, $elite_tome_boss_y) < $ELITE_TOME_GONE_RANGE Then
		Info('The boss is gone, it must be dead')
		$elite_tome_boss_dead = True
	EndIf
EndFunc


Func EliteTomeNoteBoss($agent)
	$elite_tome_boss_id = DllStructGetData($agent, 'ID')
	$elite_tome_boss_x = DllStructGetData($agent, 'X')
	$elite_tome_boss_y = DllStructGetData($agent, 'Y')
	$elite_tome_boss_seen_timer = TimerInit()
	$elite_tome_boss_near = GetDistanceToPoint(GetMyAgent(), $elite_tome_boss_x, $elite_tome_boss_y) < $ELITE_TOME_GONE_RANGE
EndFunc


;~ True for the bosses of the profession. Told once, by agent ID: a body may no longer look like a boss.
Func EliteTomeIsWantedBoss($agent)
	Local $key = String(DllStructGetData($agent, 'ID'))
	If MapExists($elite_tome_bosses, $key) Then Return $elite_tome_bosses[$key]
	If DllStructGetData($agent, 'Allegiance') <> $ID_ALLEGIANCE_FOE Or Not GetIsBoss($agent) Then Return False
	Local $profession = GetAgentProfession($agent)
	; Unknown: gone for, rather than walked past
	Local $wanted = $profession == $elite_tome_profession Or $profession == 0
	Notice('Boss seen at (' & Round(DllStructGetData($agent, 'X')) & ', ' & Round(DllStructGetData($agent, 'Y')) & '): model ' _
		& DllStructGetData($agent, 'ModelID') & ', profession ' & $profession & ($wanted ? ', going for it' : ', not the one wanted (' & $elite_tome_profession & ')'))
	$elite_tome_bosses[$key] = $wanted
	Return $wanted
EndFunc


;~ Picks up around the boss: the tome whatever the loot options say, the rest as in the loot options
Func EliteTomePickUp()
	; The drops appear a moment after the kill
	RandomSleep(1500)
	PickUpItems(Null, EliteTomeShouldPickItem, $ELITE_TOME_GONE_RANGE)
EndFunc


Func EliteTomeShouldPickItem($item)
	If $runtime_status == 'RUNNING' And DllStructGetData($item, 'ModelID') == $elite_tome_model Then Return True
	Return AutoSweepShouldPickItem($item)
EndFunc


;~ Places to look for the boss at, in order ([n][2] x, y): the route, then where bosses were killed before
Func EliteTomePlaces($area, $route)
	Local $routePoints = TitleTourParseTable($route, 2)
	Local $known = TitleTourParseTable(IniRead($ELITE_TOME_BOSSES_FILE, $area, $elite_tome_profession, ''), 2)
	Local $places = $routePoints
	For $i = 0 To UBound($known) - 1
		If EliteTomeIsKnownPlace($routePoints, $known[$i][0], $known[$i][1]) Then ContinueLoop
		Local $count = UBound($places)
		ReDim $places[$count + 1][2]
		$places[$count][0] = $known[$i][0]
		$places[$count][1] = $known[$i][1]
	Next
	Return $places
EndFunc


;~ Remembers where the boss was killed, latest first
Func EliteTomeSavePlace($area)
	Local $known = TitleTourParseTable(IniRead($ELITE_TOME_BOSSES_FILE, $area, $elite_tome_profession, ''), 2)
	Local $text = Round($elite_tome_boss_x) & '|' & Round($elite_tome_boss_y), $count = 1
	For $i = 0 To UBound($known) - 1
		If $count >= $ELITE_TOME_MAX_PLACES Then ExitLoop
		If ComputeDistance($known[$i][0], $known[$i][1], $elite_tome_boss_x, $elite_tome_boss_y) < $ELITE_TOME_SAME_PLACE Then ContinueLoop
		$text &= ',' & $known[$i][0] & '|' & $known[$i][1]
		$count += 1
	Next
	IniWrite($ELITE_TOME_BOSSES_FILE, $area, $elite_tome_profession, $text)
EndFunc


Func EliteTomeIsKnownPlace(ByRef $places, $x, $y)
	For $i = 0 To UBound($places) - 1
		If ComputeDistance($places[$i][0], $places[$i][1], $x, $y) < $ELITE_TOME_SAME_PLACE Then Return True
	Next
	Return False
EndFunc

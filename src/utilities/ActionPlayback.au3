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
; Action Playback: replays a recording made by Action Recorder.
;
; - The path is walked point by point, so every action happens where it was recorded.
; - Waiting times of the recording are kept (standing still before a pull, waiting for energy...).
; - Agents are not identified by their ID, which changes in every instance: NPCs, foes, items and
;   signposts are found again by model and position, heroes by party index, players by name.
; - With builds: travels to the start outpost, sets up the recorded heroes and loads the recorded
;   builds, the recorded skills are used by slot.
; - Without builds (vanquish style): keeps the party and bars of the player. Recorded skills are not
;   replayed: on the way, every foe in aggro range is fought like the vanquish bots do, by casting
;   skills 1 to 8 (KillFoesInArea), and the recorded pauses of the path are not kept.
#CE ===========================================================================

#include-once
#RequireAdmin
#NoTrayIcon

#include '../../lib/GWA2.au3'
#include '../../lib/GWA2_ID.au3'
#include '../../lib/JSON.au3'
#include '../../lib/Utils.au3'
#include '../../lib/Utils-Agents.au3'
#include '../../lib/Utils-Party.au3'
#include 'ActionRecorder.au3'

Opt('MustDeclareVars', True)

Global Const $ACTION_PLAYBACK_INFORMATIONS = 'Replays a recording made by Action Recorder.' & @CRLF _
	& '- Choose the recording and the farm type on the Main tab, then press Start.' & @CRLF _
	& '- With builds: travels to the start outpost, adds the recorded heroes, loads the recorded builds' & @CRLF _
	& '  and casts the recorded skills. The path is walked point by point and pauses of the recording are kept.' & @CRLF _
	& '- Without builds (vanquish style): your party and skill bars are kept. The path is walked and every foe' & @CRLF _
	& '  in aggro range on the way is killed by casting skills 1 to 8, like the vanquish bots.' & @CRLF _
	& '  Use a build that can be played from skill 1 to 8 (no combos). Consets and summoning stones follow the options.' & @CRLF _
	& '- NPCs, foes, items and signposts are found again by model and position.' & @CRLF _
	& '- Tick Loop Runs on the Options tab to replay the recording again and again.' & @CRLF _
	& 'A recording that starts in an explorable area must be started from that area.'
Global Const $ACTION_PLAYBACK_DURATION = 20 * 60 * 1000
Global Const $ACTION_PLAYBACK_MAX_WAIT_MS = 120000
Global Const $ACTION_PLAYBACK_MAP_TIMEOUT_MS = 90000
Global Const $ACTION_PLAYBACK_PATH_PRECISION = 140
Global Const $ACTION_PLAYBACK_STOP_PRECISION = 60
Global Const $ACTION_PLAYBACK_MATCH_RANGE = 2500
Global Const $ACTION_PLAYBACK_ITEM_RANGE = 800
Global Const $ACTION_PLAYBACK_DEAD_TIMEOUT_MS = 30000
; Without builds: heroes can take a while to resurrect the player in the middle of a fight
Global Const $ACTION_PLAYBACK_FIGHT_DEAD_TIMEOUT_MS = 120000
; Without builds: longest pause kept before an action other than walking (NPC talks, dialogs...)
Global Const $ACTION_PLAYBACK_NO_BUILDS_MAX_WAIT_MS = 5000
Global Const $ACTION_PLAYBACK_FIGHT_RANGE = $WIDE_PLAYER_AGGRO_RANGE

; Events that only describe what happened: they are not replayed
Global Const $ACTION_PLAYBACK_INFO_EVENTS = '|move|target|state|cast|party|build_change|packet|drop_buff|'
; Fighting events: without builds, fights are handled like the vanquish bots instead
Global Const $ACTION_PLAYBACK_FIGHT_EVENTS = '|skill|hero_skill|attack|call_target|cancel|'

Global $action_playback_header = Null
Global $action_playback_events[0]
Global $action_playback_builds = True


;~ Playback bot: one replay of the chosen recording per run
Func ActionPlaybackFarm()
	Local $fileName = ActionRecordingSetting('playback', 'file', '')
	If $fileName == '' Then
		Error('No recording chosen: pick one on the Main tab')
		Return $PAUSE
	EndIf
	If Not ActionPlaybackLoad($ACTION_RECORDING_FOLDER & $fileName) Then Return $PAUSE

	Local $farmType = ActionRecordingFarmType('playback')
	$action_playback_builds = $farmType == $ACTION_FARM_TYPE_BUILDS
	Local $recordedType = ActionValue($action_playback_header, 'farm_type', $ACTION_FARM_TYPE_BUILDS)
	Notice('Playing ' & ActionValue($action_playback_header, 'name', $fileName) & ' ' & ActionRecordingFarmTypeLabel($farmType) _
		& ' (recorded ' & ActionRecordingFarmTypeLabel($recordedType) & ', ' & UBound($action_playback_events) & ' events, ' _
		& ConvertTimeToMinutesString(ActionValue($action_playback_header, 'duration_ms', 0)) & ')')
	If Not ActionValue($action_playback_header, 'packet_capture', False) Then
		Warn('This recording was made without packet capture: it has no dialogs, NPC talks, pickups or travel')
	EndIf

	If ActionPlaybackSetup() == $FAIL Then Return $FAIL
	Return ActionPlaybackRun()
EndFunc


;~ Read a recording: header line, then one event per line
Func ActionPlaybackLoad($filePath)
	Local $file = FileOpen($filePath, $FO_READ + $FO_UTF8)
	If $file == -1 Then
		Error('Cannot open ' & $filePath)
		Return False
	EndIf
	Local $lines = StringSplit(StringStripCR(FileRead($file)), @LF)
	FileClose($file)

	Local $events[$lines[0]]
	Local $count = 0
	$action_playback_header = Null
	For $i = 1 To $lines[0]
		Local $line = StringStripWS($lines[$i], 3)
		If StringRight($line, 1) == ',' Then $line = StringTrimRight($line, 1)
		If StringLeft($line, 14) == '{"recording": ' Then
			$action_playback_header = _JSON_Parse(StringTrimLeft($line, 14))
		ElseIf StringLeft($line, 1) == '{' Then
			Local $event = _JSON_Parse($line)
			If @error Or Not IsMap($event) Or Not MapExists($event, 'type') Then ContinueLoop
			$events[$count] = $event
			$count += 1
		EndIf
	Next
	ReDim $events[$count]
	$action_playback_events = $events

	If Not IsMap($action_playback_header) Or ActionValue($action_playback_header, 'format', '') <> $ACTION_RECORDING_FORMAT Then
		Error('Not an action recording: ' & $filePath)
		Return False
	EndIf
	If ActionValue($action_playback_header, 'version', 0) > $ACTION_RECORDING_VERSION Then
		Error('This recording was made by a newer version of the recorder')
		Return False
	EndIf
	If $count == 0 Then
		Error('This recording is empty')
		Return False
	EndIf
	Return True
EndFunc


;~ Start state: start map, difficulty, party and builds, start position
Func ActionPlaybackSetup()
	Local $start = $action_playback_header['start']
	Local $startMap = $start['map']
	If GetMapID() <> $startMap Then
		If $start['map_type'] <> $ID_OUTPOST Then
			Error('This recording starts in ' & $start['map_name'] & ', an explorable area: go there and start again')
			Return $FAIL
		EndIf
		If TravelToOutpost($startMap, $district_name) == $FAIL Then Return $FAIL
	EndIf

	If GetMapType() == $ID_OUTPOST Then
		If $action_playback_builds Then ActionPlaybackSetupParty($action_playback_header['party'])
		SwitchMode($start['hard_mode'] ? $ID_HARD_MODE : $ID_NORMAL_MODE)
		RandomSleep(300)
	ElseIf $action_playback_builds Then
		Warn('Builds and heroes can only be set up in an outpost: keeping the current ones')
	EndIf

	If GetDistanceToPoint(GetMyAgent(), $start['x'], $start['y']) > $ACTION_PLAYBACK_STOP_PRECISION * 2 Then
		Info('Going to the start position')
		MoveTo($start['x'], $start['y'], $ACTION_PLAYBACK_STOP_PRECISION)
	EndIf
	Return $SUCCESS
EndFunc


;~ Recorded heroes, in the recorded order, with the recorded builds
Func ActionPlaybackSetupParty($party)
	Local $noHeroes[0]
	Local $heroes = ActionValue($party, 'heroes', $noHeroes)
	If Not IsArray($heroes) Then $heroes = $noHeroes
	Local $sameHeroes = GetHeroCount() == UBound($heroes)
	For $i = 0 To UBound($heroes) - 1
		If Not $sameHeroes Then ExitLoop
		Local $hero = $heroes[$i]
		If PartyHeroCatalogID($i + 1) <> $hero['hero_id'] Then $sameHeroes = False
	Next
	If Not $sameHeroes Then
		Info('Setting up ' & UBound($heroes) & ' hero(es)')
		KickAllHeroes()
		RandomSleep(500)
		For $hero In $heroes
			AddHero($hero['hero_id'])
			RandomSleep(300)
		Next
	EndIf

	Local $playerBuild = ActionValue($party, 'player_build', '')
	If $playerBuild <> '' And Not HeroHasTemplate(0, $playerBuild) Then
		Info('Loading player build ' & $playerBuild)
		LoadSkillTemplate($playerBuild)
		RandomSleep(500)
	EndIf
	For $hero In $heroes
		Local $build = ActionValue($hero, 'build', '')
		If $build == '' Or $hero['index'] > GetHeroCount() Or HeroHasTemplate($hero['index'], $build) Then ContinueLoop
		Info('Loading build of ' & $hero['name'])
		LoadSkillTemplate($build, $hero['index'])
		RandomSleep(300)
	Next
EndFunc


;~ Replay the events with the recorded pauses
Func ActionPlaybackRun()
	Local $count = UBound($action_playback_events)
	Local $previousTime = 0
	Local $clock = TimerInit()
	Local $recordedVanquish = False
	For $i = 0 To $count - 1
		If $runtime_status <> 'RUNNING' Then Return $PAUSE
		Local $event = $action_playback_events[$i]
		Local $type = $event['type']
		If Not ActionPlaybackIsReplayed($type) Then ContinueLoop

		; Wait as long as the player did between the previous action and this one
		; Without builds, the time spent walking and fighting is not the recorded one: only short pauses before actions are kept
		If $type <> 'map' And ($action_playback_builds Or $type <> 'pos') Then
			Local $wait = $event['t'] - $previousTime - TimerDiff($clock)
			Local $maxWait = $action_playback_builds ? $ACTION_PLAYBACK_MAX_WAIT_MS : $ACTION_PLAYBACK_NO_BUILDS_MAX_WAIT_MS
			If $wait > 0 And Not ActionPlaybackSleep(_Min($wait, $maxWait)) Then Return $PAUSE
		EndIf
		$previousTime = $event['t']
		$clock = TimerInit()

		; Without builds, foes met on the way are killed before going on
		If Not $action_playback_builds And $type <> 'map' And $type <> 'stop' Then
			If ActionPlaybackFight() == $FAIL Then Return $FAIL
			If $runtime_status <> 'RUNNING' Then Return $PAUSE
		EndIf

		If ActionPlaybackEvent($event, $i) == $FAIL Then Return $FAIL
		If $type == 'map' Then $clock = TimerInit()
		If $type == 'stop' Then
			$recordedVanquish = ActionValue($event, 'vanquished', False)
			ExitLoop
		EndIf

		If ActionPlaybackWaitWhileDead() == $FAIL Then Return $FAIL
	Next
	Return ActionPlaybackFinish($recordedVanquish)
EndFunc


;~ True for the events that are replayed with the chosen farm type
Func ActionPlaybackIsReplayed($type)
	If StringInStr($ACTION_PLAYBACK_INFO_EVENTS, '|' & $type & '|') Then Return False
	If Not $action_playback_builds And StringInStr($ACTION_PLAYBACK_FIGHT_EVENTS, '|' & $type & '|') Then Return False
	Return True
EndFunc


;~ Without builds: kill the foes in aggro range like the vanquish bots, casting skills 1 to 8, then pick up the loot
Func ActionPlaybackFight()
	If GetMapType() <> $ID_EXPLORABLE Or IsPlayerDead() Then Return $SUCCESS
	If CountFoesInRangeOfAgent(GetMyAgent(), $ACTION_PLAYBACK_FIGHT_RANGE) == 0 Then Return $SUCCESS
	; Copy of the default options
	Local $options = $default_move_aggro_kill_options
	$options['fightRange'] = $ACTION_PLAYBACK_FIGHT_RANGE
	$options['abortCondition'] = ActionPlaybackStopRequested
	Return KillFoesInArea($options)
EndFunc


Func ActionPlaybackStopRequested()
	Return $runtime_status <> 'RUNNING'
EndFunc


;~ A dead player can be resurrected by heroes, a wipe ends the run
Func ActionPlaybackWaitWhileDead()
	If GetMapType() <> $ID_EXPLORABLE Or Not IsPlayerDead() Then Return $SUCCESS
	Warn('Player is dead, waiting to be resurrected')
	Local $timeout = $action_playback_builds ? $ACTION_PLAYBACK_DEAD_TIMEOUT_MS : $ACTION_PLAYBACK_FIGHT_DEAD_TIMEOUT_MS
	Local $deadTimer = TimerInit()
	While IsPlayerDead() And TimerDiff($deadTimer) < $timeout And $runtime_status == 'RUNNING'
		If Not $action_playback_builds And IsPlayerAndPartyWiped() Then ExitLoop
		Sleep(500)
	WEnd
	If $runtime_status <> 'RUNNING' Then Return $SUCCESS
	If IsPlayerDead() Then
		Error(IsPlayerAndPartyWiped() ? 'Party wiped, stopping the playback' : 'Player stayed dead, stopping the playback')
		Return $FAIL
	EndIf
	Return $SUCCESS
EndFunc


;~ End of the recording: a recording that vanquished its map must vanquish it again
Func ActionPlaybackFinish($recordedVanquish)
	If Not $action_playback_builds Then
		; Last foes around the end point
		If ActionPlaybackFight() == $FAIL Then Return $FAIL
		If $runtime_status <> 'RUNNING' Then Return $PAUSE
	EndIf
	If $recordedVanquish And GetMapType() == $ID_EXPLORABLE Then
		If Not GetAreaVanquished() Then
			Error('The map has not been completely vanquished: ' & GetFoesToKill() & ' foe(s) left')
			Return $FAIL
		EndIf
		Notice('Map has been fully vanquished')
	EndIf
	Notice('Playback finished')
	Return $SUCCESS
EndFunc


;~ Replay one event
Func ActionPlaybackEvent($event, $index)
	Local $agent
	Switch $event['type']
		Case 'pos'
			ActionPlaybackWalk($event['x'], $event['y'], ActionPlaybackNextIsPath($index) ? $ACTION_PLAYBACK_PATH_PRECISION : $ACTION_PLAYBACK_STOP_PRECISION, $event['map'])
		Case 'map'
			Return ActionPlaybackWaitMap($event)
		Case 'skill'
			ActionPlaybackSkill($event)
		Case 'hero_skill'
			$agent = ActionPlaybackFindAgent($event)
			If $event['hero'] > 0 And $event['hero'] <= GetHeroCount() And $event['slot'] > 0 Then UseHeroSkill($event['hero'], $event['slot'], $agent)
		Case 'attack'
			$agent = ActionPlaybackFindAgent($event)
			If $agent <> Null Then Attack($agent, ActionValue($event, 'call', 0) <> 0)
		Case 'call_target'
			$agent = ActionPlaybackFindAgent($event)
			If $agent <> Null Then CallTarget($agent)
		Case 'cancel'
			CancelAction()
		Case 'npc'
			$agent = ActionPlaybackFindAgent($event)
			If $agent == Null Then Return ActionPlaybackMissing($event, 'NPC')
			Info('Talking to NPC ' & $event['target_model'])
			GoToNPC($agent)
		Case 'follow'
			$agent = ActionPlaybackFindAgent($event)
			If $agent <> Null Then GoPlayer($agent)
		Case 'signpost'
			$agent = ActionPlaybackFindAgent($event)
			If $agent == Null Then Return ActionPlaybackMissing($event, 'signpost')
			GoToSignpost($agent)
		Case 'pickup'
			ActionPlaybackPickUp($event)
		Case 'open_chest'
			SendPacket(0x8, $HEADER_OPEN_CHEST, ActionValue($event, 'value', 2))
			RandomSleep(500)
		Case 'dialog'
			Info('Dialog ' & $event['hex'])
			Dialog($event['id'])
			RandomSleep(400)
		Case 'travel'
			ActionPlaybackTravel($event)
		Case 'enter_mission'
			Info('Entering mission')
			EnterChallenge()
		Case 'enter_foreign_mission'
			EnterChallengeForeign()
		Case 'return_outpost'
			ReturnToOutpost()
		Case 'leave_party'
			If $action_playback_builds Then LeaveParty()
		Case 'weapon_set'
			SendPacket(0x8, $HEADER_SWITCH_SET, $event['set'])
			RandomSleep(150)
		Case 'difficulty'
			SwitchMode($event['mode'])
		Case 'hero_add'
			If $action_playback_builds Then AddHero($event['hero_id'])
		Case 'hero_kick'
			If $action_playback_builds Then KickHero($event['hero_id'])
		Case 'henchman_add', 'henchman_kick'
			If $action_playback_builds Then ActionPlaybackHenchman($event)
		Case 'hero_flag'
			If $event['hero'] <= 0 Or $event['hero'] > GetHeroCount() Then Return $SUCCESS
			If $event['clear'] Then
				CancelHero($event['hero'])
			Else
				CommandHero($event['hero'], $event['to_x'], $event['to_y'])
			EndIf
		Case 'flag_all'
			If $event['clear'] Then
				CancelAll()
			Else
				CommandAll($event['to_x'], $event['to_y'])
			EndIf
		Case 'hero_behavior'
			If $event['hero'] > 0 And $event['hero'] <= GetHeroCount() Then SetHeroBehaviour($event['hero'], $event['behavior'])
		Case 'hero_lock_target'
			$agent = ActionPlaybackFindAgent($event)
			If $event['hero'] > 0 And $event['hero'] <= GetHeroCount() Then LockHeroTarget($event['hero'], $agent == Null ? 0 : DllStructGetData($agent, 'ID'))
		Case 'hero_skill_toggle'
			If $event['hero'] > 0 And $event['hero'] <= GetHeroCount() Then ToggleHeroSkillSlot($event['hero'], $event['slot'])
		Case 'item_use', 'item_equip'
			ActionPlaybackItem($event)
		Case 'chat'
			; Commands only (/resign, /stuck...): chat messages are not repeated
			If $event['channel'] == '/' Then SendChat($event['text'], '/')
		Case 'skip_cinematic'
			SkipCinematic()
		Case 'stop'
			Return $SUCCESS
		Case Else
			Debug('Playback: event ' & $event['type'] & ' is not replayed')
	EndSwitch
	Return $SUCCESS
EndFunc


;~ True if the next replayed event is another path point: the player keeps running through this one
Func ActionPlaybackNextIsPath($index)
	For $i = $index + 1 To UBound($action_playback_events) - 1
		Local $next = $action_playback_events[$i]
		Local $type = $next['type']
		If Not ActionPlaybackIsReplayed($type) Then ContinueLoop
		Return $type == 'pos'
	Next
	Return False
EndFunc


;~ Walk to a path point; gives up (without failing) if blocked, the next point usually unblocks
Func ActionPlaybackWalk($x, $y, $precision, $mapID)
	If GetMapID() <> $mapID Then Return
	Local $me = GetMyAgent()
	Local $distance = GetDistanceToPoint($me, $x, $y)
	If $distance <= $precision Then Return
	Local $timeout = $distance * 6 + 3000
	Local $timer = TimerInit()
	Local $stuckTimer = TimerInit()
	Move($x, $y)
	While GetDistanceToPoint($me, $x, $y) > $precision
		If $runtime_status <> 'RUNNING' Or GetMapID() <> $mapID Or IsPlayerDead() Then Return
		If TimerDiff($timer) > $timeout Then
			Debug('Playback: could not reach (' & $x & ', ' & $y & ')')
			Return
		EndIf
		Sleep(50)
		If IsPlayerMoving() Then
			$stuckTimer = TimerInit()
		ElseIf TimerDiff($stuckTimer) > 600 Then
			Move($x, $y)
			$stuckTimer = TimerInit()
		EndIf
		$me = GetMyAgent()
	WEnd
EndFunc


;~ Map change: wait until the recorded map is loaded
Func ActionPlaybackWaitMap($event)
	If GetMapID() == $event['map'] And GetAgentExists(GetMyID()) Then Return $SUCCESS
	Info('Waiting for ' & ActionValue($event, 'map_name', 'map ' & $event['map']))
	Local $timer = TimerInit()
	While GetMapID() <> $event['map'] Or GetMyID() == 0 Or Not GetAgentExists(GetMyID())
		If $runtime_status <> 'RUNNING' Then Return $SUCCESS
		If TimerDiff($timer) > $ACTION_PLAYBACK_MAP_TIMEOUT_MS Then
			Error('Never arrived in ' & ActionValue($event, 'map_name', 'map ' & $event['map']) & ', now in ' & ActionRecordingMapName(GetMapID()))
			Return $FAIL
		EndIf
		Sleep(250)
	WEnd
	RandomSleep(1500)
	; Without builds, explorable areas are started like the vanquish bots do (both follow the run options)
	If Not $action_playback_builds And GetMapType() == $ID_EXPLORABLE Then
		If GetIsHardMode() Then UseConset()
		UseSummoningStone()
	EndIf
	Return $SUCCESS
EndFunc


;~ Skill of the player: by slot with builds, by skill ID without
Func ActionPlaybackSkill($event)
	Local $skillID = $event['skill']
	Local $slot = $action_playback_builds ? $event['slot'] : 0
	If $slot < 1 Or $slot > 8 Or GetSkillbarSkillID($slot) <> $skillID Then $slot = ActionRecordingSkillSlot($skillID)
	If $slot == 0 Then
		Warn('Skill ' & $skillID & ' is not on the skill bar, skipped')
		Return
	EndIf

	Local $target = Null
	Local $kind = ActionValue($event, 'target_kind', 'none')
	If $kind <> 'none' And $kind <> 'self' Then
		$target = ActionPlaybackFindAgent($event)
		If $target == Null Then
			Warn('Target of skill ' & $slot & ' not found, skipped')
			Return
		EndIf
	EndIf

	Local $rechargeTimer = TimerInit()
	While Not IsRecharged($slot) And TimerDiff($rechargeTimer) < 5000 And $runtime_status == 'RUNNING'
		Sleep(50)
	WEnd
	UseSkill($slot, $target, ActionValue($event, 'call', 0) <> 0)
	; Let the cast start, then wait for its end
	Sleep(150)
	Local $castTimer = TimerInit()
	While IsCasting(GetMyAgent()) And TimerDiff($castTimer) < 6000
		Sleep(50)
	WEnd
EndFunc


;~ Item on the ground: closest item of the same model near the recorded place
Func ActionPlaybackPickUp($event)
	Local $model = ActionValue($event, 'target_item_model', 0)
	Local $x = ActionValue($event, 'target_x', $event['x'])
	Local $y = ActionValue($event, 'target_y', $event['y'])
	Local $bestItem = Null, $bestDistance = $ACTION_PLAYBACK_ITEM_RANGE
	For $agent In GetAgentArray($ID_AGENT_TYPE_ITEM)
		If DllStructGetData($agent, 'Type') <> $ID_AGENT_TYPE_ITEM Then ContinueLoop
		Local $distance = GetDistanceToPoint($agent, $x, $y)
		If $distance >= $bestDistance Then ContinueLoop
		Local $item = GetItemByAgentID(DllStructGetData($agent, 'ID'))
		If $item == Null Then ContinueLoop
		If $model <> 0 And DllStructGetData($item, 'ModelID') <> $model Then ContinueLoop
		$bestItem = $item
		$bestDistance = $distance
	Next
	If $bestItem == Null Then
		; Without builds, the loot is usually picked up already after the fight
		If $action_playback_builds Then
			ActionPlaybackMissing($event, 'item')
		Else
			Debug('Playback: item ' & $model & ' already picked up or gone')
		EndIf
		Return
	EndIf
	Local $agentID = DllStructGetData($bestItem, 'AgentID')
	PickUpItem($bestItem)
	Local $timer = TimerInit()
	While GetAgentExists($agentID) And TimerDiff($timer) < 5000 And $runtime_status == 'RUNNING'
		Sleep(100)
	WEnd
EndFunc


;~ Travel: same map means a district change, otherwise the district chosen in the options is used
Func ActionPlaybackTravel($event)
	Local $mapID = $event['to_map']
	Info('Travelling to ' & ActionRecordingMapName($mapID))
	If GetMapID() == $mapID Then
		MoveMap($mapID, $event['region'], 0, $event['language'])
		WaitMapLoading($mapID, 30000)
	Else
		TravelToOutpost($mapID, $district_name)
	EndIf
EndFunc


;~ Henchmen: the recorded agent if it can be found again, else the recorded ID
Func ActionPlaybackHenchman($event)
	Local $agent = ActionPlaybackFindAgent($event)
	Local $henchmanID = $agent == Null ? $event['target_id'] : DllStructGetData($agent, 'ID')
	SendPacket(0x8, $event['type'] == 'henchman_add' ? $HEADER_PARTY_INVITE_NPC : $HEADER_PARTY_KICK_NPC, $henchmanID)
	RandomSleep(300)
EndFunc


;~ Item used or equipped: same model, taken from the inventory
Func ActionPlaybackItem($event)
	Local $model = ActionValue($event, 'item_model', 0)
	If $model == 0 Then Return
	Local $bagAndSlot = FindInInventory($model)
	If $bagAndSlot[0] == 0 Then
		Warn('Item ' & $model & ' is not in the inventory, skipped')
		Return
	EndIf
	Local $item = GetItemBySlot($bagAndSlot[0], $bagAndSlot[1])
	If $event['type'] == 'item_use' Then
		UseItem($item)
	Else
		EquipItem($item)
	EndIf
	RandomSleep(300)
EndFunc


;~ Find the agent an event was about, in this instance
Func ActionPlaybackFindAgent($event)
	Local $kind = ActionValue($event, 'target_kind', 'none')
	Switch $kind
		Case 'none', 'gone'
			Return Null
		Case 'self'
			Return GetMyAgent()
		Case 'hero'
			Local $heroIndex = ActionValue($event, 'target_hero', 0)
			If $heroIndex < 1 Or $heroIndex > GetHeroCount() Then Return Null
			Return GetAgentByID(GetHeroID($heroIndex))
	EndSwitch

	Local $type = ActionValue($event, 'target_type', $ID_AGENT_TYPE_NPC)
	; Signposts and chests are told apart by their gadget, everything else by its model
	Local $modelField = $kind == 'gadget' ? 'GadgetID' : 'ModelID'
	Local $model = $kind == 'gadget' ? ActionValue($event, 'target_gadget', -1) : ActionValue($event, 'target_model', -1)
	Local $name = ActionValue($event, 'target_name', '')
	Local $x = ActionValue($event, 'target_x', $event['x'])
	Local $y = ActionValue($event, 'target_y', $event['y'])
	Local $myID = GetMyID()
	Local $best = Null, $bestDistance = $ACTION_PLAYBACK_MATCH_RANGE
	Local $fallback = Null, $fallbackDistance = $ACTION_PLAYBACK_MATCH_RANGE
	For $agent In GetAgentArray($type)
		If DllStructGetData($agent, 'Type') <> $type Or DllStructGetData($agent, 'ID') == $myID Then ContinueLoop
		If $type == $ID_AGENT_TYPE_NPC And GetIsDead($agent) Then ContinueLoop
		Local $distance = GetDistanceToPoint($agent, $x, $y)
		If $kind == 'player' Then
			If $name <> '' And GetPlayerName($agent) <> $name Then ContinueLoop
		ElseIf DllStructGetData($agent, $modelField) <> $model Then
			; Any living foe will do for an attack when the recorded one is not there
			If $kind == 'foe' And DllStructGetData($agent, 'Allegiance') == $ID_ALLEGIANCE_FOE And $distance < $fallbackDistance Then
				$fallback = $agent
				$fallbackDistance = $distance
			EndIf
			ContinueLoop
		EndIf
		If $distance < $bestDistance Then
			$best = $agent
			$bestDistance = $distance
		EndIf
	Next
	If $best == Null Then Return $fallback
	Return $best
EndFunc


Func ActionPlaybackMissing($event, $what)
	Warn('Playback: ' & $what & ' ' & ActionValue($event, 'target_model', '') & ' not found near (' _
		& ActionValue($event, 'target_x', $event['x']) & ', ' & ActionValue($event, 'target_y', $event['y']) & '), skipped')
	Return $SUCCESS
EndFunc


;~ Sleep that stops when the bot is paused
Func ActionPlaybackSleep($duration)
	Local $timer = TimerInit()
	While TimerDiff($timer) < $duration
		If $runtime_status <> 'RUNNING' Then Return False
		Sleep(_Min(100, $duration - TimerDiff($timer) + 1))
	WEnd
	Return True
EndFunc

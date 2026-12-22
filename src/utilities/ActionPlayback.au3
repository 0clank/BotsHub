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
; - Each kind of action (movement, builds, abilities, dialogs...) is replayed only when ticked.
;   Builds and heroes are set up in the start outpost; skills are used by slot, or found on the bar
;   by skill ID when the bar is not the recorded one.
; - Kill foes on the way: every foe in aggro range is fought like the vanquish bots do, by casting
;   skills 1 to 8 (KillFoesInArea), and the recorded pauses of the path are not kept.
;   Foes that run away from the path are not chased, unless the map has to be vanquished.
; - A NPC that is not there is waited for (2 times 30 seconds). A dialog that had no effect is tried again
;   after 30 seconds, 2 times, by talking to the NPC again. The game does not tell whether a dialog worked:
;   only quests taken, quest rewards, and dialogs that change the map can be checked, see ActionPlaybackDialog.
; - Pickups, signposts and chests, travels, missions and returns to the outpost are retried the same way when they fail.
; - Completion: end of the recording, final map of the recording reached, or map vanquished.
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
	& '- Choose the recording on the Main tab and tick what to replay, then press Start.' & @CRLF _
	& '  Choosing a recording ticks what it contains and the Kill foes setting it was recorded with.' & @CRLF _
	& '- Builds and Heroes: the recorded builds and heroes are set up in the start outpost.' & @CRLF _
	& '  Unticked, your own skill bars and party are kept.' & @CRLF _
	& '- The path is walked point by point and pauses of the recording are kept.' & @CRLF _
	& '- Kill foes on the way: every foe in aggro range is killed by casting skills 1 to 8, like the vanquish bots.' & @CRLF _
	& '  Foes running away from the path are not chased, unless the map has to be vanquished.' & @CRLF _
	& '  Use a build that can be played from skill 1 to 8 (no combos). Consets and summoning stones follow the options.' & @CRLF _
	& '- Completes at the end of the recording, when its final map is reached, or when the map is vanquished.' & @CRLF _
	& '- Every action is written in the console, numbered: [12/530] Walk to (3572, -2135).' & @CRLF _
	& '- NPCs, foes, items and signposts are found again by model and position.' & @CRLF _
	& '- A missing NPC is waited for 2 x 30 seconds. A failed dialog (NPC out of reach, quest not taken, map not changed)' & @CRLF _
	& '  is tried again up to 2 times, 30 seconds apart, by talking to the NPC again.' & @CRLF _
	& '- Pickups, chests and travels that fail are tried again the same way. With Kill foes, items that are gone are not' & @CRLF _
	& '  waited for: the loot was picked up after the fight.' & @CRLF _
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
; NPC not found or dialog without effect: number of retries, and time before each of them
Global Const $ACTION_PLAYBACK_RETRIES = 2
Global Const $ACTION_PLAYBACK_RETRY_WAIT_MS = 30000
; Time given to a dialog to show its effect, and distance from which a NPC can be talked to
Global Const $ACTION_PLAYBACK_DIALOG_CHECK_MS = 5000
Global Const $ACTION_PLAYBACK_DIALOG_RANGE = 500
; Time given to a pickup, to a chest to drop its item, and to a mission or a return to the outpost to start loading
Global Const $ACTION_PLAYBACK_PICKUP_CHECK_MS = 5000
Global Const $ACTION_PLAYBACK_CHEST_CHECK_MS = 5000
Global Const $ACTION_PLAYBACK_TRAVEL_CHECK_MS = 20000
; Items this close to a chest came out of it
Global Const $ACTION_PLAYBACK_CHEST_DROP_RANGE = 600
; Killing foes on the way: heroes can take a while to resurrect the player in the middle of a fight
Global Const $ACTION_PLAYBACK_FIGHT_DEAD_TIMEOUT_MS = 120000
; Killing foes on the way: longest pause kept before an action other than walking (NPC talks, dialogs...)
Global Const $ACTION_PLAYBACK_FIGHT_MAX_WAIT_MS = 5000
Global Const $ACTION_PLAYBACK_FIGHT_RANGE = $WIDE_PLAYER_AGGRO_RANGE
; Killing foes on the way: foes further than this from the recorded path are left alone, fleeing ones are not chased
Global Const $ACTION_PLAYBACK_LEASH_RANGE = $ACTION_PLAYBACK_FIGHT_RANGE + 500

; Events that only describe what happened: they are not replayed
Global Const $ACTION_PLAYBACK_INFO_EVENTS = '|move|target|state|cast|party|build_change|packet|drop_buff|'

Global $action_playback_header = Null
Global $action_playback_events[0]
; Kinds of actions replayed: ticked and present in the recording, category -> True/False
Global $action_playback_replay[]
Global $action_playback_kill_foes = False
Global $action_playback_completion = $ACTION_COMPLETION_END
; Current conversation, replayed when a dialog has to be tried again: NPC event (Null if none), whether the NPC
; was never found, and dialogs sent since
Global $action_playback_talk = Null
Global $action_playback_talk_missing = False
Global $action_playback_talk_dialogs[0]
; Current chest or signpost: its event (Null if none), whether it was never found, and agent ID of the last chest opened
Global $action_playback_chest = Null
Global $action_playback_chest_missing = False
Global $action_playback_opened_chest = 0
; Recorded place of the event being replayed, fights stay around it: map, x, y
Global $action_playback_place[3] = [0, 0, 0]

; Recorded pauses of at least this long are written in the console
Global Const $ACTION_PLAYBACK_LOGGED_WAIT_MS = 2000


;~ Playback bot: one replay of the chosen recording per run
Func ActionPlaybackFarm()
	Local $fileName = ActionRecordingSetting('playback', 'file', '')
	If $fileName == '' Then
		Error('No recording chosen: pick one on the Main tab')
		Return $PAUSE
	EndIf
	Return ActionPlaybackPlayFile($ACTION_RECORDING_FOLDER & $fileName, True)
EndFunc


;~ Replay a recording file, with the Playback settings of the Main tab (Action Playback, for debugging),
;~ or exactly as it was recorded (recorded bots and campaign steps): everything it contains, kill foes as recorded
Func ActionPlaybackPlayFile($filePath, $useSettings)
	If Not ActionPlaybackLoad($filePath) Then Return $PAUSE
	If $useSettings Then
		ActionPlaybackReadSettings()
	Else
		ActionPlaybackRecordedSettings()
	EndIf
	Local $fileName = StringRegExpReplace($filePath, '^.*[\\/]', '')
	Notice('Playing ' & ActionValue($action_playback_header, 'name', $fileName) & ' (' & UBound($action_playback_events) & ' events, ' _
		& ConvertTimeToMinutesString(ActionValue($action_playback_header, 'duration_ms', 0)) & ')')
	Info('Replaying: ' & ActionRecordingCategoryLabels($action_playback_replay))
	If $action_playback_kill_foes Then Info('Killing the foes on the way with skills 1 to 8')
	Info('Complete at: ' & ActionRecordingCompletionLabel($action_playback_completion))
	If Not ActionValue($action_playback_header, 'packet_capture', False) Then
		Warn('This recording was made without packet capture: it has no dialogs, NPC talks, pickups or travel')
	EndIf

	If ActionPlaybackSetup() == $FAIL Then Return $FAIL
	Return ActionPlaybackRun()
EndFunc


;~ Settings of a recording played as it was recorded: what it contains, kill foes as recorded, and a recording
;~ that ended with the map vanquished must vanquish it again
Func ActionPlaybackRecordedSettings()
	$action_playback_replay = ActionRecordingRecordedCategories($action_playback_header)
	$action_playback_kill_foes = ActionRecordingKillFoes($action_playback_header)
	$action_playback_completion = ActionValue($action_playback_header, 'vanquished', False) == True ? $ACTION_COMPLETION_VANQUISH : $ACTION_COMPLETION_END
EndFunc


;~ Playback settings: kinds of actions ticked (and in the recording), killing foes, completion
Func ActionPlaybackReadSettings()
	Local $ticked = ActionRecordingCategories('playback')
	Local $recorded = ActionRecordingRecordedCategories($action_playback_header)
	Local $replay[]
	For $i = 0 To UBound($ACTION_CATEGORIES) - 1
		Local $key = $ACTION_CATEGORIES[$i][0]
		$replay[$key] = $ticked[$key] And $recorded[$key]
	Next
	$action_playback_replay = $replay
	$action_playback_kill_foes = ActionRecordingSetting('playback', 'kill_foes', '0') == '1'
	$action_playback_completion = ActionRecordingCompletion()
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
		Info('Travelling to the start map, ' & ActionRecordingMapName($startMap))
		If TravelToOutpost($startMap, $district_name) == $FAIL Then Return $FAIL
	EndIf

	Local $setupParty = $action_playback_replay['party'], $setupBuilds = $action_playback_replay['builds']
	If GetMapType() == $ID_OUTPOST Then
		If $setupParty Then ActionPlaybackSetupHeroes($action_playback_header['party'])
		If $setupBuilds Then ActionPlaybackSetupBuilds($action_playback_header['party'])
		Info('Setting ' & ($start['hard_mode'] ? 'hard' : 'normal') & ' mode')
		SwitchMode($start['hard_mode'] ? $ID_HARD_MODE : $ID_NORMAL_MODE)
		RandomSleep(300)
	ElseIf $setupParty Or $setupBuilds Then
		Warn('Builds and heroes can only be set up in an outpost: keeping the current ones')
	EndIf

	If GetDistanceToPoint(GetMyAgent(), $start['x'], $start['y']) > $ACTION_PLAYBACK_STOP_PRECISION * 2 Then
		Info('Going to the start position')
		MoveTo($start['x'], $start['y'], $ACTION_PLAYBACK_STOP_PRECISION)
	EndIf
	Return $SUCCESS
EndFunc


;~ Heroes of a party snapshot, empty array when there are none
Func ActionPlaybackHeroes($party)
	Local $noHeroes[0]
	Local $heroes = ActionValue($party, 'heroes', $noHeroes)
	If Not IsArray($heroes) Then Return $noHeroes
	Return $heroes
EndFunc


;~ Recorded heroes, in the recorded order
Func ActionPlaybackSetupHeroes($party)
	Local $heroes = ActionPlaybackHeroes($party)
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
EndFunc


;~ Recorded builds of the player and of the heroes; a hero gets its build only if it is in the same place of the party
Func ActionPlaybackSetupBuilds($party)
	Local $heroes = ActionPlaybackHeroes($party)
	Local $playerBuild = ActionValue($party, 'player_build', '')
	If $playerBuild <> '' And Not HeroHasTemplate(0, $playerBuild) Then
		Info('Loading player build ' & $playerBuild)
		LoadSkillTemplate($playerBuild)
		RandomSleep(500)
	EndIf
	For $hero In $heroes
		Local $build = ActionValue($hero, 'build', '')
		If $build == '' Or $hero['index'] > GetHeroCount() Or HeroHasTemplate($hero['index'], $build) Then ContinueLoop
		If PartyHeroCatalogID($hero['index']) <> $hero['hero_id'] Then
			Warn($hero['name'] & ' is not hero ' & $hero['index'] & ' of the party: its build is not loaded')
			ContinueLoop
		EndIf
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
	Local $finalMapIndex = ActionPlaybackFinalMapIndex()
	ActionPlaybackStartTalk(Null)
	ActionPlaybackForgetChest()
	; Number of the action in the console, among the replayed ones
	Local $step = 0, $stepCount = 0
	For $i = 0 To $count - 1
		Local $counted = $action_playback_events[$i]
		If ActionPlaybackIsReplayed($counted['type']) Then $stepCount += 1
	Next
	For $i = 0 To $count - 1
		If $runtime_status <> 'RUNNING' Then Return $PAUSE
		Local $event = $action_playback_events[$i]
		Local $type = $event['type']
		If Not ActionPlaybackIsReplayed($type) Then ContinueLoop
		$step += 1

		; Wait as long as the player did between the previous action and this one
		; When killing foes, the time spent walking and fighting is not the recorded one: only short pauses before actions are kept
		If $type <> 'map' And Not ($action_playback_kill_foes And $type == 'pos') Then
			Local $wait = $event['t'] - $previousTime - TimerDiff($clock)
			Local $maxWait = $action_playback_kill_foes ? $ACTION_PLAYBACK_FIGHT_MAX_WAIT_MS : $ACTION_PLAYBACK_MAX_WAIT_MS
			$wait = _Min($wait, $maxWait)
			If $wait >= $ACTION_PLAYBACK_LOGGED_WAIT_MS Then Info('Waiting ' & Round($wait / 1000) & ' s, as recorded')
			If $wait > 0 And Not ActionPlaybackSleep($wait) Then Return $PAUSE
		EndIf
		$previousTime = $event['t']
		$clock = TimerInit()

		$action_playback_place[0] = $event['map']
		$action_playback_place[1] = $event['x']
		$action_playback_place[2] = $event['y']

		; Foes met on the way are killed before going on
		If $action_playback_kill_foes And $type <> 'map' And $type <> 'stop' Then
			If ActionPlaybackFight() == $FAIL Then Return $FAIL
			If $runtime_status <> 'RUNNING' Then Return $PAUSE
		EndIf

		Info('[' & $step & '/' & $stepCount & '] ' & ActionPlaybackEventText($event))
		If ActionPlaybackEvent($event, $i) == $FAIL Then Return $FAIL
		If $type == 'map' Then $clock = TimerInit()
		If $type == 'stop' Then ExitLoop

		; Completion before the end of the recording
		Switch $action_playback_completion
			Case $ACTION_COMPLETION_MAP
				If $i == $finalMapIndex And $runtime_status == 'RUNNING' Then Return ActionPlaybackComplete('Reached ' & ActionRecordingMapName(GetMapID()))
			Case $ACTION_COMPLETION_VANQUISH
				If ActionPlaybackIsVanquished() Then Return ActionPlaybackComplete('Map has been fully vanquished')
		EndSwitch

		If ActionPlaybackWaitWhileDead() == $FAIL Then Return $FAIL
	Next
	Return ActionPlaybackFinish()
EndFunc


;~ True for the events of the kinds of actions replayed
Func ActionPlaybackIsReplayed($type)
	If StringInStr($ACTION_PLAYBACK_INFO_EVENTS, '|' & $type & '|') Then Return False
	Local $category = ActionRecordingCategory($type)
	If $category == '' Then Return True
	Return ActionValue($action_playback_replay, $category, True) == True
EndFunc


;~ Index of the last map change of the recording, -1 when it stays in its start map
Func ActionPlaybackFinalMapIndex()
	For $i = UBound($action_playback_events) - 1 To 0 Step -1
		Local $event = $action_playback_events[$i]
		If $event['type'] == 'map' Then Return $i
	Next
	Return -1
EndFunc


;~ Map in which the recording ends
Func ActionPlaybackFinalMap()
	Local $index = ActionPlaybackFinalMapIndex()
	If $index == -1 Then
		Local $start = $action_playback_header['start']
		Return $start['map']
	EndIf
	Local $event = $action_playback_events[$index]
	Return $event['map']
EndFunc


;~ Vanquish counter of an explorable area in hard mode at zero, after at least one kill (it reads 0 while the map loads)
Func ActionPlaybackIsVanquished()
	If GetMapType() <> $ID_EXPLORABLE Or Not GetIsHardMode() Then Return False
	Return GetFoesKilled() > 0 And GetFoesToKill() == 0
EndFunc


Func ActionPlaybackComplete($message)
	Notice($message)
	Notice('Playback finished')
	Return $SUCCESS
EndFunc


;~ Kill the foes in aggro range like the vanquish bots, casting skills 1 to 8, then pick up the loot
Func ActionPlaybackFight()
	If GetMapType() <> $ID_EXPLORABLE Or IsPlayerDead() Then Return $SUCCESS
	If CountFoesInRangeOfAgent(GetMyAgent(), $ACTION_PLAYBACK_FIGHT_RANGE) == 0 Then Return $SUCCESS
	; Copy of the default options
	Local $options = $default_move_aggro_kill_options
	$options['fightRange'] = $ACTION_PLAYBACK_FIGHT_RANGE
	$options['abortCondition'] = ActionPlaybackStopRequested
	$options['leash'] = ActionPlaybackLeash()
	$fight_leash = $options['leash']
	; Foes too far from the path are left alone
	Local $foesCount = CountFoesInRangeOfAgent(GetMyAgent(), $ACTION_PLAYBACK_FIGHT_RANGE, IsWithinFightLeash)
	If $foesCount == 0 Then Return $SUCCESS
	Info('Fighting ' & $foesCount & ' foe(s)')
	Local $result = KillFoesInArea($options)
	If $result <> $FAIL And $runtime_status == 'RUNNING' And Not IsPlayerDead() Then Info('Fight over')
	Return $result
EndFunc


;~ Limit of the fights: around the recorded place, not around the player who may have been drawn away from it
Func ActionPlaybackLeash()
	; A vanquish needs every foe dead, even the ones that run away
	If $action_playback_completion == $ACTION_COMPLETION_VANQUISH Then Return Null
	Local $me = GetMyAgent()
	Local $leash[3] = [$action_playback_place[1], $action_playback_place[2], $ACTION_PLAYBACK_LEASH_RANGE]
	; Player far away from the recorded place (path not replayed, resurrected elsewhere): fight around the player
	If GetMapID() <> $action_playback_place[0] Or GetDistanceToPoint($me, $leash[0], $leash[1]) > $ACTION_PLAYBACK_LEASH_RANGE + $ACTION_PLAYBACK_FIGHT_RANGE Then
		$leash[0] = DllStructGetData($me, 'X')
		$leash[1] = DllStructGetData($me, 'Y')
	EndIf
	Return $leash
EndFunc


Func ActionPlaybackStopRequested()
	Return $runtime_status <> 'RUNNING'
EndFunc


;~ A dead player can be resurrected by heroes, a wipe ends the run
Func ActionPlaybackWaitWhileDead()
	If GetMapType() <> $ID_EXPLORABLE Or Not IsPlayerDead() Then Return $SUCCESS
	Warn('Player is dead, waiting to be resurrected')
	Local $timeout = $action_playback_kill_foes ? $ACTION_PLAYBACK_FIGHT_DEAD_TIMEOUT_MS : $ACTION_PLAYBACK_DEAD_TIMEOUT_MS
	Local $deadTimer = TimerInit()
	While IsPlayerDead() And TimerDiff($deadTimer) < $timeout And $runtime_status == 'RUNNING'
		If $action_playback_kill_foes And IsPlayerAndPartyWiped() Then ExitLoop
		Sleep(500)
	WEnd
	If $runtime_status <> 'RUNNING' Then Return $SUCCESS
	If IsPlayerDead() Then
		Error(IsPlayerAndPartyWiped() ? 'Party wiped, stopping the playback' : 'Player stayed dead, stopping the playback')
		Return $FAIL
	EndIf
	Info('Resurrected, going on')
	Return $SUCCESS
EndFunc


;~ End of the recording: success, unless the chosen completion was not reached
Func ActionPlaybackFinish()
	If $action_playback_kill_foes Then
		; Last foes around the end point
		If ActionPlaybackFight() == $FAIL Then Return $FAIL
		If $runtime_status <> 'RUNNING' Then Return $PAUSE
	EndIf
	Switch $action_playback_completion
		Case $ACTION_COMPLETION_MAP
			Local $finalMap = ActionPlaybackFinalMap()
			If GetMapID() <> $finalMap Then
				Error('Playback ended in ' & ActionRecordingMapName(GetMapID()) & ' instead of ' & ActionRecordingMapName($finalMap))
				Return $FAIL
			EndIf
			Return ActionPlaybackComplete('Reached ' & ActionRecordingMapName($finalMap))
		Case $ACTION_COMPLETION_VANQUISH
			If GetMapType() <> $ID_EXPLORABLE Or Not GetIsHardMode() Then
				Error('Playback ended outside of an explorable area in hard mode: nothing was vanquished')
				Return $FAIL
			EndIf
			If Not ActionPlaybackIsVanquished() Then
				Error('The map has not been completely vanquished: ' & GetFoesToKill() & ' foe(s) left')
				Return $FAIL
			EndIf
			Return ActionPlaybackComplete('Map has been fully vanquished')
	EndSwitch
	Return ActionPlaybackComplete('End of the recording')
EndFunc


;~ Text of an event in the console: every replayed event has one
Func ActionPlaybackEventText($event)
	Switch $event['type']
		Case 'pos'
			Return 'Walk to (' & $event['x'] & ', ' & $event['y'] & ')'
		Case 'attack'
			Return 'Attack ' & ActionRecordingTargetText($event)
		Case 'call_target'
			Return 'Call target ' & ActionRecordingTargetText($event)
		Case 'cancel'
			Return 'Cancel action'
		Case 'follow'
			Return 'Follow ' & ActionRecordingTargetText($event)
		Case 'item_equip'
			Return 'Equip item ' & ActionValue($event, 'item_model', '?')
		Case 'hero_behavior'
			Return 'Hero ' & $event['hero'] & ' behaviour ' & $event['behavior']
		Case 'hero_lock_target'
			Return 'Hero ' & $event['hero'] & ' locks target ' & ActionRecordingTargetText($event)
		Case 'hero_skill_toggle'
			Return 'Hero ' & $event['hero'] & ' toggles skill ' & $event['slot']
		Case 'chat'
			If $event['channel'] <> '/' Then Return 'Chat message, not repeated'
		Case 'stop'
			Return 'End of the recording'
	EndSwitch
	Local $text = ActionRecordingEventText($event)
	Return $text == '' ? StringReplace($event['type'], '_', ' ') : $text
EndFunc


;~ Replay one event
Func ActionPlaybackEvent($event, $index)
	Local $agent
	Switch $event['type']
		Case 'pos'
			ActionPlaybackWalk($event['x'], $event['y'], ActionPlaybackNextIsPath($index) ? $ACTION_PLAYBACK_PATH_PRECISION : $ACTION_PLAYBACK_STOP_PRECISION, $event['map'])
		Case 'map'
			ActionPlaybackStartTalk(Null)
			ActionPlaybackForgetChest()
			Return ActionPlaybackWaitMap($event)
		Case 'skill'
			ActionPlaybackSkill($event)
		Case 'hero_skill'
			$agent = ActionPlaybackFindAgent($event)
			If $event['hero'] > 0 And $event['hero'] <= GetHeroCount() And $event['slot'] > 0 Then UseHeroSkill($event['hero'], $event['slot'], $agent)
		Case 'attack'
			$agent = ActionPlaybackFindAgent($event)
			If $agent == Null Then Return ActionPlaybackMissing($event, 'foe')
			Attack($agent, ActionValue($event, 'call', 0) <> 0)
		Case 'call_target'
			$agent = ActionPlaybackFindAgent($event)
			If $agent == Null Then Return ActionPlaybackMissing($event, 'target')
			CallTarget($agent)
		Case 'cancel'
			CancelAction()
		Case 'npc'
			ActionPlaybackTalk($event)
		Case 'follow'
			$agent = ActionPlaybackFindAgent($event)
			If $agent == Null Then Return ActionPlaybackMissing($event, 'player')
			GoPlayer($agent)
		Case 'signpost'
			ActionPlaybackStartTalk(Null)
			ActionPlaybackSignpost($event)
		Case 'pickup'
			ActionPlaybackPickUp($event)
		Case 'open_chest'
			ActionPlaybackOpenChest($event)
		Case 'dialog'
			ActionPlaybackDialog($event, $index)
		Case 'travel'
			ActionPlaybackTravel($event)
		Case 'enter_mission'
			ActionPlaybackLeaveMap('Entering the mission', EnterChallenge)
		Case 'enter_foreign_mission'
			ActionPlaybackLeaveMap('Entering the mission', EnterChallengeForeign)
		Case 'return_outpost'
			If GetMapType() <> $ID_OUTPOST Then ActionPlaybackLeaveMap('Returning to the outpost', ReturnToOutpost)
		Case 'leave_party'
			LeaveParty()
		Case 'weapon_set'
			SendPacket(0x8, $HEADER_SWITCH_SET, $event['set'])
			RandomSleep(150)
		Case 'difficulty'
			SwitchMode($event['mode'])
		Case 'hero_add'
			AddHero($event['hero_id'])
		Case 'hero_kick'
			KickHero($event['hero_id'])
		Case 'henchman_add', 'henchman_kick'
			ActionPlaybackHenchman($event)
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


;~ New conversation with the NPC of an event, Null for none
Func ActionPlaybackStartTalk($event)
	Local $noDialogs[0]
	$action_playback_talk = $event
	$action_playback_talk_missing = False
	$action_playback_talk_dialogs = $noDialogs
EndFunc


;~ Talk to a NPC. When it is not there, wait for it 2 times 30 seconds before going on without it
Func ActionPlaybackTalk($event)
	ActionPlaybackStartTalk($event)
	Local $agent = ActionPlaybackWaitForAgent($event, 'NPC')
	If $agent == Null And ($runtime_status <> 'RUNNING' Or IsPlayerDead()) Then Return
	If $agent == Null Then
		$action_playback_talk_missing = True
		ActionPlaybackMissing($event, 'NPC')
		Return
	EndIf
	GoToNPC($agent)
EndFunc


;~ Agent of an event. When it is not there, wait for it 2 times 30 seconds; Null when it never shows up
Func ActionPlaybackWaitForAgent($event, $what)
	Local $kind = ActionValue($event, 'target_kind', 'none')
	; An agent the recorder could not identify can never be found
	If $kind == 'none' Or $kind == 'gone' Then Return Null
	For $retry = 1 To $ACTION_PLAYBACK_RETRIES
		If ActionPlaybackIsAgentThere($event) Then ExitLoop
		Warn($what & ' ' & ActionValue($event, $kind == 'gadget' ? 'target_gadget' : 'target_model', '') & ' not found, waiting 30 seconds (' & $retry & '/' & $ACTION_PLAYBACK_RETRIES & ')')
		If ActionPlaybackWaitUntil($ACTION_PLAYBACK_RETRY_WAIT_MS, ActionPlaybackIsAgentThere, $event) Then ExitLoop
		If $runtime_status <> 'RUNNING' Or IsPlayerDead() Then Return Null
	Next
	Return ActionPlaybackFindAgent($event)
EndFunc


;~ Send a dialog. When it had no effect, wait 30 seconds, talk to the NPC again and repeat the dialogs of the
;~ conversation, up to 2 times before going on.
;~ Failures that can be seen: NPC gone or out of reach, quest not taken, reward not taken, map not changed when the
;~ recording changes map right after the dialog. Any other dialog is taken as done once sent.
Func ActionPlaybackDialog($event, $index)
	If $action_playback_talk_missing Then
		Warn('Dialog ' & $event['hex'] & ' skipped, its NPC was not found')
		Return
	EndIf
	Local $dialogID = $event['id']
	; No NPC talk was replayed before: nobody to talk to again
	If $action_playback_talk == Null Then
		Dialog($dialogID)
		RandomSleep(400)
		Return
	EndIf
	Local $count = UBound($action_playback_talk_dialogs)
	ReDim $action_playback_talk_dialogs[$count + 1]
	$action_playback_talk_dialogs[$count] = $dialogID

	; What the dialog should do
	Local $expected[]
	$expected['sent'] = False
	$expected['map'] = GetMapID()
	$expected['quest'] = 0
	$expected['quest_taken'] = False
	; Quest dialogs are 0x008QQQ01 to take quest QQQ and 0x008QQQ07 for its reward
	Local $action = BitAND($dialogID, 0xFF)
	If $dialogID >= 0x800000 And $dialogID <= 0xFFFFFF And ($action == 0x01 Or $action == 0x07) Then
		$expected['quest'] = BitAND(BitShift($dialogID, 8), 0x7FFF)
		$expected['quest_taken'] = $action == 0x01
	EndIf
	Local $mapDelay = ActionPlaybackMapDelay($event, $index)
	$expected['map_change'] = $mapDelay >= 0
	Local $checkTime = _Min(_Max($ACTION_PLAYBACK_DIALOG_CHECK_MS, $mapDelay), $ACTION_PLAYBACK_MAX_WAIT_MS)

	For $retry = 0 To $ACTION_PLAYBACK_RETRIES
		If $retry > 0 Then
			Warn('Dialog ' & $event['hex'] & ' did not work, talking to the NPC again in 30 seconds (' & $retry & '/' & $ACTION_PLAYBACK_RETRIES & ')')
			; The effect can still show up late
			If ActionPlaybackWaitUntil($ACTION_PLAYBACK_RETRY_WAIT_MS, ActionPlaybackIsDialogDone, $expected) Then Return
			If $runtime_status <> 'RUNNING' Or IsPlayerDead() Then Return
			Local $agent = ActionPlaybackFindAgent($action_playback_talk)
			If $agent <> Null Then GoToNPC($agent)
		EndIf
		If ActionPlaybackIsTalkInRange() Then
			; The first time, the previous dialogs of the conversation were just sent
			For $i = ($retry == 0 ? $count : 0) To $count
				If $retry > 0 Then Info('Dialog 0x' & Hex($action_playback_talk_dialogs[$i], 8))
				Dialog($action_playback_talk_dialogs[$i])
				RandomSleep($i < $count ? 1000 : 400)
			Next
			$expected['sent'] = True
			If ActionPlaybackWaitUntil($checkTime, ActionPlaybackIsDialogDone, $expected) Then Return
		EndIf
		If $runtime_status <> 'RUNNING' Or IsPlayerDead() Then Return
	Next
	Warn('Dialog ' & $event['hex'] & ' did not work after ' & $ACTION_PLAYBACK_RETRIES & ' retries, going on')
EndFunc


;~ Recorded time between a dialog and the map change that directly follows it, -1 when something else comes next
Func ActionPlaybackMapDelay($event, $index)
	For $i = $index + 1 To UBound($action_playback_events) - 1
		Local $next = $action_playback_events[$i]
		If StringInStr($ACTION_PLAYBACK_INFO_EVENTS, '|' & $next['type'] & '|') Then ContinueLoop
		; Same map loaded again: the change could not be seen
		If $next['type'] <> 'map' Or $next['map'] == $event['map'] Then Return -1
		Return $next['t'] - $event['t']
	Next
	Return -1
EndFunc


;~ True once a dialog had its expected effect
Func ActionPlaybackIsDialogDone($expected)
	If GetMapID() <> $expected['map'] Then Return True
	If Not $expected['sent'] Or $expected['map_change'] Then Return False
	If $expected['quest'] == 0 Then Return True
	Return (GetQuestByID($expected['quest']) <> Null) == $expected['quest_taken']
EndFunc


;~ True if the NPC of the conversation is there and close enough to talk
Func ActionPlaybackIsTalkInRange()
	Local $agent = ActionPlaybackFindAgent($action_playback_talk)
	If $agent == Null Then Return False
	Return GetDistance(GetMyAgent(), $agent) <= $ACTION_PLAYBACK_DIALOG_RANGE
EndFunc


Func ActionPlaybackIsAgentThere($event)
	Return ActionPlaybackFindAgent($event) <> Null
EndFunc


;~ Wait until a condition is true, at most for the given time; foes that show up meanwhile are fought when killing foes
;~ Returns whether the condition is true; stops early when the bot is paused or the player dies ($evenDead: goes on when dead)
Func ActionPlaybackWaitUntil($duration, $condition, $argument, $evenDead = False)
	Local $timer = TimerInit()
	While True
		If $condition($argument) Then Return True
		If $runtime_status <> 'RUNNING' Or (IsPlayerDead() And Not $evenDead) Then Return False
		If TimerDiff($timer) >= $duration Then Return False
		If $action_playback_kill_foes Then ActionPlaybackFight()
		Sleep(500)
	WEnd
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
	If GetMapID() <> $mapID Then
		Info('Skipped: this point is in ' & ActionRecordingMapName($mapID) & ', now in ' & ActionRecordingMapName(GetMapID()))
		Return
	EndIf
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
			Warn('Could not reach (' & $x & ', ' & $y & '), going on')
			Return
		EndIf
		Sleep(50)
		MaintainOptionalBoosts()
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
	; When killing foes, explorable areas are started like the vanquish bots do (both follow the run options)
	If $action_playback_kill_foes And GetMapType() == $ID_EXPLORABLE Then
		If GetIsHardMode() Then UseConset()
		UseSummoningStone()
	EndIf
	Return $SUCCESS
EndFunc


;~ Skill of the player: by its recorded slot, or found on the bar by skill ID when the bar is not the recorded one
Func ActionPlaybackSkill($event)
	Local $skillID = $event['skill']
	Local $slot = ActionValue($event, 'slot', 0)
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


;~ Item on the ground near the recorded place: closest item of the same model, Null when none
Func ActionPlaybackFindItem($event)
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
	Return $bestItem
EndFunc


Func ActionPlaybackIsItemThere($event)
	Return ActionPlaybackFindItem($event) <> Null
EndFunc


Func ActionPlaybackIsAgentGone($agentID)
	Return Not GetAgentExists($agentID)
EndFunc


;~ Pick up an item. When it is not there or stays on the ground, try again 2 times, 30 seconds apart
Func ActionPlaybackPickUp($event)
	Local $model = ActionValue($event, 'target_item_model', 0)
	For $retry = 0 To $ACTION_PLAYBACK_RETRIES
		Local $item = ActionPlaybackFindItem($event)
		Local $next = 'trying again in 30 seconds (' & ($retry + 1) & '/' & $ACTION_PLAYBACK_RETRIES & ')'
		If $item == Null Then
			; When killing foes, the loot is usually picked up already after the fight: nothing to wait for
			If $action_playback_kill_foes Then
				Info('Item ' & $model & ' already picked up or gone')
				Return
			EndIf
			If $retry < $ACTION_PLAYBACK_RETRIES Then
				Warn('Item ' & $model & ' not found, ' & $next)
				ActionPlaybackWaitUntil($ACTION_PLAYBACK_RETRY_WAIT_MS, ActionPlaybackIsItemThere, $event)
			EndIf
		Else
			Local $agentID = DllStructGetData($item, 'AgentID')
			PickUpItem($item)
			If ActionPlaybackWaitUntil($ACTION_PLAYBACK_PICKUP_CHECK_MS, ActionPlaybackIsAgentGone, $agentID) Then Return
			If $runtime_status <> 'RUNNING' Or IsPlayerDead() Then Return
			If CountSlots() == 0 Then
				Warn('Item ' & $model & ' could not be picked up, the inventory is full: skipped')
				Return
			EndIf
			If $retry < $ACTION_PLAYBACK_RETRIES Then
				Warn('Item ' & $model & ' could not be picked up, ' & $next)
				If ActionPlaybackWaitUntil($ACTION_PLAYBACK_RETRY_WAIT_MS, ActionPlaybackIsAgentGone, $agentID) Then Return
			EndIf
		EndIf
		If $runtime_status <> 'RUNNING' Or IsPlayerDead() Then Return
	Next
	If $item == Null Then
		ActionPlaybackMissing($event, 'item')
	Else
		Warn('Item ' & $model & ' could not be picked up after ' & $ACTION_PLAYBACK_RETRIES & ' retries, going on')
	EndIf
EndFunc


Func ActionPlaybackForgetChest()
	$action_playback_chest = Null
	$action_playback_chest_missing = False
	$action_playback_opened_chest = 0
EndFunc


;~ Go to a signpost or a chest. When it is not there, wait for it 2 times 30 seconds before going on without it
Func ActionPlaybackSignpost($event)
	$action_playback_chest = $event
	$action_playback_chest_missing = False
	Local $agent = ActionPlaybackWaitForAgent($event, 'Chest or signpost')
	If $agent == Null Then
		If $runtime_status <> 'RUNNING' Or IsPlayerDead() Then Return
		$action_playback_chest_missing = True
		ActionPlaybackMissing($event, 'chest or signpost')
		Return
	EndIf
	GoToSignpost($agent)
EndFunc


;~ Open the chest walked to. When nothing came out of it, go to it and open it again, 2 times, 30 seconds apart.
;~ A chest is taken as open once a lockpick is used or an item drops next to it.
Func ActionPlaybackOpenChest($event)
	If $action_playback_chest_missing Then
		Warn('Chest not opened, it was not found')
		Return
	EndIf
	Local $value = ActionValue($event, 'value', 2)
	Local $chest = $action_playback_chest == Null ? Null : ActionPlaybackFindAgent($action_playback_chest)
	Local $chestID = $chest == Null ? 0 : DllStructGetData($chest, 'ID')
	; Recorded twice on the same chest
	If $chestID <> 0 And $chestID == $action_playback_opened_chest Then
		Info('Chest already opened')
		Return
	EndIf

	Local $center = $chest == Null ? GetMyAgent() : $chest
	Local $before[]
	$before['x'] = DllStructGetData($center, 'X')
	$before['y'] = DllStructGetData($center, 'Y')
	$before['lockpicks'] = GetInventoryItemCount($ID_LOCKPICK)
	$before['items'] = ActionPlaybackItemsAround($before['x'], $before['y'])
	; Chests of explorable areas need a lockpick (value 2) or their key: without lockpick, waiting does not help
	Local $noLockpick = $chest <> Null And $value == 2 And $before['lockpicks'] == 0 And $MAP_CHESTS_IDS[DllStructGetData($chest, 'GadgetID')] <> Null

	For $retry = 0 To $ACTION_PLAYBACK_RETRIES
		If $retry > 0 Then
			Warn('The chest did not open, trying again in 30 seconds (' & $retry & '/' & $ACTION_PLAYBACK_RETRIES & ')')
			If ActionPlaybackWaitUntil($ACTION_PLAYBACK_RETRY_WAIT_MS, ActionPlaybackIsChestOpened, $before) Then ExitLoop
			If $runtime_status <> 'RUNNING' Or IsPlayerDead() Then Return
			If $action_playback_chest <> Null Then $chest = ActionPlaybackFindAgent($action_playback_chest)
			If $chest <> Null Then GoToSignpost($chest)
		EndIf
		SendPacket(0x8, $HEADER_OPEN_CHEST, $value)
		RandomSleep(500)
		If ActionPlaybackWaitUntil($ACTION_PLAYBACK_CHEST_CHECK_MS, ActionPlaybackIsChestOpened, $before) Then ExitLoop
		If $runtime_status <> 'RUNNING' Or IsPlayerDead() Then Return
		If $noLockpick Then
			Warn('The chest did not open and there is no lockpick left: skipped')
			Return
		EndIf
		If $retry == $ACTION_PLAYBACK_RETRIES Then
			Warn('The chest did not open after ' & $ACTION_PLAYBACK_RETRIES & ' retries, going on')
			Return
		EndIf
	Next
	$action_playback_opened_chest = $chestID
EndFunc


;~ IDs of the items on the ground next to a chest: |id|id|
Func ActionPlaybackItemsAround($x, $y)
	Local $items = '|'
	For $agent In GetAgentArray($ID_AGENT_TYPE_ITEM)
		If DllStructGetData($agent, 'Type') <> $ID_AGENT_TYPE_ITEM Then ContinueLoop
		If GetDistanceToPoint($agent, $x, $y) <= $ACTION_PLAYBACK_CHEST_DROP_RANGE Then $items &= DllStructGetData($agent, 'ID') & '|'
	Next
	Return $items
EndFunc


;~ True once a lockpick was used or an item that was not there before lies next to the chest
Func ActionPlaybackIsChestOpened($before)
	For $id In StringSplit(ActionPlaybackItemsAround($before['x'], $before['y']), '|', 2)
		If $id <> '' And Not StringInStr($before['items'], '|' & $id & '|') Then Return True
	Next
	Return GetInventoryItemCount($ID_LOCKPICK) < $before['lockpicks']
EndFunc


;~ Travel: same map means a district change, otherwise the district chosen in the options is used
;~ A failed travel is tried again 2 times, 30 seconds apart. A district change is not checked.
Func ActionPlaybackTravel($event)
	Local $mapID = $event['to_map']
	If GetMapID() == $mapID Then
		MoveMap($mapID, $event['region'], 0, $event['language'])
		WaitMapLoading($mapID, 30000)
		Return
	EndIf
	For $retry = 0 To $ACTION_PLAYBACK_RETRIES
		If $retry > 0 Then
			Warn('Travel to ' & ActionRecordingMapName($mapID) & ' failed, trying again in 30 seconds (' & $retry & '/' & $ACTION_PLAYBACK_RETRIES & ')')
			If ActionPlaybackWaitUntil($ACTION_PLAYBACK_RETRY_WAIT_MS, ActionPlaybackIsInMap, $mapID, True) Then Return
			If $runtime_status <> 'RUNNING' Then Return
		EndIf
		If TravelToOutpost($mapID, $district_name) <> $FAIL Then Return
		If $runtime_status <> 'RUNNING' Then Return
	Next
	Warn('Travel to ' & ActionRecordingMapName($mapID) & ' failed after ' & $ACTION_PLAYBACK_RETRIES & ' retries, going on')
EndFunc


Func ActionPlaybackIsInMap($mapID)
	Return GetMapID() == $mapID
EndFunc


;~ Enter a mission or return to the outpost. When the map does not change, try again 2 times, 30 seconds apart
Func ActionPlaybackLeaveMap($what, $action)
	; The type too: a mission has the same map ID as its outpost
	Local $from[2] = [GetMapID(), GetMapType()]
	For $retry = 0 To $ACTION_PLAYBACK_RETRIES
		If $retry > 0 Then
			Warn($what & ' failed, trying again in 30 seconds (' & $retry & '/' & $ACTION_PLAYBACK_RETRIES & ')')
			If ActionPlaybackWaitUntil($ACTION_PLAYBACK_RETRY_WAIT_MS, ActionPlaybackHasLeftMap, $from, True) Then Return
			If $runtime_status <> 'RUNNING' Then Return
		EndIf
		$action()
		; The party of a resigned run is dead: go on waiting
		If ActionPlaybackWaitUntil($ACTION_PLAYBACK_TRAVEL_CHECK_MS, ActionPlaybackHasLeftMap, $from, True) Then Return
		If $runtime_status <> 'RUNNING' Then Return
	Next
	Warn($what & ' failed after ' & $ACTION_PLAYBACK_RETRIES & ' retries, going on')
EndFunc


Func ActionPlaybackHasLeftMap($from)
	Return GetMapID() <> $from[0] Or GetMapType() <> $from[1]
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
	Warn('Playback: ' & $what & ' ' & ActionValue($event, 'target_model', ActionValue($event, 'target_item_model', ActionValue($event, 'target_gadget', ''))) & ' not found near (' _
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

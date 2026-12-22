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
; Written campaign steps: JSON files of src/campaign that say what to do (go there, talk to, leave to...) instead of being
; a recording of Action Recorder. The ways are searched on the walkable area of the map and foes on the way are fought,
; with the engine of the Auto bots (AutoSweep.au3). The format is described in src/campaign/README.md.
;
; - A step starts in its outpost ('start'). When an action fails or the party is sent back to town, the step starts over.
; - Arriving in another outpost is remembered: the step then goes on from there instead of from its start.
#CE ===========================================================================

#include-once
#RequireAdmin
#NoTrayIcon

#include '../../lib/GWA2.au3'
#include '../../lib/GWA2_ID.au3'
#include '../../lib/GWA2_ID_Maps.au3'
#include '../../lib/GWA2_ID_Skills.au3'
#include '../../lib/JSON.au3'
#include '../../lib/Utils.au3'
#include '../../lib/Utils-Agents.au3'
#include '../../lib/Utils-Party.au3'
#include '../../lib/Utils-Pathing.au3'
#include '../../lib/Utils-DialogCapture.au3'
#include '../../lib/Utils-Storage.au3'
#include '../auto/AutoSweep.au3'
#include '../titles/TitleTour.au3'
#include 'ActionRecorder.au3'
#include 'CampaignRecorder.au3'

Opt('MustDeclareVars', True)

Global Const $CAMPAIGN_STORY_FORMAT = 'BotsHub campaign step'
Global Const $CAMPAIGN_STORY_VERSION = 1
; Times a step is started before it is given up
Global Const $CAMPAIGN_STORY_ATTEMPTS = 3
; Failed walks to a point before it is left out: doors take time to open
Global Const $CAMPAIGN_STORY_WALK_FAILURES = 6
Global Const $CAMPAIGN_STORY_WALK_TIMEOUT_MS = 20 * 60 * 1000
; NPCs, objects and items are looked for this far from where they should be
Global Const $CAMPAIGN_STORY_FIND_RANGE = 1200
Global Const $CAMPAIGN_STORY_FIND_MS = 20000
Global Const $CAMPAIGN_STORY_TALKS = 3
; Farthest a map exit can be from the point given for it
Global Const $CAMPAIGN_STORY_EXIT_RANGE = 2500
; Time given to the player to equip a skill by hand
Global Const $CAMPAIGN_STORY_SKILL_WAIT_MS = 5 * 60 * 1000
Global Const $CAMPAIGN_STORY_ACTION_NAMES = '|route|run|exit|wait_map|travel|talk|use|loot|drop|wait|hold|flag|unflag|follow|skill|bear|blast|golem_bomb|keg_boss|'

; Actions of the step being played
Global $campaign_story_actions[0]
; Map the current action is played in
Global $campaign_story_map = 0
Global $campaign_story_cinematic_timer = 0
; Talks that worked since the hub was started
Global $campaign_story_talked[]
; A dialog the quest cannot go on without did not work: no use starting the step over
Global $campaign_story_cancelled = False
; The step goes on from an outpost reached the last time it was played
Global $campaign_story_resumed = False
; Take overs when the current action started, dialogs the user chose since the last talk, and messages read for that
Global $campaign_story_take_overs = 0
Global $campaign_story_hand_dialogs[]
Global $campaign_story_hand_read = 0
; Wipes in the map (counted by the Auto bots engine) the last time the player was seen alive there
Global $campaign_story_wipes = 0


#Region Step
;~ True for a file of written steps, False for a recording
Func CampaignStoryIsStep($filePath)
	Local $file = FileOpen($filePath, $FO_READ + $FO_UTF8)
	If $file == -1 Then Return False
	Local $text = FileRead($file, 300)
	FileClose($file)
	Return StringInStr($text, '"' & $CAMPAIGN_STORY_FORMAT & '"') > 0
EndFunc


;~ Read and check a step file. Null, with the reason in the console, when it cannot be played
Func CampaignStoryLoad($filePath)
	Local $file = FileOpen($filePath, $FO_READ + $FO_UTF8)
	If $file == -1 Then
		Error('Cannot open ' & $filePath)
		Return Null
	EndIf
	Local $step = _JSON_Parse(FileRead($file))
	Local $failed = @error
	FileClose($file)
	Local $problem = ''
	If $failed Or Not IsMap($step) Then
		$problem = 'it is not valid JSON'
	ElseIf ActionValue($step, 'version', 0) > $CAMPAIGN_STORY_VERSION Then
		$problem = 'it was made for a newer version of BotsHub'
	ElseIf Number(ActionValue($step, 'start', 0)) <= 0 Then
		$problem = 'it has no start outpost'
	ElseIf Not IsArray(ActionValue($step, 'actions', Null)) Then
		$problem = 'it has no actions'
	Else
		Local $actions = $step['actions']
		If UBound($actions) == 0 Then $problem = 'it has no actions'
		For $i = 0 To UBound($actions) - 1
			$problem = CampaignStoryActionProblem($actions[$i])
			If $problem == '' Then ContinueLoop
			$problem = 'action ' & ($i + 1) & ' ' & $problem
			ExitLoop
		Next
	EndIf
	If $problem <> '' Then
		Error('Cannot play ' & $filePath & ': ' & $problem)
		Return Null
	EndIf
	Return $step
EndFunc


;~ What is wrong with an action, '' when nothing is
Func CampaignStoryActionProblem($action)
	If Not IsMap($action) Then Return 'is not an object'
	Local $do = ActionValue($action, 'do', '')
	If $do == '' Or Not StringInStr($CAMPAIGN_STORY_ACTION_NAMES, '|' & $do & '|') Then Return 'is unknown: ' & $do
	Local $needs = ''
	Switch $do
		Case 'route', 'run'
			$needs = 'points'
		Case 'exit'
			$needs = 'at,map'
		Case 'wait_map', 'travel'
			$needs = 'map'
		Case 'use', 'hold', 'flag', 'bear'
			$needs = 'at'
		Case 'loot'
			$needs = 'model'
		Case 'follow'
			$needs = 'model,until'
		Case 'wait'
			$needs = 'seconds'
		Case 'skill'
			$needs = 'skills'
		Case 'blast'
			$needs = 'keeper,at,past'
		Case 'golem_bomb'
			$needs = 'golem,item,charger'
		Case 'keg_boss'
			$needs = 'boss,keeper'
		Case 'talk'
			If Not MapExists($action, 'at') And Not MapExists($action, 'model') Then Return '(talk) needs "at" or "model"'
	EndSwitch
	If $needs == '' Then Return ''
	Local $keys = StringSplit($needs, ',', $STR_NOCOUNT)
	For $key In $keys
		If Not MapExists($action, $key) Then Return '(' & $do & ') has no "' & $key & '"'
	Next
	Return ''
EndFunc


;~ Play a step file, starting it over when it fails
Func CampaignStoryPlayFile($filePath, $campaign)
	Local $step = CampaignStoryLoad($filePath)
	If $step == Null Then Return $PAUSE
	$campaign_story_actions = $step['actions']
	If ActionValue($step, 'note', '') <> '' Then Notice($step['note'])

	; Stops walks and fights when the map changes, and skips cinematics
	$auto_sweep_goal = CampaignStoryHasLeft
	$auto_sweep_fight_goal = CampaignStoryHasLeft
	; Without it dialogs are still sent, but a wrong one cannot be replaced
	Local $ownCapture = Not $dialog_capture_active And DialogCaptureStart()
	If Not $dialog_capture_active Then Warn('The dialogs offered by the NPCs cannot be read: ' & $dialog_capture_error)
	$campaign_story_cancelled = False
	$campaign_story_hand_read = $dialog_capture_active ? DialogCaptureCount() : 0
	CampaignStoryForgetHandDialogs()
	Local $result = $FAIL
	For $attempt = 1 To $CAMPAIGN_STORY_ATTEMPTS
		If $attempt > 1 Then Warn('Starting the step over (' & $attempt & '/' & $CAMPAIGN_STORY_ATTEMPTS & ')')
		$result = CampaignStoryPlay($step, $filePath, $campaign, $attempt)
		If $runtime_status <> 'RUNNING' Then $result = $PAUSE
		If $result <> $FAIL Or $campaign_story_cancelled Then ExitLoop
		If CampaignStoryIsExplorable() Then CancelAll()
		If CampaignStoryIsExplorable() Then CancelAllHeroes()
	Next
	$auto_sweep_goal = Null
	$auto_sweep_fight_goal = Null
	CampaignRecorderStop($filePath, $result == $SUCCESS)
	If $ownCapture Then DialogCaptureStop()
	; Stops the bot even with loop runs: the next run would stop at the same place
	If $campaign_story_cancelled And $runtime_status == 'RUNNING' Then $runtime_status = 'WILL_PAUSE'
	If $result == $SUCCESS Then CampaignSetProgress($campaign, 'checkpoint', '')
	Return $result
EndFunc


;~ One try of a step
Func CampaignStoryPlay($step, $filePath, $campaign, $attempt)
	Local $index = CampaignStoryBegin($step, $filePath, $campaign)
	If $index < 0 Then Return $FAIL
	Local $count = UBound($campaign_story_actions)
	If CampaignSetting($campaign, 'record', '0') == '1' Then CampaignStoryRecord($filePath, $attempt, $index)
	While $index < $count
		If $runtime_status <> 'RUNNING' Then Return $PAUSE
		$campaign_story_take_overs = $take_over_count
		If Not CampaignStoryEnterMap() Then Return $FAIL
		CampaignRecorderMark($index)
		Local $action = $campaign_story_actions[$index]
		Local $map = $campaign_story_map
		Info('Action ' & ($index + 1) & '/' & $count & ': ' & CampaignStoryActionText($action))
		Local $result = CampaignStoryAction($action, $index)
		If $runtime_status <> 'RUNNING' Then Return $PAUSE
		CampaignStoryWaitLoaded()

		; Sent to another map: fine when the step goes there next, the actions left in the map before are over
		If Not CampaignStoryIsIn($map) And Not CampaignStoryIsIn(ActionValue($action, 'map', 0)) Then
			; Missions lead to the same town when they are done and when the party wipes: a wipe right before leaving tells
			If $auto_sweep_wipes > $campaign_story_wipes Then
				Error('The party wiped and was sent back to ' & PathingMapName(GetMapID()))
				Return $FAIL
			EndIf
			Local $arrival = CampaignStoryNextArrival($index)
			If $arrival == -1 Then
				Error('Sent back to ' & PathingMapName(GetMapID()))
				Return $FAIL
			EndIf
			$index = $arrival
			$result = $SUCCESS
		EndIf
		; Not where the bot left things, or out of time: that says nothing about the action
		If $result == $FAIL And CampaignStoryIsIn($map) And Not $campaign_story_cancelled And CampaignStoryTakenOver() Then
			Info('You took over during that action: doing it again')
			ContinueLoop
		EndIf
		If $result == $FAIL Then
			If Not ActionValue($action, 'optional', False) Then
				Error('Action ' & ($index + 1) & ' failed: ' & CampaignStoryActionText($action))
				Return $FAIL
			EndIf
			Info('That action is optional, going on')
		EndIf
		$index += 1
		; The Hall of Monuments cannot be travelled to
		If Not CampaignStoryIsIn($map) And GetMapType() == $ID_OUTPOST And GetMapID() <> $ID_HALL_OF_MONUMENTS And $index < $count Then
			CampaignSetProgress($campaign, 'checkpoint', CampaignProgressKey($filePath) & '|' & $index & '|' & GetMapID() & '|' & $count)
		EndIf
	WEnd
	Return $SUCCESS
EndFunc


;~ Record the step: from its beginning, or again from the action it starts over with
Func CampaignStoryRecord($filePath, $attempt, $index)
	If $attempt == 1 Then
		If $campaign_story_resumed Then
			Warn('This step is not recorded, it does not start from its beginning. To record it, click on it in the list first')
			Return
		EndIf
		Local $special = False
		For $action In $campaign_story_actions
			If StringInStr('|follow|skill|bear|blast|golem_bomb|keg_boss|drop|', '|' & $action['do'] & '|') Then $special = True
		Next
		CampaignRecorderStart($filePath, $special)
	ElseIf $campaign_recorder_active And Not CampaignRecorderRewind($index) Then
		Warn('This step is not recorded any more: it started over from somewhere else')
		CampaignRecorderStop($filePath, False)
	EndIf
EndFunc


;~ Go where the step starts, and return the action to start with: after the last outpost it got to, at the action made for
;~ the map the character is in ('here'), or the first one from the start outpost. -1 when it cannot get there
Func CampaignStoryBegin($step, $filePath, $campaign)
	Local $count = UBound($campaign_story_actions)
	Local $first = 0, $map = Number($step['start'])
	Local $progress = CampaignProgress($campaign)
	Local $checkpoint = StringSplit(MapExists($progress, 'checkpoint') ? $progress['checkpoint'] : '', '|', $STR_NOCOUNT)
	Local $resumed = False
	$campaign_story_resumed = False
	; The number of actions tells whether the file was changed since then
	If UBound($checkpoint) == 4 And $checkpoint[0] = CampaignProgressKey($filePath) And Number($checkpoint[3]) == $count And Number($checkpoint[1]) < $count Then
		$first = Number($checkpoint[1])
		$map = Number($checkpoint[2])
		$resumed = True
	EndIf
	CampaignStoryWaitLoaded()
	If CampaignStoryIsExplorable() And AutoSweepWaitWhileDead() == $SUCCESS Then
		For $i = $first To $count - 1
			Local $action = $campaign_story_actions[$i]
			If CampaignStoryIsIn(ActionValue($action, 'here', 0)) Then
				Info('Already in ' & PathingMapName(GetMapID()) & ', going on from there')
				$campaign_story_resumed = $resumed
				Return $i
			EndIf
		Next
	EndIf
	If $resumed Then Info('Going on from ' & PathingMapName($map))
	If CampaignStoryTravel($map) == $FAIL Then Return -1
	$campaign_story_resumed = $resumed
	Return $first
EndFunc


;~ Text describing an action in the console
Func CampaignStoryActionText($action)
	Local $text = $action['do']
	If ActionValue($action, 'note', '') <> '' Then $text = $action['note']
	If MapExists($action, 'map') Then $text &= ' (' & PathingMapName(CampaignStoryMapToday($action['map'])) & ')'
	Return $text
EndFunc


;~ Next action, from the current one, that leads to the map the character is in now. -1 when there is none
;~ Only the next change of map counts: any later one would skip a part of the step
Func CampaignStoryNextArrival($index)
	For $i = $index To UBound($campaign_story_actions) - 1
		Local $action = $campaign_story_actions[$i]
		If Not MapExists($action, 'map') Then ContinueLoop
		Return CampaignStoryIsIn($action['map']) ? $i : -1
	Next
	Return -1
EndFunc


;~ Play one action
Func CampaignStoryAction($action, $index)
	Switch $action['do']
		Case 'route'
			Return CampaignStoryRoute($action)
		Case 'run'
			Return CampaignStoryRun($action)
		Case 'exit'
			Return CampaignStoryExit($action)
		Case 'wait_map'
			Return CampaignStoryWaitMap($action, $index)
		Case 'travel'
			Return CampaignStoryTravel($action['map'])
		Case 'talk'
			Return CampaignStoryTalk($action)
		Case 'use'
			Return CampaignStoryUse($action)
		Case 'loot'
			Return CampaignStoryLoot($action['model'], ActionValue($action, 'seconds', 10) * 1000)
		Case 'drop'
			DropBundle()
			RandomSleep(1000)
			Return $SUCCESS
		Case 'wait'
			Return CampaignStoryWait($action['seconds'] * 1000)
		Case 'hold'
			Local $at = CampaignStoryPoint($action['at'])
			Return CampaignStoryHold($at[0], $at[1], ActionValue($action, 'radius', $RANGE_SPIRIT), ActionValue($action, 'quiet', 0) * 1000, _
				ActionValue($action, 'seconds', 600) * 1000)
		Case 'flag'
			Return CampaignStoryFlag($action)
		Case 'unflag'
			CancelAll()
			CancelAllHeroes()
			RandomSleep(500)
			Return $SUCCESS
		Case 'follow'
			Return CampaignStoryFollow($action)
		Case 'skill'
			Return CampaignStoryWaitSkill($action['skills'])
		Case 'bear'
			Return CampaignStoryBear($action)
		Case 'blast'
			Return CampaignStoryBlast($action)
		Case 'golem_bomb'
			Return CampaignStoryGolemBomb($action)
		Case 'keg_boss'
			Return CampaignStoryKegBoss($action)
	EndSwitch
	Return $FAIL
EndFunc
#EndRegion Step


#Region Maps
;~ Festivals give some towns another map ID
Func CampaignStoryMapToday($mapID)
	Return TitleTourTownToday($mapID)
EndFunc


Func CampaignStoryIsIn($mapID)
	If $mapID == 0 Then Return False
	Local $current = GetMapID()
	Return $current == $mapID Or $current == CampaignStoryMapToday($mapID)
EndFunc


Func CampaignStoryIsExplorable()
	Return GetMapType() == $ID_EXPLORABLE
EndFunc


;~ True once the character is out of the map of the current action. Called all the time: also skips cinematics
Func CampaignStoryHasLeft()
	CampaignStorySkipCinematic()
	If GetMapID() <> $campaign_story_map Or GetMapType() == $ID_LOADING Then Return True
	If $campaign_story_wipes <> $auto_sweep_wipes And IsPlayerAlive() Then $campaign_story_wipes = $auto_sweep_wipes
	Return False
EndFunc


Func CampaignStoryIsInCinematic()
	If CampaignStoryIsCinematicMap(GetMapID()) Then Return True
	Local $offset[] = [0, 0x18, 0x30, 0x4]
	Local $cinematic = MemoryReadPtr(GetProcessHandle(), $base_address_ptr, $offset)
	Return $cinematic[1] <> 0
EndFunc


;~ True for the maps that only exist to play a cinematic, such as the visions of the Scrying Pool
Func CampaignStoryIsCinematicMap($mapID)
	Return StringLeft(PathingMapName($mapID), 10) == 'Cinematic '
EndFunc


;~ Skip the cinematic being played, if any, asking again every few seconds
Func CampaignStorySkipCinematic()
	If $campaign_story_cinematic_timer <> 0 And TimerDiff($campaign_story_cinematic_timer) < 3000 Then Return
	If GetMapType() == $ID_LOADING Or Not CampaignStoryIsInCinematic() Then Return
	$campaign_story_cinematic_timer = TimerInit()
	Info('Skipping the cinematic')
	; The game ignores it in the first moments of a cinematic
	Sleep(1500)
	SkipCinematic()
EndFunc


;~ Wait for the end of loading screens and cinematics
Func CampaignStoryWaitLoaded($timeout = 90000)
	Local $timer = TimerInit()
	Local $waited = False
	While TimerDiff($timer) < $timeout And $runtime_status == 'RUNNING'
		If GetMapType() <> $ID_LOADING And GetMapID() <> 0 And GetMyID() <> 0 And GetMaxAgents() <> 0 Then
			If Not CampaignStoryIsInCinematic() Then ExitLoop
			CampaignStorySkipCinematic()
		EndIf
		$waited = True
		Sleep(250)
	WEnd
	If $waited Then RandomSleep(2000)
	Return TimerDiff($timer) < $timeout
EndFunc


;~ Get ready to walk in the current map, when it is another one than before
Func CampaignStoryEnterMap()
	If Not CampaignStoryWaitLoaded() Then
		Error('The map does not load')
		Return False
	EndIf
	Local $mapID = GetMapID(), $type = GetMapType()
	If $campaign_story_map == $mapID And $pathing_map_id == $mapID And $pathing_map_type == $type Then Return True
	$campaign_story_map = $mapID
	; Read again even when it is known: exits may have been opened
	If Not CampaignStoryLoadWalkable() Then Return False
	$campaign_story_wipes = 0
	If $type == $ID_EXPLORABLE Then UseSummoningStone()
	Return True
EndFunc


;~ Read the walkable area of the current map and get the engine of the Auto bots ready for it
Func CampaignStoryLoadWalkable()
	If Not PathingLoadMap(True) Then Return False
	PathingUnblockAll()
	$auto_sweep_hunt_foes = False
	$auto_sweep_vanquish = False
	$auto_sweep_cartography = False
	$auto_sweep_name = 'Campaign'
	AutoSweepReset()
	Return True
EndFunc


;~ Travel to an outpost and get the party ready there
Func CampaignStoryTravel($mapID)
	Local $outpost = CampaignStoryMapToday($mapID)
	If Not CampaignStoryIsIn($mapID) Or GetMapType() <> $ID_OUTPOST Then
		If TravelToOutpost($outpost, $district_name) == $FAIL Then
			Error('Could not travel to ' & PathingMapName($outpost) & ': this character has to unlock it first, with the steps before')
			Return $FAIL
		EndIf
	EndIf
	CampaignStoryWaitLoaded()
	If GetIsHardMode() Then
		SwitchMode($ID_NORMAL_MODE)
		RandomSleep(1000)
	EndIf
	If IsTeamAutoSetup() Then EnsureTeamForCurrentMap()
	If GetHeroCount() == 0 Then WarnOnce('There are no heroes in the party: add them, or turn on the automatic team setup in the Team tab')
	Return $SUCCESS
EndFunc


;~ Leave the map through the exit near a point
Func CampaignStoryExit($action)
	If CampaignStoryIsIn($action['map']) Then Return $SUCCESS
	Local $at = CampaignStoryPoint($action['at'])
	Local $exitX = $at[0], $exitY = $at[1]
	; The exit as the game has it, when it is known: only the ground around that one gets walkable
	Local $nearest = $CAMPAIGN_STORY_EXIT_RANGE
	For $i = 0 To UBound($pathing_exits) - 1
		Local $distance = ComputeDistance($at[0], $at[1], $pathing_exits[$i][0], $pathing_exits[$i][1])
		If $distance >= $nearest Then ContinueLoop
		$nearest = $distance
		$exitX = $pathing_exits[$i][0]
		$exitY = $pathing_exits[$i][1]
	Next
	Local $left = TitleTourWalkOut($exitX, $exitY, $campaign_story_map, GetMapType())
	If Not $left And Not CampaignStoryHasLeft() Then Return $FAIL
	; The map ID changes a moment after the loading screen
	Local $timer = TimerInit()
	While TimerDiff($timer) < 30000 And $runtime_status == 'RUNNING'
		CampaignStoryWaitLoaded()
		If CampaignStoryIsIn($action['map']) Then Return $SUCCESS
		Sleep(500)
	WEnd
	Return $FAIL
EndFunc


;~ Wait until the character is in a map. Talks again to the NPC of the action before when nothing happens
Func CampaignStoryWaitMap($action, $index)
	Local $timer = TimerInit(), $talkTimer = TimerInit()
	Local $talks = 1
	Local $timeout = ActionValue($action, 'seconds', 120) * 1000
	Local $talk = $index > 0 ? $campaign_story_actions[$index - 1] : Null
	If $talk <> Null And $talk['do'] <> 'talk' Then $talk = Null
	Local $triedQuest = False
	While $runtime_status == 'RUNNING' And TimerDiff($timer) < $timeout
		If CampaignStoryIsIn($action['map']) Then Return $SUCCESS
		If CampaignStoryHasLeft() Then
			CampaignStoryWaitLoaded()
			Return CampaignStoryIsIn($action['map']) ? $SUCCESS : $FAIL
		EndIf
		If AutoSweepWaitWhileDead() == $FAIL Then Return $FAIL
		If $talk <> Null And TimerDiff($talkTimer) > 25000 Then
			If $talks < $CAMPAIGN_STORY_TALKS Then
				Info('Nothing happened, talking again')
				CampaignRecorderTalkFailed()
				CampaignStoryTalk($talk)
				If $campaign_story_cancelled Then Return $FAIL
				$talks += 1
			ElseIf Not $triedQuest Then
				If CampaignStoryTakenOver() Then Return $FAIL
				$triedQuest = True
				CampaignRecorderTalkFailed()
				CampaignStoryTalkQuest($talk)
			Else
				Return CampaignStoryCancel($talk)
			EndIf
			$talkTimer = TimerInit()
			ContinueLoop
		EndIf
		If AutoSweepFoesInFightRange() > 0 Then AutoSweepFight()
		Sleep(500)
	WEnd
	Return $FAIL
EndFunc
#EndRegion Maps


#Region Walking
;~ A point of a step file: [x, y]
Func CampaignStoryPoint($at)
	Local $point[2] = [Number($at[0]), Number($at[1])]
	Return $point
EndFunc


;~ Points of a step file as [x, y] rows, however the JSON reader stores nested lists
Func CampaignStoryPoints($list)
	Local $points[UBound($list)][2]
	For $i = 0 To UBound($list) - 1
		If UBound($list, 0) == 2 Then
			$points[$i][0] = Number($list[$i][0])
			$points[$i][1] = Number($list[$i][1])
		Else
			Local $at = $list[$i]
			$points[$i][0] = Number($at[0])
			$points[$i][1] = Number($at[1])
		EndIf
	Next
	Return $points
EndFunc


Func CampaignStoryDistance($x, $y)
	Return GetDistanceToPoint(GetMyAgent(), $x, $y)
EndFunc


;~ Go to the points one after the other, fighting on the way
Func CampaignStoryRoute($action)
	Local $points = CampaignStoryPoints($action['points'])
	Local $loot = ActionValue($action, 'loot', 0)
	Local $reached = 0
	For $i = 0 To UBound($points) - 1
		Local $result = CampaignStoryGoTo($points[$i][0], $points[$i][1])
		If $runtime_status <> 'RUNNING' Then Return $PAUSE
		If CampaignStoryHasLeft() Then Return $SUCCESS
		If $result == $SUCCESS Then
			$reached += 1
		ElseIf IsPlayerDead() Then
			Return $FAIL
		Else
			Warn('No way to (' & Round($points[$i][0]) & ', ' & Round($points[$i][1]) & '), leaving that point out')
		EndIf
		If MapExists($action, 'clear') Then CampaignStoryHold($points[$i][0], $points[$i][1], $action['clear'], 1000, 5 * 60 * 1000)
		If $loot <> 0 Then CampaignStoryLoot($loot, 0)
	Next
	Return $reached > 0 ? $SUCCESS : $FAIL
EndFunc


;~ Go to a point, fighting on the way (or not: $fight). Successful too when the map changes on the way
Func CampaignStoryGoTo($x, $y, $fight = True, $maxFailures = $CAMPAIGN_STORY_WALK_FAILURES)
	Local $timer = TimerInit()
	Local $failures = 0
	While $runtime_status == 'RUNNING' And TimerDiff($timer) < $CAMPAIGN_STORY_WALK_TIMEOUT_MS
		If CampaignStoryHasLeft() Then Return $SUCCESS
		If AutoSweepWaitWhileDead() == $FAIL Then Return $FAIL
		If CampaignStoryHasLeft() Then Return $SUCCESS
		MaintainOptionalBoosts()
		If $fight And AutoSweepFoesInFightRange() > 0 Then
			If AutoSweepFight() == $FAIL Then Return $FAIL
			ContinueLoop
		EndIf
		Local $result = CampaignStoryWalk($x, $y, $fight)
		If $result == $AUTO_SWEEP_WALK_ARRIVED Then Return $SUCCESS
		If $result <> $AUTO_SWEEP_WALK_STUCK Then ContinueLoop
		$failures += 1
		If $failures >= $maxFailures Then Return $FAIL
	WEnd
	Return $runtime_status == 'RUNNING' ? $FAIL : $PAUSE
EndFunc


;~ One walk towards a point. Returns the results of AutoSweepWalkPath, STUCK also when there is no way
Func CampaignStoryWalk($x, $y, $fight)
	Local $me = GetMyAgent()
	Local $myX = DllStructGetData($me, 'X'), $myY = DllStructGetData($me, 'Y')
	Local $start = AutoSweepAgentCell($me)
	If $start == -1 Then
		TryToGetUnstuck($myX, $myY, 6000)
		Return $AUTO_SWEEP_WALK_STUCK
	EndIf
	PathingSearchFrom($start)
	Local $target = PathingNearestWalkableCell($x, $y)
	; Points next to an exit are out of the walkable cells
	If $target == -1 Then $target = PathingNearestWalkableCell($x, $y, Ceiling(($PATHING_EXIT_RADIUS + 200) / $pathing_cell))
	If $target == -1 Or Not PathingIsReached($target) Then
		; Maybe because of the places blocked after getting stuck, or behind a door about to open
		Local $blocked = PathingUnblockAll()
		If $blocked == 0 And PathingSignature() <> $pathing_signature And Not CampaignStoryHasLeft() Then
			Info('The walkable area of the map changed, reading it again')
			; Wipes in this map still count
			Local $wipes = $auto_sweep_wipes
			CampaignStoryLoadWalkable()
			$auto_sweep_wipes = $wipes
			Return $AUTO_SWEEP_WALK_STUCK
		EndIf
		; The spot itself may be cut off (behind a counter, on a platform): the nearest one with a way to it does
		$target = $blocked == 0 ? CampaignStoryNearestReached($x, $y, $CAMPAIGN_STORY_FIND_RANGE) : -1
		If $target == -1 Then
			CampaignStoryWait(3000)
			Return $AUTO_SWEEP_WALK_STUCK
		EndIf
	EndIf
	Local $path = PathingPathTo($target)
	Local $result = $fight ? AutoSweepWalkPath($path, -1, 0) : CampaignStoryRunPath($path)
	If $result == $AUTO_SWEEP_WALK_STUCK Then AutoSweepBlockAhead()
	Return $result
EndFunc


;~ Cell reached by the last search nearest to a point, -1 when there is none within the range
Func CampaignStoryNearestReached($x, $y, $range)
	Local $nearest = -1, $nearestDistance = $range
	For $i = 0 To $pathing_order_count - 1
		Local $cell = $pathing_order[$i]
		Local $distance = ComputeDistance(PathingCellX($cell), PathingCellY($cell), $x, $y)
		If $distance >= $nearestDistance Then ContinueLoop
		$nearest = $cell
		$nearestDistance = $distance
	Next
	Return $nearest
EndFunc


;~ Go to the points without fighting back
Func CampaignStoryRun($action)
	Local $points = CampaignStoryPoints($action['points'])
	For $i = 0 To UBound($points) - 1
		; Heroes go ahead to the point, out of the way of the player
		If ActionValue($action, 'flag', False) Then CommandAll($points[$i][0], $points[$i][1])
		Local $result = CampaignStoryGoTo($points[$i][0], $points[$i][1], False)
		If $runtime_status <> 'RUNNING' Then Return $PAUSE
		If CampaignStoryHasLeft() Then Return $SUCCESS
		If $result <> $SUCCESS Then Return $FAIL
	Next
	If ActionValue($action, 'flag', False) Then CancelAll()
	Return $SUCCESS
EndFunc


;~ Walk a path without fighting back
Func CampaignStoryRunPath($path)
	For $i = 0 To UBound($path) - 1
		Local $x = $path[$i][0], $y = $path[$i][1], $plane = $path[$i][2]
		Local $me = GetMyAgent()
		Local $lastX = DllStructGetData($me, 'X'), $lastY = DllStructGetData($me, 'Y')
		Local $stuckTimer = TimerInit(), $retries = 0
		AutoSweepMove($x, $y, $plane)
		While GetDistanceToPoint($me, $x, $y) > $AUTO_SWEEP_WAYPOINT_PRECISION
			If $runtime_status <> 'RUNNING' Then Return $AUTO_SWEEP_WALK_STOP
			If CampaignStoryHasLeft() Then Return $AUTO_SWEEP_WALK_GOAL
			If IsPlayerDead() Then Return $AUTO_SWEEP_WALK_FIGHT
			Sleep(100)
			$me = GetMyAgent()
			Local $myX = DllStructGetData($me, 'X'), $myY = DllStructGetData($me, 'Y')
			If ComputeDistance($myX, $myY, $lastX, $lastY) > 50 Then
				$lastX = $myX
				$lastY = $myY
				$stuckTimer = TimerInit()
			ElseIf TimerDiff($stuckTimer) > $AUTO_SWEEP_STUCK_MS Then
				$retries += 1
				If $retries > $AUTO_SWEEP_STUCK_RETRIES Then Return AutoSweepStuckAt($myX, $myY, $x, $y, $plane)
				AutoSweepSidestep($me)
				Sleep(700)
				AutoSweepMove($x, $y, $plane)
				$stuckTimer = TimerInit()
			EndIf
		WEnd
	Next
	Return $AUTO_SWEEP_WALK_ARRIVED
EndFunc


;~ Wait, fighting the foes that come
Func CampaignStoryWait($duration)
	Local $timer = TimerInit()
	While TimerDiff($timer) < $duration
		If $runtime_status <> 'RUNNING' Then Return $PAUSE
		If CampaignStoryHasLeft() Then Return $SUCCESS
		If AutoSweepWaitWhileDead() == $FAIL Then Return $FAIL
		If AutoSweepFoesInFightRange() > 0 Then AutoSweepFight()
		Sleep(250)
	WEnd
	Return $SUCCESS
EndFunc


;~ Stay around a point and kill the foes within a radius of it.
;~ Ends when there were none for the quiet time, when the time is up, or when the map changes. No quiet time: only the last two
Func CampaignStoryHold($x, $y, $radius, $quiet, $duration)
	Local $timer = TimerInit(), $quietTimer = TimerInit()
	While TimerDiff($timer) < $duration
		If $runtime_status <> 'RUNNING' Then Return $PAUSE
		If CampaignStoryHasLeft() Then Return $SUCCESS
		If AutoSweepWaitWhileDead() == $FAIL Then Return $FAIL
		If AutoSweepFoesInFightRange() > 0 Then
			AutoSweepFight()
			$quietTimer = TimerInit()
			ContinueLoop
		EndIf
		Local $foe = GetNearestAgentToCoords($x, $y, $ID_AGENT_TYPE_NPC, AutoSweepFoeFilter)
		If IsDllStruct($foe) And GetDistanceToPoint($foe, $x, $y) < $radius Then
			Local $result = CampaignStoryWalk(DllStructGetData($foe, 'X'), DllStructGetData($foe, 'Y'), True)
			; No way to it: it does not count
			If $result == $AUTO_SWEEP_WALK_STUCK Then AutoSweepIgnoreFoe($foe, 'no way to it')
			If $result <> $AUTO_SWEEP_WALK_STUCK Then $quietTimer = TimerInit()
			ContinueLoop
		EndIf
		If $quiet > 0 And TimerDiff($quietTimer) > $quiet Then Return $SUCCESS
		If CampaignStoryDistance($x, $y) > 700 Then CampaignStoryWalk($x, $y, True)
		Sleep(500)
	WEnd
	If $quiet > 0 Then Warn('There are still foes around, going on')
	Return $SUCCESS
EndFunc


;~ Flag heroes at a point: all of them, or those of the list
Func CampaignStoryFlag($action)
	Local $at = CampaignStoryPoint($action['at'])
	Local $heroes = ActionValue($action, 'heroes', Null)
	If Not IsArray($heroes) Then
		CommandAll($at[0], $at[1])
	Else
		For $hero In $heroes
			If $hero > GetHeroCount() Then ContinueLoop
			CommandHero($hero, $at[0], $at[1])
			Sleep(150)
		Next
	EndIf
	RandomSleep(300)
	Return $SUCCESS
EndFunc
#EndRegion Walking


#Region NPCs and objects
;~ Living NPC to talk to: not a foe, not a member of the party
Func CampaignStoryNPCFilter($agent)
	Local $allegiance = DllStructGetData($agent, 'Allegiance')
	If $allegiance <> $ID_ALLEGIANCE_NPC And $allegiance <> $ID_ALLEGIANCE_ANIMAL Then Return False
	Return Not GetIsDead($agent)
EndFunc


;~ NPC of an action, the nearest to its point or the nearest of its model. Null when it is not there
Func CampaignStoryFindNPC($action, $tried = Null)
	Local $model = ActionValue($action, 'model', 0)
	Local $me = GetMyAgent()
	Local $x = DllStructGetData($me, 'X'), $y = DllStructGetData($me, 'Y')
	If MapExists($action, 'at') Then
		Local $at = CampaignStoryPoint($action['at'])
		$x = $at[0]
		$y = $at[1]
	EndIf
	Local $found = Null, $foundDistance = $model <> 0 ? $RANGE_COMPASS : $CAMPAIGN_STORY_FIND_RANGE
	Local $agents = GetAgentArray($ID_AGENT_TYPE_NPC)
	For $agent In $agents
		If $model <> 0 And DllStructGetData($agent, 'ModelID') <> $model Then ContinueLoop
		If Not CampaignStoryNPCFilter($agent) Then ContinueLoop
		If IsMap($tried) And MapExists($tried, String(DllStructGetData($agent, 'ID'))) Then ContinueLoop
		Local $distance = GetDistanceToPoint($agent, $x, $y)
		If $distance >= $foundDistance Then ContinueLoop
		$found = $agent
		$foundDistance = $distance
	Next
	Return $found
EndFunc


;~ Same, waiting for it to appear
Func CampaignStoryWaitNPC($action, $duration = $CAMPAIGN_STORY_FIND_MS)
	Local $timer = TimerInit()
	While $runtime_status == 'RUNNING' And Not CampaignStoryHasLeft()
		Local $agent = CampaignStoryFindNPC($action)
		If $agent <> Null Then Return $agent
		If TimerDiff($timer) > $duration Then ExitLoop
		If AutoSweepFoesInFightRange() > 0 Then AutoSweepFight()
		Sleep(500)
	WEnd
	Return Null
EndFunc


;~ Walk next to an agent: by the walkable area when it is far, then straight to it. Fails when it is still far away
Func CampaignStoryApproach($agent)
	Local $x = DllStructGetData($agent, 'X'), $y = DllStructGetData($agent, 'Y')
	If CampaignStoryDistance($x, $y) < 600 Then Return $SUCCESS
	Return CampaignStoryReach($x, $y)
EndFunc


;~ Go to a point to do something there. Fails when the player is still too far away for that
Func CampaignStoryReach($x, $y, $fight = True)
	Local $result = CampaignStoryGoTo($x, $y, $fight)
	If $runtime_status <> 'RUNNING' Then Return $PAUSE
	If $result == $SUCCESS Or CampaignStoryHasLeft() Then Return $SUCCESS
	If Not IsPlayerDead() And CampaignStoryDistance($x, $y) < $CAMPAIGN_STORY_FIND_RANGE Then Return $SUCCESS
	Warn('Did not get to (' & Round($x) & ', ' & Round($y) & '), still ' & Round(CampaignStoryDistance($x, $y)) & ' away')
	Return $FAIL
EndFunc


;~ True while carrying something with both hands: a keg, a key, a beacon
Func CampaignStoryHasBundle()
	Return DllStructGetData(GetMyAgent(), 'WeaponType') == 0
EndFunc


Func CampaignStoryWaitBundle($carried, $duration)
	Local $timer = TimerInit()
	While $runtime_status == 'RUNNING' And TimerDiff($timer) < $duration
		If CampaignStoryHasBundle() == $carried Then Return True
		If CampaignStoryHasLeft() Then Return False
		Sleep(150)
	WEnd
	Return CampaignStoryHasBundle() == $carried
EndFunc


;~ Go to an NPC and send dialogs. Dialogs that take a quest or its reward are checked in the quest log, and sent again
Func CampaignStoryTalk($action)
	If MapExists($action, 'at') Then
		Local $at = CampaignStoryPoint($action['at'])
		If CampaignStoryDistance($at[0], $at[1]) > 600 Then
			; No talking from afar: the way to the NPC comes first
			Local $reached = CampaignStoryReach($at[0], $at[1])
			If $reached <> $SUCCESS Then Return $reached
		EndIf
		If CampaignStoryHasLeft() Then Return $SUCCESS
	EndIf
	Local $wantsBundle = ActionValue($action, 'expect', '') == 'bundle'
	Local $wantsCinematic = ActionValue($action, 'expect', '') == 'cinematic'
	Local $key = CampaignStoryTalkKey($action)
	Local $dialogs = ActionValue($action, 'dialogs', Null)
	Local $tried[]
	Local $done = True
	If Not $wantsBundle And CampaignStoryTalkedByHand($dialogs, True) Then
		$campaign_story_talked[$key] = True
		Return $SUCCESS
	EndIf
	For $talk = 1 To ($wantsBundle ? 6 : $CAMPAIGN_STORY_TALKS)
		If $runtime_status <> 'RUNNING' Then Return $PAUSE
		If AutoSweepWaitWhileDead() == $FAIL Then Return $FAIL
		Local $agent = $talk == 1 ? CampaignStoryWaitNPC($action, ActionValue($action, 'optional', False) ? 5000 : $CAMPAIGN_STORY_FIND_MS) _
			: CampaignStoryFindNPC($action, ($wantsBundle Or $talk > 2) ? $tried : Null)
		If CampaignStoryHasLeft() Then Return $SUCCESS
		If $agent == Null Then
			If $wantsBundle And $talk > 1 Then
				; Every NPC around was asked: the first one again
				Local $none[]
				$tried = $none
				Sleep(2000)
				ContinueLoop
			EndIf
			; Nobody else to try
			If $talk > 1 Then ExitLoop
			Warn('The NPC is not there')
			Return $FAIL
		EndIf
		$tried[String(DllStructGetData($agent, 'ID'))] = True
		Local $approached = CampaignStoryApproach($agent)
		If CampaignStoryHasLeft() Then Return $SUCCESS
		If $approached <> $SUCCESS Then
			; Another NPC around may give it
			If $wantsBundle And $approached == $FAIL Then ContinueLoop
			Return $approached
		EndIf
		CampaignRecorderTalk($key)
		DialogOffersReset()
		GoToNPC($agent)
		If UBound($dialogs) > 0 Then DialogOffersWait(1500)
		$done = True
		For $i = 0 To UBound($dialogs) - 1
			If $wantsCinematic And CampaignStoryIsInCinematic() Then ExitLoop
			If CampaignStoryHasLeft() Then Return $SUCCESS
			If CampaignStoryTakenOver() And Not $wantsBundle And CampaignStoryTalkedByHand($dialogs, True) Then
				$campaign_story_talked[$key] = True
				Return $SUCCESS
			EndIf
			Local $dialogID = Number($dialogs[$i])
			Local $kind = CampaignStoryQuestKind($dialogID)
			; Quests taken and rewards all have to work. Of the others, those before the last one may already be done
			If Not CampaignStorySendDialog($dialogID) And ($kind == 0x01 Or $kind == 0x07 Or $i == UBound($dialogs) - 1) Then $done = False
		Next
		If $wantsBundle Then $done = CampaignStoryWaitBundle(True, 3000)
		If $wantsCinematic Then
			$done = CampaignStoryWaitCinematic(5000)
		EndIf
		If $done Or CampaignStoryHasLeft() Then
			$campaign_story_talked[$key] = True
			CampaignStoryReadHandDialogs()
			CampaignStoryForgetHandDialogs()
			Return $SUCCESS
		EndIf
		CampaignRecorderTalkFailed()
		If $talk < $CAMPAIGN_STORY_TALKS And Not $wantsBundle Then Info('The dialog did not work, talking again')
		Sleep(1500)
	Next
	If $wantsBundle Then Return $FAIL
	If MapExists($campaign_story_talked, $key) Then
		Info('This talk was already done, going on')
		CampaignRecorderTalkAgain($key)
		Return $SUCCESS
	EndIf
	If CampaignStoryTalkedByHand($dialogs, False) Then
		$campaign_story_talked[$key] = True
		Return $SUCCESS
	EndIf
	If CampaignStoryTakenOver() Then Return $FAIL
	; The step goes on without it
	If ActionValue($action, 'optional', False) Then Return $FAIL
	If CampaignStoryTalkQuest($action) Then
		$campaign_story_talked[$key] = True
		Return $SUCCESS
	EndIf
	Return CampaignStoryCancel($action)
EndFunc


#Region Taken over
;~ True when the user took over since the current action started
Func CampaignStoryTakenOver()
	Return $take_over_count <> $campaign_story_take_overs
EndFunc


;~ Dialogs chosen in the game window. Those the bot sends are not seen there
Func CampaignStoryReadHandDialogs()
	If Not $dialog_capture_active Then Return
	For $entry In DialogCaptureRead($campaign_story_hand_read)
		If $entry['kind'] == 'SENT' Then $campaign_story_hand_dialogs[String($entry['id'])] = True
	Next
EndFunc


Func CampaignStoryForgetHandDialogs()
	Local $none[]
	$campaign_story_hand_dialogs = $none
EndFunc


;~ True when the user already had the talk of an action: chose its last dialog, or any dialog when $exact is False (for a talk
;~ that does not work any more)
Func CampaignStoryTalkedByHand($dialogs, $exact)
	Local $count = UBound($dialogs)
	If $count == 0 Then Return False
	CampaignStoryReadHandDialogs()
	Local $done = $exact ? MapExists($campaign_story_hand_dialogs, String(Number($dialogs[$count - 1]))) : UBound($campaign_story_hand_dialogs) > 0
	If Not $done Then Return False
	CampaignStoryForgetHandDialogs()
	Info('You did this talk yourself, going on')
	Return True
EndFunc
#EndRegion Taken over


;~ Wait for a cinematic to start, in this map or in one made for it, and to end. False when none starts
Func CampaignStoryWaitCinematic($duration)
	Local $timer = TimerInit()
	While $runtime_status == 'RUNNING' And TimerDiff($timer) < $duration
		If GetMapType() == $ID_LOADING Or GetMapID() <> $campaign_story_map Or CampaignStoryIsInCinematic() Then
			Return CampaignStoryWaitLoaded()
		EndIf
		Sleep(100)
	WEnd
	Return False
EndFunc


;~ Last resort when the dialogs of a step do not work: choose among what the NPC offers whatever looks like a quest, the
;~ quest of the step first, until something moves. True when it did
Func CampaignStoryTalkQuest($action)
	If Not $dialog_capture_active Then Return False
	Local $dialogs = ActionValue($action, 'dialogs', Null)
	Local $wantsCinematic = ActionValue($action, 'expect', '') == 'cinematic'
	Local $chosen[]
	Local $moved = False
	Warn('The dialogs of this step do not work: looking for a quest among those offered')
	For $talk = 1 To $CAMPAIGN_STORY_TALKS
		If $runtime_status <> 'RUNNING' Then Return False
		Local $agent = CampaignStoryFindNPC($action)
		If $agent == Null Then ExitLoop
		Local $approached = CampaignStoryApproach($agent)
		If CampaignStoryHasLeft() Then Return True
		If $approached <> $SUCCESS Then ExitLoop
		CampaignRecorderTalk(CampaignStoryTalkKey($action))
		DialogOffersReset()
		GoToNPC($agent)
		DialogOffersWait(4000)
		Local $picks = 0, $movedBefore = $moved
		While $picks < 6 And $runtime_status == 'RUNNING'
			If CampaignStoryHasLeft() Then Return True
			Local $row = CampaignStoryBestOffer($dialogs, $chosen)
			If $row == -1 Then ExitLoop
			Local $dialogID = $dialog_offers[$row][0]
			$chosen[String($dialogID)] = True
			$picks += 1
			Notice('Trying ' & CampaignStoryDialogText($dialogID) & ' "' & $dialog_offers[$row][1] & '"')
			Local $expected = CampaignStoryIsExpected($dialogs, $dialogID)
			DialogOffersReset()
			Dialog($dialogID)
			If $wantsCinematic And CampaignStoryWaitCinematic(3000) Then Return True
			DialogOffersWait(3000)
			If CampaignStoryHasLeft() Then Return True
			Switch CampaignStoryQuestKind($dialogID)
				Case 0x03, 0x05, 0x06
					; Only a question about the quest: the answers are on the next page
					If $dialog_offers_events == 0 Then CampaignRecorderDialogFailed($dialogID)
				Case 0x01, 0x07
					If CampaignStoryQuestChanged($dialogID) Then
						$moved = True
					Else
						CampaignRecorderDialogFailed($dialogID)
					EndIf
				Case Else
					If $dialog_offers_events > 0 Or $expected Then
						$moved = True
					Else
						CampaignRecorderDialogFailed($dialogID)
					EndIf
			EndSwitch
			; What the step wanted is done
			If $moved And Not $wantsCinematic And ($expected Or CampaignStoryQuestDone($dialogs)) Then Return True
		WEnd
		If $moved == $movedBefore Then CampaignRecorderTalkFailed()
		; Nothing left to choose, also after talking again
		If $picks == 0 Then ExitLoop
	Next
	Return $moved And Not $wantsCinematic
EndFunc


;~ Row of the best option on screen not chosen yet, -1 for none
Func CampaignStoryBestOffer($dialogs, $chosen)
	Local $best = -1, $bestRank = 0
	Local $count = UBound($dialogs)
	Local $missionWanted = $count > 0 And CampaignStoryQuestKind(Number($dialogs[$count - 1])) == 0
	For $i = 0 To UBound($dialog_offers) - 1
		Local $dialogID = $dialog_offers[$i][0]
		If MapExists($chosen, String($dialogID)) Then ContinueLoop
		Local $rank = 0
		Switch CampaignStoryQuestKind($dialogID)
			Case 0x07
				$rank = 9
			Case 0x01
				$rank = 8
			Case 0x04
				$rank = 7
			Case 0x06
				$rank = 6
			Case 0x03
				$rank = 5
			Case 0
				; Missions and visions have small numbers. Merchants and the like have big ones
				If $missionWanted And $dialogID >= 0x80 And $dialogID < 0x1000 Then $rank = 2
		EndSwitch
		If $rank == 0 And Not CampaignStoryIsExpected($dialogs, $dialogID) Then ContinueLoop
		If CampaignStoryIsExpected($dialogs, $dialogID) Then $rank += 200
		For $j = 0 To $count - 1
			If CampaignStoryQuestKind($dialogID) <> 0 And CampaignStoryQuestKind(Number($dialogs[$j])) <> 0 _
				And CampaignStoryQuestID($dialogID) == CampaignStoryQuestID(Number($dialogs[$j])) Then
				$rank += 100
				ExitLoop
			EndIf
		Next
		; The first one wins when two are as good
		If $rank <= $bestRank Then ContinueLoop
		$bestRank = $rank
		$best = $i
	Next
	Return $best
EndFunc


Func CampaignStoryIsExpected($dialogs, $dialogID)
	For $i = 0 To UBound($dialogs) - 1
		If Number($dialogs[$i]) == $dialogID Then Return True
	Next
	Return False
EndFunc


Func CampaignStoryDialogText($dialogID)
	Return '0x' & ($dialogID > 0xFFF ? Hex(Int($dialogID), 6) : Hex(Int($dialogID), 3))
EndFunc


;~ Stop the campaign: the quest cannot go on. Returns $FAIL
Func CampaignStoryCancel($action)
	If $runtime_status <> 'RUNNING' Then Return $PAUSE
	$campaign_story_cancelled = True
	Error('No dialog worked: ' & CampaignStoryActionText($action) & '. The quest cannot go on, the run is cancelled')
	Local $offers = ''
	For $i = 0 To UBound($dialog_offers) - 1
		$offers &= ($i == 0 ? '' : ', ') & CampaignStoryDialogText($dialog_offers[$i][0]) & ' "' & $dialog_offers[$i][1] & '"'
	Next
	Warn('Offered by the NPC: ' & ($offers == '' ? 'nothing' : $offers))
	Warn('If this was already done, click on the next step and start again')
	Return $FAIL
EndFunc


;~ Remembers a talk for the character: a step that starts over finds it already done
Func CampaignStoryTalkKey($action)
	Local $at = MapExists($action, 'at') ? CampaignStoryPoint($action['at']) : Null
	Local $key = $campaign_character & '|' & $campaign_story_map & '|' & ActionValue($action, 'model', 0) & '|' & (IsArray($at) ? $at[0] & ',' & $at[1] : '')
	Local $dialogs = ActionValue($action, 'dialogs', Null)
	For $i = 0 To UBound($dialogs) - 1
		$key &= '|' & $dialogs[$i]
	Next
	Return $key
EndFunc


;~ Quest dialogs are 0x8QQQKK: quest QQQ and kind KK. 01 take it, 03 ask about it, 04 go on with it, 05 ask again,
;~ 06 ask for the reward, 07 take the reward. 0 for the other dialogs
Func CampaignStoryQuestKind($dialogID)
	; 0x80xxxx: general dialogs
	If $dialogID < 0x810000 Or $dialogID > 0xFFFFFF Then Return 0
	Local $kind = BitAND($dialogID, 0xFF)
	Return $kind >= 0x01 And $kind <= 0x07 And $kind <> 0x02 ? $kind : 0
EndFunc


Func CampaignStoryQuestID($dialogID)
	Return BitAND(BitShift($dialogID, 8), 0x7FFF)
EndFunc


;~ True when the quest log is as it should be after taking a quest or its reward
Func CampaignStoryQuestAsWanted($dialogID)
	Return (GetQuestByID(CampaignStoryQuestID($dialogID)) <> Null) == (CampaignStoryQuestKind($dialogID) == 0x01)
EndFunc


;~ Same, giving the game time to do it
Func CampaignStoryQuestChanged($dialogID)
	Local $timer = TimerInit()
	While TimerDiff($timer) < 3000
		If CampaignStoryHasLeft() Or CampaignStoryQuestAsWanted($dialogID) Then Return True
		Sleep(250)
	WEnd
	Return False
EndFunc


;~ True when the last dialog of a step takes a quest or its reward, and the quest log shows it is done
Func CampaignStoryQuestDone($dialogs)
	If UBound($dialogs) == 0 Then Return False
	Local $dialogID = Number($dialogs[UBound($dialogs) - 1])
	Local $kind = CampaignStoryQuestKind($dialogID)
	Return ($kind == 0x01 Or $kind == 0x07) And CampaignStoryQuestAsWanted($dialogID)
EndFunc


;~ Send a dialog. False when it did nothing: the quest log tells for quests taken and rewards. The others are fine when the
;~ NPC offers them or answers to them. They cannot be checked, and count as done, when the dialogs offered are not known
Func CampaignStorySendDialog($dialogID)
	Local $offered = DialogOffered($dialogID)
	$dialog_offers_events = 0
	Dialog($dialogID)
	RandomSleep(1000)
	Local $kind = CampaignStoryQuestKind($dialogID)
	If $kind == 0x01 Or $kind == 0x07 Then
		Local $changed = CampaignStoryQuestChanged($dialogID)
		DialogOffersUpdate()
		If Not $changed Then CampaignRecorderDialogFailed($dialogID)
		Return $changed
	EndIf
	DialogOffersUpdate()
	If Not $dialog_capture_active Or $offered Or $dialog_offers_events > 0 Or CampaignStoryHasLeft() Then Return True
	CampaignRecorderDialogFailed($dialogID)
	Return False
EndFunc


;~ Use the object (lever, gate, chest, shrine) nearest to a point
Func CampaignStoryUse($action)
	Local $at = CampaignStoryPoint($action['at'])
	If CampaignStoryDistance($at[0], $at[1]) > 400 Then
		Local $reached = CampaignStoryReach($at[0], $at[1], Not ActionValue($action, 'run', False))
		If $reached <> $SUCCESS Then Return $reached
	EndIf
	If CampaignStoryHasLeft() Then Return $SUCCESS
	Local $timer = TimerInit()
	While $runtime_status == 'RUNNING' And TimerDiff($timer) < 10000
		Local $object = GetNearestSignpostToCoords($at[0], $at[1])
		If IsDllStruct($object) And GetDistanceToPoint($object, $at[0], $at[1]) < $CAMPAIGN_STORY_FIND_RANGE Then
			GoToSignpost($object)
			RandomSleep(1000)
			Return $SUCCESS
		EndIf
		Sleep(500)
	WEnd
	Warn('The object to use is not there')
	Return $FAIL
EndFunc


;~ Item of a model on the ground, Null when there is none in sight
Func CampaignStoryFindItem($model)
	Local $agents = GetAgentArray($ID_AGENT_TYPE_ITEM)
	For $agent In $agents
		If Not GetCanPickUp($agent) Then ContinueLoop
		Local $item = GetItemByAgentID(DllStructGetData($agent, 'ID'))
		If IsDllStruct($item) And DllStructGetData($item, 'ModelID') == $model Then Return $agent
	Next
	Return Null
EndFunc


;~ Pick up an item of a model, waiting for it to drop. Fails when there is none
Func CampaignStoryLoot($model, $duration, $fight = True)
	Local $timer = TimerInit()
	Do
		If $runtime_status <> 'RUNNING' Then Return $PAUSE
		If CampaignStoryHasLeft() Then Return $FAIL
		Local $agent = CampaignStoryFindItem($model)
		If $agent <> Null Then
			Local $agentID = DllStructGetData($agent, 'ID')
			If GetDistance(GetMyAgent(), $agent) > 400 Then CampaignStoryGoTo(DllStructGetData($agent, 'X'), DllStructGetData($agent, 'Y'), $fight)
			Local $pickTimer = TimerInit()
			While $runtime_status == 'RUNNING' And TimerDiff($pickTimer) < 8000 And GetAgentExists($agentID)
				PickUpItem(GetItemByAgentID($agentID))
				Sleep(700)
			WEnd
			If Not GetAgentExists($agentID) Then
				Info('Picked up the item')
				Return $SUCCESS
			EndIf
		EndIf
		Sleep(300)
	Until TimerDiff($timer) >= $duration
	Return $FAIL
EndFunc


;~ Stay next to an NPC that walks, until it gets the player near a point
Func CampaignStoryFollow($action)
	Local $until = CampaignStoryPoint($action['until'])
	Local $range = ActionValue($action, 'range', $RANGE_NEARBY)
	Local $timer = TimerInit()
	While TimerDiff($timer) < ActionValue($action, 'seconds', 600) * 1000
		If $runtime_status <> 'RUNNING' Then Return $PAUSE
		If CampaignStoryHasLeft() Then Return $SUCCESS
		If AutoSweepWaitWhileDead() == $FAIL Then Return $FAIL
		If CampaignStoryDistance($until[0], $until[1]) < ActionValue($action, 'radius', 800) Then Return $SUCCESS
		Local $agent = CampaignStoryFindNPC($action)
		If $agent <> Null Then
			If GetDistance(GetMyAgent(), $agent) > $range Then
				PathingMove(DllStructGetData($agent, 'X'), DllStructGetData($agent, 'Y'), DllStructGetData($agent, 'Plane'))
			Else
				; The heroes fight, the player helps without leaving the NPC
				Local $foe = GetNearestAgentToAgent(GetMyAgent(), $ID_AGENT_TYPE_NPC, $RANGE_SPELLCAST, EnemyAgentFilter)
				If IsDllStruct($foe) And GetDistance(GetMyAgent(), $foe) < $range Then Attack($foe)
			EndIf
		EndIf
		Sleep(400)
	WEnd
	Return $FAIL
EndFunc
#EndRegion NPCs and objects


#Region Special parts
;~ Slot of the first skill of a list found on the skill bar, 0 when there is none
Func CampaignStorySkillSlot($skills)
	Local $skillbar = GetSkillbar()
	For $skill In $skills
		For $slot = 1 To 8
			If DllStructGetData($skillbar, 'SkillID' & $slot) == $skill Then Return $slot
		Next
	Next
	Return 0
EndFunc


;~ Skills offered by an NPC are equipped in a window of the game, which the hub cannot do: the player is asked to
Func CampaignStoryWaitSkill($skills)
	If CampaignStorySkillSlot($skills) > 0 Then Return $SUCCESS
	Warn('PLEASE HELP: equip the skill offered in the game window (Ursan Aura), in any slot. The bot waits 5 minutes for it.')
	Local $timer = TimerInit(), $beepTimer = TimerInit()
	Beep(800, 400)
	While $runtime_status == 'RUNNING' And TimerDiff($timer) < $CAMPAIGN_STORY_SKILL_WAIT_MS
		If CampaignStorySkillSlot($skills) > 0 Then
			Notice('Skill equipped, going on')
			Return $SUCCESS
		EndIf
		If CampaignStoryHasLeft() Then Return $FAIL
		If TimerDiff($beepTimer) > 30000 Then
			Beep(800, 400)
			$beepTimer = TimerInit()
		EndIf
		Sleep(500)
	WEnd
	Return $FAIL
EndFunc


;~ Take the bear form when it is not on. True while it is
Func CampaignStoryBearForm()
	Local $force = GetSkillbarSkillID(4)
	If $force == $ID_URSAN_FORCE_BLOOD_WASHES_BLOOD Or $force == $ID_URSAN_FORCE Then Return True
	Local $skills[] = [$ID_URSAN_AURA, $ID_URSAN_BLESSING]
	Local $slot = CampaignStorySkillSlot($skills)
	If $slot > 0 And IsRecharged($slot) Then
		UseSkill($slot)
		RandomSleep(2000)
	EndIf
	Return False
EndFunc


;~ Break the barricades on the way to a point with Ursan Force: getting there proves they are open
Func CampaignStoryBear($action)
	Local $at = CampaignStoryPoint($action['at'])
	Local $timer = TimerInit()
	While TimerDiff($timer) < ActionValue($action, 'seconds', 300) * 1000
		If $runtime_status <> 'RUNNING' Then Return $PAUSE
		If CampaignStoryHasLeft() Then Return $SUCCESS
		If AutoSweepWaitWhileDead() == $FAIL Then Return $FAIL
		If CampaignStoryDistance($at[0], $at[1]) < 250 Then Return $SUCCESS
		Local $bear = CampaignStoryBearForm()
		If AutoSweepFoesInFightRange() > 0 Then
			AutoSweepFight()
			ContinueLoop
		EndIf
		PathingMove($at[0], $at[1], DllStructGetData(GetMyAgent(), 'Plane'))
		Sleep(1500)
		If $bear And IsRecharged(4) Then
			UseSkill(4)
			Sleep(1500)
		EndIf
	WEnd
	Return $FAIL
EndFunc


;~ Get a powder keg from its keeper
Func CampaignStoryTakeKeg($keeper)
	If CampaignStoryHasBundle() Then Return True
	Local $search[]
	$search['model'] = $keeper
	Local $agent = CampaignStoryWaitNPC($search)
	If $agent == Null Then Return False
	If GetDistance(GetMyAgent(), $agent) > 600 Then CampaignStoryGoTo(DllStructGetData($agent, 'X'), DllStructGetData($agent, 'Y'), False)
	If CampaignStoryHasLeft() Or IsPlayerDead() Then Return False
	GoToNPC($agent)
	Return CampaignStoryWaitBundle(True, 5000)
EndFunc


;~ Blow up a wall with a powder keg, and get past it
Func CampaignStoryBlast($action)
	Local $wall = CampaignStoryPoint($action['at']), $past = CampaignStoryPoint($action['past'])
	; Already open, from a try before
	If CampaignStoryCross($past) Then Return $SUCCESS
	For $try = 1 To 4
		If $runtime_status <> 'RUNNING' Then Return $PAUSE
		If CampaignStoryHasLeft() Then Return $FAIL
		If AutoSweepWaitWhileDead() == $FAIL Then Return $FAIL
		If AutoSweepFoesInFightRange() > 0 Then AutoSweepFight()
		If Not CampaignStoryTakeKeg($action['keeper']) Then
			Warn('Could not get a powder keg (' & $try & '/4)')
			Sleep(2000)
			ContinueLoop
		EndIf
		CampaignStoryGoTo($wall[0], $wall[1], False)
		If Not CampaignStoryHasBundle() Then ContinueLoop
		DropBundle()
		CampaignStoryWaitBundle(False, 2000)
		Sleep(3500)
		If CampaignStoryCross($past) Then Return $SUCCESS
	Next
	Return $FAIL
EndFunc


;~ True when the player gets to a point behind a wall
Func CampaignStoryCross($past)
	PathingUnblockAll()
	CampaignStoryGoTo($past[0], $past[1], True, 2)
	PathingUnblockAll()
	Return CampaignStoryDistance($past[0], $past[1]) < 300
EndFunc


;~ State of a boss: position and whether it is dead. Only one seen before can be gone for good
Func CampaignStoryTrack(ByRef $boss, $model)
	Local $agents = GetAgentArray($ID_AGENT_TYPE_NPC)
	For $agent In $agents
		If DllStructGetData($agent, 'ModelID') <> $model Then ContinueLoop
		$boss['x'] = DllStructGetData($agent, 'X')
		$boss['y'] = DllStructGetData($agent, 'Y')
		$boss['timer'] = TimerInit()
		$boss['dead'] = GetIsDead($agent) Or BitAND(DllStructGetData($agent, 'TypeMap'), $ID_TYPEMAP_DEATH_STATE) <> 0
		$boss['seen'] = True
		Return
	Next
	If $boss['seen'] And TimerDiff($boss['timer']) > 15000 And IsPlayerAlive() And CampaignStoryDistance($boss['x'], $boss['y']) < $RANGE_SPIRIT Then $boss['dead'] = True
EndFunc


Func CampaignStoryNewBoss($action)
	Local $boss[]
	Local $at[2] = [0, 0]
	If MapExists($action, 'at') Then $at = CampaignStoryPoint($action['at'])
	$boss['x'] = $at[0]
	$boss['y'] = $at[1]
	$boss['timer'] = TimerInit()
	$boss['dead'] = False
	$boss['seen'] = False
	Return $boss
EndFunc


;~ Kill the golem no weapon hurts: charge an item, drop it next to the golem, again until it is dead
Func CampaignStoryGolemBomb($action)
	Local $boss = CampaignStoryNewBoss($action)
	Local $charger[]
	$charger['at'] = $action['charger']
	$charger['run'] = True
	Local $timer = TimerInit()
	While TimerDiff($timer) < ActionValue($action, 'seconds', 900) * 1000
		If $runtime_status <> 'RUNNING' Then Return $PAUSE
		If CampaignStoryHasLeft() Then Return $FAIL
		If AutoSweepWaitWhileDead() == $FAIL Then Return $FAIL
		CampaignStoryTrack($boss, $action['golem'])
		If $boss['dead'] Then Return $SUCCESS
		If Not CampaignStoryHasBundle() And CampaignStoryLoot($action['item'], 5000, False) <> $SUCCESS Then ContinueLoop
		CampaignStoryUse($charger)
		CampaignStoryTrack($boss, $action['golem'])
		If $boss['seen'] Then CampaignStoryGoTo($boss['x'], $boss['y'], False, 2)
		If CampaignStoryHasBundle() Then DropBundle()
		Sleep(2500)
	WEnd
	Return $FAIL
EndFunc


;~ Kill a boss protected by an armor that powder kegs take down: three kegs, a fight, again until it is dead
Func CampaignStoryKegBoss($action)
	Local $boss = CampaignStoryNewBoss($action)
	Local $kegs = 0, $wanted = ActionValue($action, 'kegs', 3)
	Local $timer = TimerInit()
	While TimerDiff($timer) < ActionValue($action, 'seconds', 1500) * 1000
		If $runtime_status <> 'RUNNING' Then Return $PAUSE
		If CampaignStoryHasLeft() Then Return $FAIL
		If AutoSweepWaitWhileDead() == $FAIL Then Return $FAIL
		CampaignStoryTrack($boss, $action['boss'])
		If $boss['dead'] Then
			Notice('The boss is dead')
			Return $SUCCESS
		EndIf
		If $kegs < $wanted And CampaignStoryTakeKeg($action['keeper']) Then
			CampaignStoryTrack($boss, $action['boss'])
			CampaignStoryGoTo($boss['x'], $boss['y'], False, 2)
			If CampaignStoryHasBundle() Then
				DropBundle()
				$kegs += 1
				Info('Powder keg ' & $kegs & '/' & $wanted & ' dropped')
				Sleep(1500)
			EndIf
			ContinueLoop
		EndIf
		$kegs = 0
		If CampaignStoryDistance($boss['x'], $boss['y']) > $RANGE_EARSHOT Then CampaignStoryGoTo($boss['x'], $boss['y'], False, 2)
		Local $options = $default_move_aggro_kill_options
		$options['fightRange'] = $AUTO_SWEEP_FIGHT_RANGE
		$options['fightTimeout'] = 45000
		$options['abortCondition'] = CampaignStoryHasLeft
		$options['ignoreDroppedLoot'] = True
		KillFoesInArea($options)
		Sleep(250)
	WEnd
	Return $FAIL
EndFunc
#EndRegion Special parts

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
; Clean recordings of the written campaign steps, made while they are played ('Record' checkbox of the Campaign bots).
; A timer feeds the engine of the Action Recorder during the step. What did not work is left out: NPC talks and dialogs
; without effect, and the tries of the step before the one that succeeded. The file is only written when the step is complete,
; in conf/recordings, with the name of the step: moved to src/campaign it replaces the written step.
#CE ===========================================================================

#include-once
#RequireAdmin
#NoTrayIcon

#include 'ActionRecorder.au3'

Opt('MustDeclareVars', True)

Global Const $CAMPAIGN_RECORDER_TICK_MS = 100
; What Action Playback needs to do the step again. It fights by itself, with its own skills
Global Const $CAMPAIGN_RECORDER_KEPT_TYPES = '|pos|map|npc|follow|signpost|dialog|pickup|open_chest|travel|enter_mission|enter_foreign_mission|return_outpost|skip_cinematic|hero_flag|flag_all|'

Global $campaign_recorder_active = False
; Events kept, those before $campaign_recorder_count
Global $campaign_recorder_events[256]
Global $campaign_recorder_count = 0
; Time taken out of the recording: tries that failed
Global $campaign_recorder_cut = 0
; Index of an action => [number of events, time] when it started
Global $campaign_recorder_marks[]
; Talk being recorded: first event (-1: none), time, key, and dialogs that did nothing
Global $campaign_recorder_talk = -1
Global $campaign_recorder_talk_time = 0
Global $campaign_recorder_talk_key = ''
Global $campaign_recorder_talk_failed[]
; Events of the talks that worked, by key
Global $campaign_recorder_talks[]
; The timer can interrupt the bot anywhere: never while the events are being changed
Global $campaign_recorder_busy = False
; The user is playing. What they do is kept, whatever becomes of the talk the bot was having
Global $campaign_recorder_by_hand = False
; Key of the talk the bot was having then, '' for none
Global $campaign_recorder_interrupted = ''


;~ Start recording a step. $special: it has actions a playback cannot do
Func CampaignRecorderStart($filePath, $special)
	Local $campaignStep = ActionRecordingParseCampaignFileName(StringRegExpReplace($filePath, '^.*[\\/]', ''))
	Local $categories[]
	For $i = 0 To UBound($ACTION_CATEGORIES) - 1
		$categories[$ACTION_CATEGORIES[$i][0]] = StringInStr('|movement|npcs|dialogs|pickups|travel|flags|items|', '|' & $ACTION_CATEGORIES[$i][0] & '|') > 0
	Next
	$action_recorder_categories = $categories
	ActionRecorderPrepare(IsArray($campaignStep) ? $campaignStep[4] : 'step', $campaignStep, True)
	If Not $action_recorder_capture Then
		Warn('This step is not recorded: ' & $packet_capture_error)
		Return False
	EndIf
	; No periodic state
	$action_recorder_last_state = 1e12
	Local $none[], $noTalks[]
	$campaign_recorder_marks = $none
	$campaign_recorder_talks = $noTalks
	$campaign_recorder_count = 0
	$campaign_recorder_cut = 0
	$campaign_recorder_talk = -1
	$campaign_recorder_busy = False
	$campaign_recorder_by_hand = False
	$action_recorder_listener = CampaignRecorderAdd
	$campaign_recorder_active = True
	AdlibRegister('CampaignRecorderTick', $CAMPAIGN_RECORDER_TICK_MS)
	Notice('Recording this step: the file is saved when it is complete')
	If $special Then Warn('This step has special actions (barricades, kegs, golems...): Action Playback may not manage to repeat them')
	Return True
EndFunc


;~ Stop recording. The file is only written when the step is complete
Func CampaignRecorderStop($filePath, $complete)
	If Not $campaign_recorder_active Then Return
	AdlibUnRegister('CampaignRecorderTick')
	$campaign_recorder_busy = True
	CampaignRecorderRead()
	CampaignRecorderCloseTalk()
	Local $stop = ActionRecorderEvent('stop')
	$stop['t'] -= $campaign_recorder_cut
	$stop['vanquished'] = False
	$campaign_recorder_active = False
	$action_recorder_listener = Null
	PacketCaptureStop()
	If Not $complete Then
		Info('The step was not completed: no recording is saved')
		Return
	EndIf
	For $i = 0 To $campaign_recorder_count - 1
		ActionRecorderAddLine($campaign_recorder_events[$i])
	Next
	ActionRecorderAddLine($stop)
	$action_recorder_header['vanquished'] = False
	Local $baseName = StringRegExpReplace($filePath, '(?i)^.*[\\/]|\.json$', '')
	If FileExists($ACTION_RECORDING_FOLDER & $baseName & '.json') Then $baseName &= '-' & @YEAR & @MON & @MDAY & @HOUR & @MIN & @SEC
	$action_recorder_file = $ACTION_RECORDING_FOLDER & $baseName & '.json'
	If Not ActionRecorderSave() Then
		Error('Cannot write ' & $action_recorder_file)
		Return
	EndIf
	Notice('Recording saved: conf\recordings\' & $baseName & '.json')
	Info(ActionRecorderSummary())
	If $packet_capture_lost > 0 Then Warn($packet_capture_lost & ' packet(s) are missing in the recording')
EndFunc


;~ Called by a timer while the step is played
Func CampaignRecorderTick()
	If $campaign_recorder_busy Or Not $campaign_recorder_active Then Return
	$campaign_recorder_busy = True
	CampaignRecorderRead()
	$campaign_recorder_busy = False
EndFunc


;~ Read what happened since the last time, and notice when the user takes over or gives back
Func CampaignRecorderRead()
	ActionRecorderTick()
	If $take_over_active == $campaign_recorder_by_hand Then Return
	If $take_over_active Then $campaign_recorder_interrupted = $campaign_recorder_talk == -1 ? '' : $campaign_recorder_talk_key
	CampaignRecorderCloseTalk()
	$campaign_recorder_by_hand = $take_over_active
	; Kept like a talk that worked: without the clicks on an NPC that were repeated
	If $campaign_recorder_by_hand Then
		CampaignRecorderOpenTalk('by hand')
	ElseIf $campaign_recorder_interrupted <> '' Then
		; What the bot still says may do nothing: apart from what the user did
		CampaignRecorderOpenTalk($campaign_recorder_interrupted)
	EndIf
EndFunc


;~ Called by the engine with each event
Func CampaignRecorderAdd($event)
	If Not StringInStr($CAMPAIGN_RECORDER_KEPT_TYPES, '|' & $event['type'] & '|') _
		And Not ($campaign_recorder_by_hand And $event['type'] == 'item_use') Then Return
	$event['t'] -= $campaign_recorder_cut
	; Asked again and again until it works: once is enough
	If $campaign_recorder_count > 0 And StringInStr('|npc|signpost|pickup|skip_cinematic|travel|', '|' & $event['type'] & '|') Then
		Local $last = $campaign_recorder_events[$campaign_recorder_count - 1]
		If $last['type'] == $event['type'] And ActionValue($last, 'target_id', 0) == ActionValue($event, 'target_id', 0) _
			And ActionValue($last, 'to_map', 0) == ActionValue($event, 'to_map', 0) Then Return
	EndIf
	CampaignRecorderPut($event)
EndFunc


Func CampaignRecorderPut($event)
	If $campaign_recorder_count >= UBound($campaign_recorder_events) Then ReDim $campaign_recorder_events[UBound($campaign_recorder_events) * 2]
	$campaign_recorder_events[$campaign_recorder_count] = $event
	$campaign_recorder_count += 1
EndFunc


;~ An action of the step starts: a later try may start over from it
Func CampaignRecorderMark($index)
	If Not $campaign_recorder_active Then Return
	$campaign_recorder_busy = True
	CampaignRecorderRead()
	CampaignRecorderCloseTalk()
	If $campaign_recorder_by_hand Then CampaignRecorderOpenTalk('by hand')
	Local $mark[2] = [$campaign_recorder_count, ActionRecorderNow() - $campaign_recorder_cut]
	$campaign_recorder_marks[String($index)] = $mark
	$campaign_recorder_busy = False
EndFunc


;~ The step starts over from an action: forget everything recorded since it started. False when that action was not recorded
Func CampaignRecorderRewind($index)
	If Not $campaign_recorder_active Then Return False
	If Not MapExists($campaign_recorder_marks, String($index)) Then Return False
	$campaign_recorder_busy = True
	CampaignRecorderRead()
	CampaignRecorderCloseTalk()
	Local $mark = $campaign_recorder_marks[String($index)]
	$campaign_recorder_count = $mark[0]
	$campaign_recorder_cut = ActionRecorderNow() - $mark[1]
	; Going back to that map is not part of the step
	$action_recorder_map = GetMapID()
	ActionRecorderReadPosition()
	$action_recorder_path_x = $action_recorder_x
	$action_recorder_path_y = $action_recorder_y
	If $campaign_recorder_by_hand Then CampaignRecorderOpenTalk('by hand')
	$campaign_recorder_busy = False
	Return True
EndFunc


#Region Talks
;~ About to talk to an NPC. The talk counts as good until CampaignRecorderTalkFailed
Func CampaignRecorderTalk($key)
	If Not $campaign_recorder_active Then Return
	$campaign_recorder_busy = True
	CampaignRecorderRead()
	If Not $campaign_recorder_by_hand Then
		CampaignRecorderCloseTalk()
		CampaignRecorderOpenTalk($key)
	EndIf
	$campaign_recorder_busy = False
EndFunc


Func CampaignRecorderOpenTalk($key)
	Local $none[]
	$campaign_recorder_talk = $campaign_recorder_count
	$campaign_recorder_talk_time = ActionRecorderNow()
	$campaign_recorder_talk_key = $key
	$campaign_recorder_talk_failed = $none
EndFunc


;~ A dialog of the talk did nothing
Func CampaignRecorderDialogFailed($dialogID)
	If $campaign_recorder_active And Not $campaign_recorder_by_hand Then $campaign_recorder_talk_failed[String($dialogID)] = True
EndFunc


;~ The last talk did nothing: take it out, with the time it took
Func CampaignRecorderTalkFailed()
	If Not $campaign_recorder_active Then Return
	$campaign_recorder_busy = True
	CampaignRecorderRead()
	; Taken over in the meantime: the talk was closed then
	If $campaign_recorder_talk == -1 Or $campaign_recorder_by_hand Then
		$campaign_recorder_busy = False
		Return
	EndIf
	CampaignRecorderFilterTalk(True)
	$campaign_recorder_cut += ActionRecorderNow() - $campaign_recorder_talk_time
	; What is left of it are steps towards the NPC
	For $i = $campaign_recorder_talk To $campaign_recorder_count - 1
		Local $event = $campaign_recorder_events[$i]
		$event['t'] = _Min($event['t'], ActionRecorderNow() - $campaign_recorder_cut)
		$campaign_recorder_events[$i] = $event
	Next
	$campaign_recorder_talk = -1
	$campaign_recorder_busy = False
EndFunc


;~ The talk does nothing because it worked in an earlier try, which is not in the recording any more: put it back
Func CampaignRecorderTalkAgain($key)
	If Not $campaign_recorder_active Or Not MapExists($campaign_recorder_talks, $key) Then Return
	$campaign_recorder_busy = True
	CampaignRecorderRead()
	Local $talk = $campaign_recorder_talks[$key]
	Local $time = ActionRecorderNow() - $campaign_recorder_cut
	For $i = 0 To UBound($talk) - 1
		Local $event = $talk[$i], $first = $talk[0]
		Local $delay = $event['t'] - $first['t']
		$event['t'] = $time + $delay
		CampaignRecorderPut($event)
	Next
	; What comes next is recorded after it
	If UBound($talk) > 0 Then $campaign_recorder_cut -= $delay
	$campaign_recorder_busy = False
EndFunc


;~ End of a talk that worked: leave out the dialogs that did nothing, and remember it
Func CampaignRecorderCloseTalk()
	If $campaign_recorder_talk == -1 Then Return
	CampaignRecorderFilterTalk(False)
	Local $talk[0]
	For $i = $campaign_recorder_talk To $campaign_recorder_count - 1
		Local $event = $campaign_recorder_events[$i]
		If $event['type'] <> 'npc' And $event['type'] <> 'dialog' Then ContinueLoop
		ReDim $talk[UBound($talk) + 1]
		$talk[UBound($talk) - 1] = $event
	Next
	If UBound($talk) > 0 Then $campaign_recorder_talks[$campaign_recorder_talk_key] = $talk
	$campaign_recorder_talk = -1
EndFunc


;~ Take the NPC and the dialogs of the talk out of the recording: all of them, or only the dialogs that did nothing and the
;~ NPC when it was clicked again before the first dialog
Func CampaignRecorderFilterTalk($all)
	Local $kept = $campaign_recorder_talk, $npc = -1
	For $i = $campaign_recorder_talk To $campaign_recorder_count - 1
		Local $event = $campaign_recorder_events[$i]
		If $event['type'] == 'npc' Then
			If $all Then ContinueLoop
			If $npc <> -1 Then
				; Only the last click before the dialogs counts
				For $j = $npc To $kept - 2
					$campaign_recorder_events[$j] = $campaign_recorder_events[$j + 1]
				Next
				$kept -= 1
			EndIf
			$npc = $kept
		ElseIf $event['type'] == 'dialog' Then
			If $all Or MapExists($campaign_recorder_talk_failed, String($event['id'])) Then ContinueLoop
			$npc = -1
		EndIf
		$campaign_recorder_events[$kept] = $event
		$kept += 1
	Next
	$campaign_recorder_count = $kept
EndFunc
#EndRegion Talks

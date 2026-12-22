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
; Campaign Tests (dev tool): plays the fake campaign of src/devtools/campaign-tests with the engine of the written campaign
; steps, and compares what each action does with what the file expects. The format is described in the README.md there.
#CE ===========================================================================

#include-once
#RequireAdmin
#NoTrayIcon

#include <Array.au3>
#include <File.au3>

#include '../../lib/GWA2.au3'
#include '../../lib/Utils.au3'
#include '../../lib/Utils-Pathing.au3'
#include 'CampaignStory.au3'

Opt('MustDeclareVars', True)

Global Const $CAMPAIGN_TESTS_FOLDER = @ScriptDir & '\src\devtools\campaign-tests\'
Global Const $CAMPAIGN_TESTS_DURATION = 30 * 60 * 1000
Global Const $CAMPAIGN_TESTS_WITHIN = 400
Global Const $CAMPAIGN_TESTS_INFORMATIONS = 'Plays a small fake campaign with difficult places (far NPCs, points without a way to them, maps just' & @CRLF _
	& 'loaded) and tells which actions did not do what they should. Takes no quest and sends no dialog.' & @CRLF _
	& 'Needs Eye of the North and Gunnar''s Hold unlocked, and a party for a few steps outside.' & @CRLF _
	& 'The tests are the files of src/devtools/campaign-tests.'

Global $campaign_tests_passed = 0
; Tests that failed, a line each
Global $campaign_tests_failures[0]


;~ Main function of the bot
Func CampaignTestsFarm()
	Local $files = _FileListToArray($CAMPAIGN_TESTS_FOLDER, '*.json', $FLTA_FILES)
	If @error Or Not IsArray($files) Then
		Error('No tests in ' & $CAMPAIGN_TESTS_FOLDER)
		Return $PAUSE
	EndIf
	_ArraySort($files, 0, 1)
	$campaign_tests_passed = 0
	ReDim $campaign_tests_failures[0]

	; Stops walks and fights when the map changes, and skips cinematics
	$auto_sweep_goal = CampaignStoryHasLeft
	$auto_sweep_fight_goal = CampaignStoryHasLeft
	For $i = 1 To $files[0]
		If $runtime_status <> 'RUNNING' Then ExitLoop
		CampaignTestsPlayFile($CAMPAIGN_TESTS_FOLDER & $files[$i], StringTrimRight($files[$i], 5))
	Next
	$auto_sweep_goal = Null
	$auto_sweep_fight_goal = Null

	If $runtime_status <> 'RUNNING' Then Warn('Tests stopped before the end')
	Local $failed = UBound($campaign_tests_failures)
	Notice('Campaign tests: ' & $campaign_tests_passed & ' passed, ' & $failed & ' failed')
	For $i = 0 To $failed - 1
		Error($campaign_tests_failures[$i])
	Next
	Return $PAUSE
EndFunc


;~ Play the actions of a file, each once. The rest of the file is left out when the character is not where the next action needs it
Func CampaignTestsPlayFile($filePath, $name)
	Local $step = CampaignStoryLoad($filePath)
	If $step == Null Then
		CampaignTestsResult($name, 'the file cannot be played')
		Return
	EndIf
	Notice('Tests: ' & $name & ' (' & ActionValue($step, 'note', '') & ')')
	$campaign_story_actions = $step['actions']
	$campaign_story_cancelled = False
	Local $none[]
	$campaign_story_talked = $none
	; The walkable area is read again even if the last bot used the same map
	$campaign_story_map = 0
	CampaignStoryWaitLoaded()
	If CampaignStoryTravel($step['start']) == $FAIL Then
		CampaignTestsResult($name, 'could not travel to the start')
		Return
	EndIf

	Local $count = UBound($campaign_story_actions)
	For $i = 0 To $count - 1
		If $runtime_status <> 'RUNNING' Then Return
		Local $action = $campaign_story_actions[$i]
		Local $test = $name & ' ' & ($i + 1) & '/' & $count & ', ' & CampaignStoryActionText($action)
		Local $newMap = $campaign_story_map <> GetMapID()
		If Not CampaignStoryEnterMap() Then
			CampaignTestsResult($test, 'the walkable area of the map could not be read')
			Return
		EndIf
		If $newMap Then CampaignTestsResult($name & ', walkable area of ' & PathingMapName(GetMapID()), CampaignTestsAreaProblem())
		$campaign_story_take_overs = $take_over_count
		Local $map = $campaign_story_map
		Info('Test ' & $test)
		Local $timer = TimerInit()
		Local $result = CampaignStoryAction($action, $i)
		If $runtime_status <> 'RUNNING' Then Return
		CampaignStoryWaitLoaded()
		Local $lost = CampaignTestsIsLost($action, $map)
		CampaignTestsResult($test & ' (' & Round(TimerDiff($timer) / 1000) & ' s)', CampaignTestsProblem($action, $result, $lost))
		If $lost And $i < $count - 1 Then
			Warn('Not in the right map for the next tests, leaving out the rest of ' & $name)
			Return
		EndIf
	Next
EndFunc


;~ What is wrong with the walkable area just read, '' when nothing is
Func CampaignTestsAreaProblem()
	If Not $pathing_read_complete Then Return 'it is not complete'
	If PathingSignature() <> $pathing_signature Then Return 'it is not the one of the map'
	Return ''
EndFunc


;~ True when the character is not in the map it should be in after an action
Func CampaignTestsIsLost($action, $map)
	If MapExists($action, 'map') And ActionValue($action, 'result', '') <> 'fail' Then Return Not CampaignStoryIsIn($action['map'])
	Return GetMapID() <> $map
EndFunc


;~ What an action did wrong, '' when it did what the file expects
Func CampaignTestsProblem($action, $result, $lost)
	If $lost Then Return 'ended up in ' & PathingMapName(GetMapID())
	Local $shouldFail = ActionValue($action, 'result', '') == 'fail'
	If $shouldFail And $result == $SUCCESS Then Return 'it worked but should have failed'
	If Not $shouldFail And $result <> $SUCCESS Then Return 'it failed'
	If Not MapExists($action, 'end') Then Return ''
	Local $end = CampaignStoryPoint($action['end'])
	Local $distance = CampaignStoryDistance($end[0], $end[1])
	If $distance <= ActionValue($action, 'within', $CAMPAIGN_TESTS_WITHIN) Then Return ''
	Return 'the character is ' & Round($distance) & ' away from (' & Round($end[0]) & ', ' & Round($end[1]) & ')'
EndFunc


;~ Count a test, and show how it went
Func CampaignTestsResult($test, $problem)
	If $problem == '' Then
		$campaign_tests_passed += 1
		Notice('PASSED ' & $test)
		Return
	EndIf
	_ArrayAdd($campaign_tests_failures, 'FAILED ' & $test & ': ' & $problem, 0, '|', @CRLF, $ARRAYFILL_FORCE_SINGLEITEM)
	Error('FAILED ' & $test & ': ' & $problem)
EndFunc

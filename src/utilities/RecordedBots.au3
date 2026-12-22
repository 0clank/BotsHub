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
; Recorded bots: recordings of Action Recorder placed in the src folders become bots.
;
; - A recording in src/farms, src/missions, src/runs, src/vanquishes, src/titles or src/utilities is a bot
;   of that category. It plays exactly what was recorded: the Playback settings are not used.
; - Recordings in src/campaign (and its subfolders) are the steps of campaign chains, one Campaign bot
;   per campaign. A step file is named <index>_<campaign>_<class or faction>_<name>.json, for example
;   0001_Prophecies_All_Leaving Ascalon.json or 0012_Factions_Warrior-Kurzick_Warrior Quest.json.
;   The class or faction part is 'All' (or left out) for steps every character plays.
;   The bot plays the steps in index order, at each index the recording made for the character's class
;   and faction, else the one for every class. Steps without a recording for the character are skipped.
; - Step files can also be written instead of recorded: those are played by CampaignStory.au3.
; - The steps completed and the step to resume from are kept for each character in conf/campaign_progress.ini.
#CE ===========================================================================

#include-once
#RequireAdmin
#NoTrayIcon

#include <File.au3>
#include '../../lib/Utils.au3'
#include 'ActionRecorder.au3'
#include 'ActionPlayback.au3'
#include 'CampaignStory.au3'

Opt('MustDeclareVars', True)

Global Const $RECORDED_BOT_INFORMATIONS = 'Recording placed in a src folder: it is listed as a bot of that folder''s category.' & @CRLF _
	& '- It plays exactly what was recorded: everything the recording contains, killing the foes on the way if it was recorded so.' & @CRLF _
	& '  The Playback settings are not used, they are only for testing recordings.' & @CRLF _
	& '- A recording that ended with its map vanquished must vanquish it again.' & @CRLF _
	& '- A recording that starts in an explorable area must be started from that area.' & @CRLF _
	& 'Folders: src/farms, src/missions, src/runs, src/vanquishes, src/titles, src/utilities.' & @CRLF _
	& 'New files show up after pressing Reload, next to the bot search box.'
Global Const $CAMPAIGN_INFORMATIONS = 'Plays the steps of a campaign one after the other, from the recordings in src/campaign.' & @CRLF _
	& '- Step files are named <index>_<campaign>_<class or faction>_<name>.json, for example:' & @CRLF _
	& '  0001_Prophecies_All_Leaving Ascalon.json, 0002_Prophecies_Warrior_Warrior Test.json, 0040_Factions_Kurzick_Kurzick Side.json' & @CRLF _
	& '  The class or faction part is All, or left out, for steps every character plays. Warrior-Kurzick is a step for Kurzick warriors.' & @CRLF _
	& '- At each index, the recording for the character''s class and faction is played, else the one for every class.' & @CRLF _
	& '  Steps with no recording for the character are skipped.' & @CRLF _
	& '- Each recording is played exactly as it was recorded: the Playback settings are not used.' & @CRLF _
	& '- EotN: steps 3 to 29 are the whole storyline, written instead of recorded. They play in normal mode with your own party' & @CRLF _
	& '  (Team tab), find their way on the map and fight what is on it. A step that fails starts over, up to 3 times.' & @CRLF _
	& '  Blood Washes Blood waits for you to equip Ursan Aura, unless you have Ursan Blessing on your skill bar.' & @CRLF _
	& '- Click a step of the list to resume from it. The arrow moves on after each step played, so a stopped campaign goes on where it stopped,' & @CRLF _
	& '  and goes back to the first step when the campaign is complete.' & @CRLF _
	& '- Each character has its own progress: the steps it completed have a checkmark, the arrow is the step being played or the next one.' & @CRLF _
	& '  Clear checkmarks forgets the progress of the character in this campaign.' & @CRLF _
	& 'Record the steps with Action Recorder, choosing the campaign, class, faction and index, then move the files to src/campaign.'

Global Const $RECORDED_BOTS_SOURCE_FOLDER = @ScriptDir & '\src\'
; Folders of src holding recorded bots, and the category they are listed under
Global Const $RECORDED_BOTS_FOLDERS[][2] = [ _
	['farms',		'Farms'], _
	['missions',	'Missions'], _
	['runs',		'Runs'], _
	['vanquishes',	'Vanquishes'], _
	['titles',		'Titles'], _
	['utilities',	'Utilities'] _
]
Global Const $RECORDED_BOT_FARM_PREFIX = 'Recorded: '
Global Const $RECORDED_BOT_DURATION = 20 * 60 * 1000

Global Const $CAMPAIGN_FOLDER = @ScriptDir & '\src\campaign\'
Global Const $CAMPAIGN_CATEGORY = 'Campaign'
Global Const $CAMPAIGN_FARM_PREFIX = 'Campaign: '
Global Const $CAMPAIGN_FARM_DURATION = 4 * 60 * 60 * 1000
Global Const $CAMPAIGN_CLASS_AUTO = 'auto'
; Progress of the characters: one section per character and campaign, holding the completed recordings and the step to resume from
Global Const $CAMPAIGN_PROGRESS_FILE = @ScriptDir & '\conf\campaign_progress.ini'

; Recorded bot farm -> recording file
Global $recorded_bot_files[]
; Campaign farm -> campaign
Global $campaign_farms[]
; Character in the game, read when a campaign starts. '' before: the character chosen in the GUI is used
Global $campaign_character = ''
; File path of the campaign step being played, '' when none is
Global $campaign_playing_file = ''
; Catalog rows of the recorded bots and of the campaigns: [category, bot, variant, farm]
Global $recorded_bot_rows[0][4]


#Region Scan
;~ Find the recorded bots and the campaigns in the src folders
Func RecordedBotsScan()
	Local $files[], $campaigns[]
	Local $rows[0][4]
	For $i = 0 To UBound($RECORDED_BOTS_FOLDERS) - 1
		RecordedBotsScanFolder($rows, $files, $RECORDED_BOTS_FOLDERS[$i][0], $RECORDED_BOTS_FOLDERS[$i][1])
	Next

	; The known campaigns are always listed, even before any step is recorded, then the other campaigns found
	Local $campaignSteps = CampaignReadSteps()
	Local $otherNames[0]
	Local $foundNames = MapKeys($campaignSteps)
	For $i = 0 To UBound($foundNames) - 1
		If _ArraySearch($CAMPAIGN_NAMES, $foundNames[$i]) == -1 Then _ArrayAdd($otherNames, $foundNames[$i])
	Next
	If UBound($otherNames) > 1 Then _ArraySort($otherNames)
	Local $campaignNames = $CAMPAIGN_NAMES
	For $i = 0 To UBound($otherNames) - 1
		_ArrayAdd($campaignNames, $otherNames[$i])
	Next
	For $i = 0 To UBound($campaignNames) - 1
		Local $farm = $CAMPAIGN_FARM_PREFIX & $campaignNames[$i]
		$campaigns[$farm] = $campaignNames[$i]
		RecordedBotsAddRow($rows, $CAMPAIGN_CATEGORY, $campaignNames[$i], '', $farm)
	Next

	$recorded_bot_files = $files
	$campaign_farms = $campaigns
	$recorded_bot_rows = $rows
EndFunc


;~ Recordings of one src folder, sorted by name
Func RecordedBotsScanFolder(ByRef $rows, ByRef $files, $folder, $category)
	Local $list = _FileListToArray($RECORDED_BOTS_SOURCE_FOLDER & $folder, '*.json', $FLTA_FILES)
	If @error Or Not IsArray($list) Then Return
	_ArraySort($list, 0, 1)
	Local $names[]
	For $i = 1 To $list[0]
		Local $baseName = StringTrimRight($list[$i], 5)
		Local $botName = RecordedBotName($baseName)
		If MapExists($names, $botName) Then $botName = $baseName
		$names[$botName] = True
		Local $farm = $RECORDED_BOT_FARM_PREFIX & $folder & '/' & $list[$i]
		$files[$farm] = $RECORDED_BOTS_SOURCE_FOLDER & $folder & '\' & $list[$i]
		RecordedBotsAddRow($rows, $category, $botName, '', $farm)
	Next
EndFunc


;~ Name shown for a recording: its file name, without the date the recorder adds
Func RecordedBotName($baseName)
	Return StringReplace(StringRegExpReplace($baseName, '_\d{8}_\d{6}$', ''), '_', ' ')
EndFunc


Func RecordedBotsAddRow(ByRef $rows, $category, $bot, $variant, $farm)
	Local $index = UBound($rows)
	ReDim $rows[$index + 1][4]
	$rows[$index][0] = $category
	$rows[$index][1] = $bot
	$rows[$index][2] = $variant
	$rows[$index][3] = $farm
EndFunc
#EndRegion Scan


#Region Recorded bots
;~ Recorded bot: plays its recording exactly as it was recorded
Func RecordedBotFarm()
	If Not MapExists($recorded_bot_files, $farm_name) Then
		Error('Unknown recorded bot: ' & $farm_name)
		Return $PAUSE
	EndIf
	Local $filePath = $recorded_bot_files[$farm_name]
	If Not FileExists($filePath) Then
		Error('The recording is gone: ' & $filePath)
		Return $PAUSE
	EndIf
	Return ActionPlaybackPlayFile($filePath, False)
EndFunc
#EndRegion Recorded bots


#Region Campaign
;~ Steps of every campaign in the campaign folder: campaign -> [index, profession ID, faction, name, file path] rows, sorted by index
;~ @extended: number of files left out because their name does not follow the format
Func CampaignReadSteps()
	Local $campaigns[]
	Local $skipped = 0
	Local $files = _FileListToArrayRec($CAMPAIGN_FOLDER, '*.json', $FLTAR_FILES, $FLTAR_RECUR, $FLTAR_NOSORT, $FLTAR_FULLPATH)
	If @error Or Not IsArray($files) Then Return $campaigns
	Local $noSteps[0][5]
	For $i = 1 To $files[0]
		Local $step = ActionRecordingParseCampaignFileName(StringRegExpReplace($files[$i], '^.*\\', ''))
		If Not IsArray($step) Then
			$skipped += 1
			ContinueLoop
		EndIf
		Local $steps = $noSteps
		If MapExists($campaigns, $step[1]) Then $steps = $campaigns[$step[1]]
		Local $row = UBound($steps)
		ReDim $steps[$row + 1][5]
		$steps[$row][0] = $step[0]
		$steps[$row][1] = $step[2]
		$steps[$row][2] = $step[3]
		$steps[$row][3] = $step[4]
		$steps[$row][4] = $files[$i]
		$campaigns[$step[1]] = $steps
	Next
	Local $campaignNames = MapKeys($campaigns)
	For $i = 0 To UBound($campaignNames) - 1
		Local $sortedSteps = $campaigns[$campaignNames[$i]]
		If UBound($sortedSteps) > 1 Then _ArraySort($sortedSteps, 0, 0, 0, 0)
		$campaigns[$campaignNames[$i]] = $sortedSteps
	Next
	Return SetExtended($skipped, $campaigns)
EndFunc


;~ Steps of one campaign, an empty array when it has none
Func CampaignSteps($campaign)
	Local $campaigns = CampaignReadSteps()
	If MapExists($campaigns, $campaign) Then Return $campaigns[$campaign]
	Local $noSteps[0][5]
	Return $noSteps
EndFunc


;~ Last row of the step starting at a row: the rows of one index are next to each other
Func CampaignStepLastRow(ByRef $steps, $firstRow)
	Local $lastRow = $firstRow
	While $lastRow + 1 < UBound($steps) And $steps[$lastRow + 1][0] == $steps[$firstRow][0]
		$lastRow += 1
	WEnd
	Return $lastRow
EndFunc


;~ Recording a character plays at a step: the one made for its class and faction, else the one for every class
;~ -1 when the step has no recording for this character
Func CampaignStepRecording(ByRef $steps, $firstRow, $lastRow, $profession, $faction)
	Local $chosen = -1, $chosenScore = -1
	For $row = $firstRow To $lastRow
		If $steps[$row][1] <> 0 And $steps[$row][1] <> $profession Then ContinueLoop
		If $steps[$row][2] <> '' And $steps[$row][2] <> $faction Then ContinueLoop
		Local $score = ($steps[$row][1] <> 0 ? 2 : 0) + ($steps[$row][2] <> '' ? 1 : 0)
		If $score > $chosenScore Then
			$chosen = $row
			$chosenScore = $score
		EndIf
	Next
	Return $chosen
EndFunc


;~ Label of a step: index and name
Func CampaignStepLabel(ByRef $steps, $row)
	Return StringFormat('%04d', $steps[$row][0]) & ' ' & ChrW(0x00B7) & ' ' & $steps[$row][3]
EndFunc


;~ Setting of a campaign bot, stored with the recorder settings
Func CampaignSetting($campaign, $key, $default = '')
	Return ActionRecordingSetting('campaign ' & $campaign, $key, $default)
EndFunc


Func CampaignSetSetting($campaign, $key, $value)
	ActionRecordingSetSetting('campaign ' & $campaign, $key, $value)
EndFunc


;~ Class the campaign is played with: the chosen one, or the character's primary profession
Func CampaignProfession($campaign)
	Local $class = CampaignSetting($campaign, 'class', $CAMPAIGN_CLASS_AUTO)
	If $class <> $CAMPAIGN_CLASS_AUTO Then
		Local $profession = ActionRecordingProfessionID($class)
		If $profession > 0 Then Return $profession
	EndIf
	Return DllStructGetData(GetMyAgent(), 'Primary')
EndFunc


;~ Section of the progress file for the current character and a campaign
Func CampaignProgressSection($campaign)
	Return ($campaign_character <> '' ? $campaign_character : $character_name) & ' | ' & $campaign
EndFunc


;~ Key of a recording in the progress file: its file name, without the characters that have a meaning in ini files
Func CampaignProgressKey($filePath)
	Return StringRegExpReplace(StringRegExpReplace($filePath, '^.*[\\/]', ''), '[=;\[\]]', '-')
EndFunc


;~ Progress of the current character in a campaign: lower case key -> value.
;~ Keys: file names of the completed recordings, 'start' (index to resume from), 'profession' (class it was last played with),
;~ 'checkpoint' (last outpost reached in a written step: file|action|map|number of actions)
Func CampaignProgress($campaign)
	Local $progress[]
	Local $lines = IniReadSection($CAMPAIGN_PROGRESS_FILE, CampaignProgressSection($campaign))
	If @error Or Not IsArray($lines) Then Return $progress
	For $i = 1 To $lines[0][0]
		$progress[StringLower($lines[$i][0])] = $lines[$i][1]
	Next
	Return $progress
EndFunc


;~ Number stored in the progress of a character, 0 when it is missing
Func CampaignProgressNumber(ByRef $progress, $key)
	If Not MapExists($progress, $key) Then Return 0
	Return Number($progress[$key])
EndFunc


Func CampaignIsCompleted(ByRef $progress, $filePath)
	Return MapExists($progress, StringLower(CampaignProgressKey($filePath)))
EndFunc


Func CampaignSetProgress($campaign, $key, $value)
	If Not FileExists($CAMPAIGN_PROGRESS_FILE) Then
		; Ini files only keep accented names when they are created as UTF-16
		Local $file = FileOpen($CAMPAIGN_PROGRESS_FILE, BitOR($FO_OVERWRITE, $FO_CREATEPATH, $FO_UTF16_LE))
		If $file <> -1 Then FileClose($file)
	EndIf
	If Not IniWrite($CAMPAIGN_PROGRESS_FILE, CampaignProgressSection($campaign), $key, $value) Then Warn('Could not write ' & $CAMPAIGN_PROGRESS_FILE)
EndFunc


;~ Forget the completed steps and the step to resume from of the current character
Func CampaignClearProgress($campaign)
	IniDelete($CAMPAIGN_PROGRESS_FILE, CampaignProgressSection($campaign))
EndFunc


;~ Remember the step being played ('' for none) and show it
Func CampaignSetPlaying($filePath)
	$campaign_playing_file = $filePath
	If $gui_enabled Then RefreshCampaignPanel()
EndFunc


;~ Campaign bot: plays the steps of the campaign, from the step to resume from to the step to stop after
;~ A complete chain pauses the bot instead of starting the campaign over
Func CampaignFarm()
	If Not MapExists($campaign_farms, $farm_name) Then
		Error('Unknown campaign: ' & $farm_name)
		Return $PAUSE
	EndIf
	Local $campaign = $campaign_farms[$farm_name]
	; The character may have been changed in the game since it was chosen in the hub
	$campaign_character = GetPlayerName(GetMyAgent())
	If $campaign_character == '' Then $campaign_character = $character_name
	Local $result = CampaignPlay($campaign)
	CampaignSetPlaying('')
	If $result == $SUCCESS Then $runtime_status = 'WILL_PAUSE'
	Return $result
EndFunc


;~ Play the steps of a campaign, moving the step to resume from after each step played
Func CampaignPlay($campaign)
	Local $steps = CampaignSteps($campaign)
	Local $count = UBound($steps)
	If $count == 0 Then
		Error('No recording of ' & $campaign & ' in ' & $CAMPAIGN_FOLDER)
		Return $PAUSE
	EndIf

	Local $profession = CampaignProfession($campaign)
	Local $faction = ActionRecordingFactionName(CampaignSetting($campaign, 'faction', ''))
	Local $progress = CampaignProgress($campaign)
	Local $start = CampaignProgressNumber($progress, 'start')
	Local $stop = Number(CampaignSetting($campaign, 'stop', '0'))
	If $stop <> 0 And $stop < $start Then
		Error('The step to stop after (' & $stop & ') comes before the step to resume from (' & $start & ')')
		Return $PAUSE
	EndIf
	CampaignSetProgress($campaign, 'profession', $profession)
	Notice('Campaign ' & $campaign & ' with ' & $campaign_character & ' as ' & ActionRecordingProfessionName($profession) & ($faction == '' ? '' : ', ' & $faction & ' side') _
		& ', from step ' & ($start == 0 ? $steps[0][0] : $start) & ($stop == 0 ? ' to the end' : ' to step ' & $stop))

	Local $row = 0
	While $row < $count
		Local $index = $steps[$row][0]
		Local $lastRow = CampaignStepLastRow($steps, $row)
		Local $nextRow = $lastRow + 1
		If $stop <> 0 And $index > $stop Then ExitLoop
		If $index >= $start Then
			If $runtime_status <> 'RUNNING' Then Return $PAUSE
			Local $chosen = CampaignStepRecording($steps, $row, $lastRow, $profession, $faction)
			If $chosen == -1 Then
				Info('Step ' & $index & ': nothing to play for this character, skipped')
			Else
				Notice('Step ' & CampaignStepLabel($steps, $chosen) & ' (' & ActionRecordingCampaignSlot($steps[$chosen][1], $steps[$chosen][2]) & ')')
				CampaignSetPlaying($steps[$chosen][4])
				Local $result = CampaignStoryIsStep($steps[$chosen][4]) ? CampaignStoryPlayFile($steps[$chosen][4], $campaign) _
					: ActionPlaybackPlayFile($steps[$chosen][4], False)
				; The step to resume from stays on this one: starting again plays it again
				If $result == $FAIL Then Error('Step ' & $index & ' failed: the campaign will resume from it')
				If $result <> $SUCCESS Then Return $result
				CampaignSetProgress($campaign, CampaignProgressKey($steps[$chosen][4]), @YEAR & '-' & @MON & '-' & @MDAY & ' ' & @HOUR & ':' & @MIN)
			EndIf
			CampaignSetProgress($campaign, 'start', $nextRow < $count ? $steps[$nextRow][0] : 0)
		EndIf
		$row = $nextRow
	WEnd

	If $row >= $count Then
		CampaignSetProgress($campaign, 'start', 0)
		Notice('Campaign ' & $campaign & ' complete')
	Else
		Notice('Stopped after step ' & $stop & ': the campaign will resume from step ' & $steps[$row][0])
	EndIf
	Return $SUCCESS
EndFunc
#EndRegion Campaign

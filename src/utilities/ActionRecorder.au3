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
; Action Recorder: records everything the player does by hand, for Action Playback to replay.
;
; Two sources are combined:
; - outgoing packets (see Utils-PacketCapture.au3): every action the player sends to the server -
;   moves, skills, attacks, NPC talks, dialog choices, pickups, chests, travel, mission entry,
;   weapon sets, hero and henchman management, hero flags, item use, chat commands, ...
; - polling of the client memory: the path walked (also with the keyboard), map changes, targets,
;   skills being cast, health and energy, and the party with its builds.
; Without packet capture, skills are still detected from the skillbar, but dialogs, NPC talks,
; pickups and travel cannot be seen.
; Each kind of action (movement, builds, abilities, dialogs...) is recorded only when ticked on the
; Main tab, see $ACTION_CATEGORIES. Map changes, position and state are always recorded.
;
; File: conf/recordings/<name>_<date>.json
;   {"recording": {...start state, party, builds...},
;    "events": [ one event per line: {"t": ms, "type": ..., "map": ..., "x": ..., "y": ..., ...} ]}
#CE ===========================================================================

#include-once
#RequireAdmin
#NoTrayIcon

#include '../../lib/GWA2.au3'
#include '../../lib/GWA2_ID.au3'
#include '../../lib/JSON.au3'
#include '../../lib/Utils.au3'
#include '../../lib/Utils-Party.au3'
#include '../../lib/Utils-PacketCapture.au3'

Opt('MustDeclareVars', True)

#Region Shared with Action Playback
Global Const $ACTION_RECORDING_FORMAT = 'BotsHub action recording'
Global Const $ACTION_RECORDING_VERSION = 1
Global Const $ACTION_RECORDING_FOLDER = @ScriptDir & '\conf\recordings\'
Global Const $ACTION_RECORDING_SETTINGS_FILE = $ACTION_RECORDING_FOLDER & 'settings.ini'
; Kinds of actions: each one is recorded and replayed or not, as ticked on the Main tab. [key, label, tooltip]
; Map changes, the position and the state of the player are always recorded.
Global Const $ACTION_CATEGORIES[][] = [ _
	['movement',	'Movement',					'The path walked, with the mouse or the keyboard'], _
	['builds',		'Builds',					'Skill bars and attributes of the player and the heroes:' & @CRLF & 'Playback loads them in the start outpost'], _
	['party',		'Heroes and henchmen',		'Heroes and henchmen added or kicked, party left:' & @CRLF & 'Playback also sets up the recorded heroes in the start outpost'], _
	['abilities',	'Abilities and attacks',	'Skills of the player and of the heroes with their targets, attacks, called targets'], _
	['npcs',		'NPC talks, signposts',		'Talking to NPCs, going to signposts, following players'], _
	['dialogs',		'Dialogs',					'Dialog choices'], _
	['pickups',		'Pickups and chests',		'Items picked up, chests opened'], _
	['travel',		'Travel and missions',		'Travel, district changes, entering missions, returning to the outpost,' & @CRLF & 'normal/hard mode, skipped cinematics'], _
	['flags',		'Hero flags, behaviour',	'Hero flags, behaviours, locked targets, hero skills switched off'], _
	['items',		'Items',					'Items used or equipped, buffs dropped'], _
	['weapons',		'Weapon sets',				'Weapon set swaps'], _
	['chat',		'Chat commands',			'Chat: Playback only repeats commands such as /resign or /stuck'] _
]

; How a playback is complete. [key, label]
Global Const $ACTION_COMPLETION_END = 'end'
Global Const $ACTION_COMPLETION_MAP = 'map'
Global Const $ACTION_COMPLETION_VANQUISH = 'vanquish'
Global Const $ACTION_COMPLETIONS[][] = [ _
	[$ACTION_COMPLETION_END,		'End of the recording'], _
	[$ACTION_COMPLETION_MAP,		'Final map reached'], _
	[$ACTION_COMPLETION_VANQUISH,	'Map vanquished'] _
]

; Campaign steps: recordings named <index>_<campaign>_<class or faction>_<name>.json, read from src/campaign by the Campaign bots
; Steps every character plays have 'All' as class (or no class part at all), steps of one faction its name
Global Const $CAMPAIGN_NAMES[] = ['Prophecies', 'Factions', 'Nightfall', 'EotN']
Global Const $CAMPAIGN_GENERIC = 'All'
Global Const $CAMPAIGN_FACTIONS[] = ['Kurzick', 'Luxon']
; Profession names, by profession ID
Global Const $CAMPAIGN_PROFESSIONS[] = ['', 'Warrior', 'Ranger', 'Monk', 'Necromancer', 'Mesmer', 'Elementalist', 'Assassin', 'Ritualist', 'Paragon', 'Dervish']


;~ Setting of the recorder or of the playback, stored next to the recordings
Func ActionRecordingSetting($section, $key, $default = '')
	Return IniRead($ACTION_RECORDING_SETTINGS_FILE, $section, $key, $default)
EndFunc


Func ActionRecordingSetSetting($section, $key, $value)
	DirCreate($ACTION_RECORDING_FOLDER)
	IniWrite($ACTION_RECORDING_SETTINGS_FILE, $section, $key, $value)
EndFunc


;~ Kind of action of an event, '' for the events that are always recorded (map changes, state, raw packets...)
Func ActionRecordingCategory($type)
	Switch $type
		Case 'pos', 'move'
			Return 'movement'
		Case 'party', 'build_change'
			Return 'builds'
		Case 'hero_add', 'hero_kick', 'henchman_add', 'henchman_kick', 'leave_party'
			Return 'party'
		Case 'skill', 'hero_skill', 'attack', 'call_target', 'cancel', 'cast', 'target'
			Return 'abilities'
		Case 'npc', 'follow', 'signpost'
			Return 'npcs'
		Case 'dialog'
			Return 'dialogs'
		Case 'pickup', 'open_chest'
			Return 'pickups'
		Case 'travel', 'enter_mission', 'enter_foreign_mission', 'return_outpost', 'difficulty', 'skip_cinematic'
			Return 'travel'
		Case 'hero_flag', 'flag_all', 'hero_behavior', 'hero_lock_target', 'hero_skill_toggle'
			Return 'flags'
		Case 'item_use', 'item_equip', 'drop_buff'
			Return 'items'
		Case 'weapon_set'
			Return 'weapons'
		Case 'chat'
			Return 'chat'
	EndSwitch
	Return ''
EndFunc


;~ Ticked kinds of actions of the recorder or of the playback: category -> True/False (all ticked by default)
Func ActionRecordingCategories($section)
	Local $categories[]
	For $i = 0 To UBound($ACTION_CATEGORIES) - 1
		$categories[$ACTION_CATEGORIES[$i][0]] = ActionRecordingSetting($section, $ACTION_CATEGORIES[$i][0], '1') <> '0'
	Next
	Return $categories
EndFunc


;~ Kinds of actions a recording contains
;~ Recordings made before the checkboxes have a farm type instead: without builds, abilities were not recorded
Func ActionRecordingRecordedCategories($header)
	Local $recorded = ActionValue($header, 'recorded', Null)
	Local $categories[]
	For $i = 0 To UBound($ACTION_CATEGORIES) - 1
		Local $key = $ACTION_CATEGORIES[$i][0]
		If IsMap($recorded) Then
			$categories[$key] = ActionValue($recorded, $key, True) == True
		Else
			$categories[$key] = Not ($key == 'abilities' And ActionValue($header, 'farm_type', '') == 'no_builds')
		EndIf
	Next
	Return $categories
EndFunc


;~ Whether a recording is meant to be replayed killing the foes on the way
;~ Recordings made before this setting: the ones without builds were played that way
Func ActionRecordingKillFoes($header)
	If IsMap($header) And MapExists($header, 'kill_foes') Then Return $header['kill_foes'] == True
	Return ActionValue($header, 'farm_type', '') == 'no_builds'
EndFunc


;~ Labels of the ticked (or unticked) kinds of actions, comma separated
Func ActionRecordingCategoryLabels($categories, $ticked = True)
	Local $text = ''
	For $i = 0 To UBound($ACTION_CATEGORIES) - 1
		If ActionValue($categories, $ACTION_CATEGORIES[$i][0], False) <> $ticked Then ContinueLoop
		$text &= ($text == '' ? '' : ', ') & $ACTION_CATEGORIES[$i][1]
	Next
	Return $text == '' ? 'none' : $text
EndFunc


;~ Completion chosen for the playback
Func ActionRecordingCompletion()
	Local $completion = ActionRecordingSetting('playback', 'completion', $ACTION_COMPLETION_END)
	For $i = 0 To UBound($ACTION_COMPLETIONS) - 1
		If $ACTION_COMPLETIONS[$i][0] == $completion Then Return $completion
	Next
	Return $ACTION_COMPLETION_END
EndFunc


Func ActionRecordingCompletionLabel($completion)
	For $i = 0 To UBound($ACTION_COMPLETIONS) - 1
		If $ACTION_COMPLETIONS[$i][0] == $completion Then Return $ACTION_COMPLETIONS[$i][1]
	Next
	Return $ACTION_COMPLETIONS[0][1]
EndFunc


;~ Recording files, newest first
Func ActionRecordingList()
	Local $files[0]
	Local $search = FileFindFirstFile($ACTION_RECORDING_FOLDER & '*.json')
	If $search == -1 Then Return $files
	Local $names[0][2]
	While True
		Local $file = FileFindNextFile($search)
		If @error Then ExitLoop
		Local $index = UBound($names)
		ReDim $names[$index + 1][2]
		$names[$index][0] = $file
		$names[$index][1] = FileGetTime($ACTION_RECORDING_FOLDER & $file, $FT_MODIFIED, $FT_STRING)
	WEnd
	FileClose($search)
	If UBound($names) == 0 Then Return $files
	_ArraySort($names, 1, 0, 0, 1)
	ReDim $files[UBound($names)]
	For $i = 0 To UBound($names) - 1
		$files[$i] = $names[$i][0]
	Next
	Return $files
EndFunc


;~ Hero index (1-7) of a hero agent, 0 if the agent is not one of our heroes
Func ActionRecordingHeroIndex($agentID)
	If $agentID == 0 Then Return 0
	Local $heroIndex = GetHeroNumberByAgentID($agentID)
	Return $heroIndex == Null ? 0 : $heroIndex
EndFunc


;~ Slot (1-8) of a skill on a skillbar, 0 when the skill is not on it
Func ActionRecordingSkillSlot($skillID, $heroIndex = 0)
	If $skillID == 0 Then Return 0
	Local $skillbar = GetSkillbar($heroIndex)
	For $slot = 1 To 8
		If DllStructGetData($skillbar, 'SkillID' & $slot) == $skillID Then Return $slot
	Next
	Return 0
EndFunc


;~ Player and heroes, with professions, build codes and skillbars
Func ActionRecordingPartySnapshot()
	Local $party[]
	Local $professions = PartyPrimaryAndSecondary(0)
	$party['player_primary'] = $professions[0]
	$party['player_secondary'] = $professions[1]
	$party['player_build'] = PartyBuildCode(0, PartyAttributeTable(0))
	$party['player_skills'] = ActionRecordingSkillIDs(0)
	$party['party_size'] = GetPartySize()
	Local $heroCount = GetHeroCount()
	Local $heroes[$heroCount]
	For $heroIndex = 1 To $heroCount
		Local $hero[]
		Local $heroID = PartyHeroCatalogID($heroIndex)
		$hero['index'] = $heroIndex
		$hero['hero_id'] = $heroID
		$hero['name'] = PartyHeroName($heroID)
		$hero['build'] = PartyBuildCode($heroIndex, PartyAttributeTable($heroIndex))
		$hero['skills'] = ActionRecordingSkillIDs($heroIndex)
		$heroes[$heroIndex - 1] = $hero
	Next
	$party['heroes'] = $heroes
	Return $party
EndFunc


Func ActionRecordingSkillIDs($heroIndex)
	Local $skills[8]
	Local $skillbar = GetSkillbar($heroIndex)
	For $slot = 1 To 8
		$skills[$slot - 1] = DllStructGetData($skillbar, 'SkillID' & $slot)
	Next
	Return $skills
EndFunc


;~ Map name, or the map ID when unknown
Func ActionRecordingMapName($mapID)
	If $mapID > 0 And $mapID < UBound($MAP_NAMES_FROM_IDS) And $MAP_NAMES_FROM_IDS[$mapID] <> '' Then Return $MAP_NAMES_FROM_IDS[$mapID]
	Return 'map ' & $mapID
EndFunc


;~ Value of an optional key of a map
Func ActionValue(ByRef $map, $key, $default = 0)
	If Not IsMap($map) Or Not MapExists($map, $key) Then Return $default
	Return $map[$key]
EndFunc


;~ Header of a recording file (its first line), or the text to show when it has none
Func ActionRecordingReadHeader($filePath)
	Local $file = FileOpen($filePath, $FO_READ + $FO_UTF8)
	If $file == -1 Then Return 'Cannot open the recording.'
	Local $line = FileReadLine($file)
	FileClose($file)
	If StringLeft($line, 14) <> '{"recording": ' Then Return 'Not an action recording.'
	If StringRight($line, 1) == ',' Then $line = StringTrimRight($line, 1)
	Local $header = _JSON_Parse(StringTrimLeft($line, 14))
	If Not IsMap($header) Then Return 'Not an action recording.'
	Return $header
EndFunc


;~ Campaign name of a file name part: the known campaigns and their usual short names, anything else as it is
Func ActionRecordingCampaignName($text)
	For $campaign In $CAMPAIGN_NAMES
		If $text = $campaign Then Return $campaign
	Next
	Switch $text
		Case 'Proph', 'Prophecy'
			Return 'Prophecies'
		Case 'Fact', 'Faction'
			Return 'Factions'
		Case 'NF'
			Return 'Nightfall'
		Case 'Eye', 'GWEN'
			Return 'EotN'
	EndSwitch
	Return $text
EndFunc


;~ Profession ID of a file name part, 0 when it is not a profession name
;~ Only full names: short names such as War or Sin are also the first word of quest names
Func ActionRecordingProfessionID($text)
	For $id = 1 To UBound($CAMPAIGN_PROFESSIONS) - 1
		If $text = $CAMPAIGN_PROFESSIONS[$id] Then Return $id
	Next
	Return 0
EndFunc


;~ Name of a profession ID, $CAMPAIGN_GENERIC for 0 (every class)
Func ActionRecordingProfessionName($id)
	If $id < 1 Or $id >= UBound($CAMPAIGN_PROFESSIONS) Then Return $CAMPAIGN_GENERIC
	Return $CAMPAIGN_PROFESSIONS[$id]
EndFunc


;~ Faction of a file name part, '' when it is not a faction
Func ActionRecordingFactionName($text)
	For $faction In $CAMPAIGN_FACTIONS
		If $text = $faction Then Return $faction
	Next
	Return ''
EndFunc


;~ Class and faction part of a file name: 'All', a class, a faction, or a class and a faction joined by '-' (Warrior-Kurzick)
;~ False when the part is something else, such as the first word of the name
Func ActionRecordingParseCampaignSlot($slot, ByRef $profession, ByRef $faction)
	Local $foundProfession = 0, $foundFaction = ''
	Local $parts = StringSplit($slot, '-', $STR_NOCOUNT)
	For $part In $parts
		If $part = $CAMPAIGN_GENERIC Or $part = 'Any' Or $part = 'Generic' Then ContinueLoop
		Local $id = ActionRecordingProfessionID($part)
		If $id > 0 Then
			$foundProfession = $id
			ContinueLoop
		EndIf
		Local $factionName = ActionRecordingFactionName($part)
		If $factionName == '' Then Return False
		$foundFaction = $factionName
	Next
	$profession = $foundProfession
	$faction = $foundFaction
	Return True
EndFunc


;~ Class and faction part of a file name, $CAMPAIGN_GENERIC when the step is played by every character
Func ActionRecordingCampaignSlot($profession, $faction)
	Local $slot = $profession > 0 ? ActionRecordingProfessionName($profession) : ''
	If $faction <> '' Then $slot = $slot == '' ? $faction : $slot & '-' & $faction
	Return $slot == '' ? $CAMPAIGN_GENERIC : $slot
EndFunc


;~ File name (without extension) of a campaign step: <index>_<campaign>_<class or faction>_<name>
Func ActionRecordingCampaignFileName($index, $campaign, $profession, $faction, $name)
	Return StringFormat('%04d', $index) & '_' & $campaign & '_' & ActionRecordingCampaignSlot($profession, $faction) & '_' & $name
EndFunc


;~ Parts of a campaign step file name: [index, campaign, profession ID (0: every class), faction ('': every faction), name]
;~ Null when the file name does not start with an index and a campaign. The class or faction part can be left out.
Func ActionRecordingParseCampaignFileName($fileName)
	Local $baseName = StringRegExpReplace($fileName, '(?i)\.json$', '')
	Local $parts = StringSplit($baseName, '_')
	If $parts[0] < 2 Or Not StringRegExp($parts[1], '^\d+$') Or $parts[2] == '' Then Return Null
	Local $profession = 0, $faction = ''
	Local $nameStart = 3
	If $parts[0] >= 3 And ActionRecordingParseCampaignSlot($parts[3], $profession, $faction) Then $nameStart = 4
	Local $name = ''
	For $i = $nameStart To $parts[0]
		If $parts[$i] == '' Then ContinueLoop
		$name &= ($name == '' ? '' : ' ') & $parts[$i]
	Next
	If $name == '' Then $name = 'Step ' & Number($parts[1])
	Local $step[5] = [Number($parts[1]), ActionRecordingCampaignName($parts[2]), $profession, $faction, $name]
	Return $step
EndFunc


;~ Text describing an action in the console, '' for the ones not worth showing while recording
Func ActionRecordingEventText($event)
	Local $text = ''
	Switch $event['type']
		Case 'map'
			$text = 'Map: ' & $event['map_name']
		Case 'skill'
			$text = 'Skill ' & $event['slot'] & ' (' & $event['skill'] & ') on ' & ActionRecordingTargetText($event)
		Case 'hero_skill'
			$text = 'Hero ' & $event['hero'] & ' skill ' & $event['slot'] & ' on ' & ActionRecordingTargetText($event)
		Case 'npc'
			$text = 'Talk to ' & ActionRecordingTargetText($event)
		Case 'dialog'
			$text = 'Dialog ' & $event['hex']
		Case 'pickup'
			$text = 'Pick up ' & ActionRecordingTargetText($event)
		Case 'signpost'
			$text = 'Go to signpost ' & ActionRecordingTargetText($event)
		Case 'open_chest'
			$text = 'Open chest'
		Case 'travel'
			$text = 'Travel to ' & $event['to_map_name']
		Case 'enter_mission', 'enter_foreign_mission', 'return_outpost', 'skip_cinematic', 'leave_party'
			$text = StringReplace($event['type'], '_', ' ')
		Case 'weapon_set'
			$text = 'Weapon set ' & $event['set']
		Case 'difficulty'
			$text = $event['mode'] == $ID_HARD_MODE ? 'Hard mode' : 'Normal mode'
		Case 'hero_add', 'hero_kick'
			$text = StringReplace($event['type'], '_', ' ') & ' ' & ActionValue($event, 'name', $event['hero_id'])
		Case 'henchman_add', 'henchman_kick'
			$text = StringReplace($event['type'], '_', ' ') & ' ' & ActionRecordingTargetText($event)
		Case 'hero_flag', 'flag_all'
			$text = ($event['type'] == 'flag_all' ? 'Flag all' : 'Flag hero ' & $event['hero']) _
				& ($event['clear'] ? ' cleared' : ' at (' & $event['to_x'] & ', ' & $event['to_y'] & ')')
		Case 'item_use'
			$text = 'Use item ' & ActionValue($event, 'item_model', '?')
		Case 'chat'
			$text = 'Chat ' & $event['channel'] & $event['text']
		Case 'build_change'
			$text = 'Build changed'
	EndSwitch
	Return $text
EndFunc


Func ActionRecordingTargetText($event)
	Switch ActionValue($event, 'target_kind', 'none')
		Case 'none'
			Return 'no target'
		Case 'self'
			Return 'self'
		Case 'hero'
			Return 'hero ' & $event['target_hero']
		Case 'player'
			Return ActionValue($event, 'target_name', 'player')
		Case Else
			Return $event['target_kind'] & ' ' & ActionValue($event, 'target_model', '?')
	EndSwitch
EndFunc
#EndRegion Shared with Action Playback


#Region Recorder
Global Const $ACTION_RECORDER_INFORMATIONS = 'Records everything you do by hand, so that Action Playback can do it again.' & @CRLF _
	& '- Tick on the Main tab what to record and give the recording a name, then press Start and play.' & @CRLF _
	& '- Kill foes on the way: Playback will kill every foe in aggro range with skills 1 to 8, like the vanquish bots.' & @CRLF _
	& '- Press Pause (Pausing after run) to end the recording. The file is saved every few seconds anyway.' & @CRLF _
	& 'Can be recorded: movement (mouse and keyboard), builds, heroes and henchmen, abilities and attacks,' & @CRLF _
	& 'NPC talks and signposts, dialogs, pickups and chests, travel and missions, hero flags and behaviours,' & @CRLF _
	& 'items, weapon sets, chat commands.' & @CRLF _
	& 'Always recorded: map changes, position, health and energy, whether the map is vanquished at the end,' & @CRLF _
	& 'and every other packet the client sends (kept raw for later analysis).' & @CRLF _
	& 'Recordings are stored in conf/recordings. Moved to a src folder (farms, missions, runs...), a recording becomes a bot of that category.' & @CRLF _
	& 'Campaign steps: choose a campaign, the class or faction the step is for (none: every class) and its index.' & @CRLF _
	& 'The file is then named <index>_<campaign>_<class or faction>_<name>.json: move it to src/campaign for the Campaign bots.'
Global Const $ACTION_RECORDER_DURATION = 30 * 60 * 1000
Global Const $ACTION_RECORDER_TICK_MS = 40
Global Const $ACTION_RECORDER_PATH_STEP = 150
Global Const $ACTION_RECORDER_PATH_STOP_STEP = 25
Global Const $ACTION_RECORDER_STATE_INTERVAL_MS = 2000
Global Const $ACTION_RECORDER_SAVE_INTERVAL_MS = 5000
Global Const $ACTION_RECORDER_RAW_PACKET_INTERVAL_MS = 250
Global Const $ACTION_RECORDER_FLAG_CLEARED = 0x7F800000

; Packets that carry no player action
Global Const $ACTION_RECORDER_IGNORED_HEADERS[] = [$HEADER_PING_REPLY, $HEADER_HEARTBEAT, $HEADER_PING_REQUEST, _
	$HEADER_INSTANCE_LOAD_REQUEST_SPAWN, $HEADER_INSTANCE_LOAD_REQUEST_PLAYERS, $HEADER_INSTANCE_LOAD_REQUEST_ITEMS]

Global $action_recorder_file = ''
Global $action_recorder_header = Null
Global $action_recorder_lines[0]
Global $action_recorder_line_count = 0
Global $action_recorder_counts[]
Global $action_recorder_timer = Null
Global $action_recorder_capture = False
; Kinds of actions ticked for recording: category -> True/False
Global $action_recorder_categories[]
Global $action_recorder_map = -1
Global $action_recorder_x = 0
Global $action_recorder_y = 0
Global $action_recorder_path_x = 0
Global $action_recorder_path_y = 0
Global $action_recorder_target = -1
Global $action_recorder_casting = 0
Global $action_recorder_recharges[9]
Global $action_recorder_last_state = 0
Global $action_recorder_last_save = 0
Global $action_recorder_snapshot_due = 0
Global $action_recorder_raw_times[]
; Function that gets the events instead of the file, for bots that record what they do. Null for none
Global $action_recorder_listener = Null


;~ Recorder bot: records until the bot is paused
Func ActionRecorderFarm()
	If Not ActionRecorderStart() Then Return $PAUSE
	While $runtime_status == 'RUNNING'
		ActionRecorderTick()
		Sleep($ACTION_RECORDER_TICK_MS)
	WEnd
	ActionRecorderStop()
	Return $PAUSE
EndFunc


;~ Open a new recording: start state, party and builds
Func ActionRecorderStart()
	$action_recorder_categories = ActionRecordingCategories('recorder')
	Local $name = ActionRecorderName()
	Local $campaignStep = ActionRecorderCampaignStep()
	Local $baseName = ActionRecorderFileBaseName()
	; Campaign steps keep their exact name, which the Campaign bots read: a date is only added not to overwrite an older take
	If Not IsArray($campaignStep) Then
		$baseName &= '_' & @YEAR & @MON & @MDAY & '_' & @HOUR & @MIN & @SEC
	ElseIf FileExists($ACTION_RECORDING_FOLDER & $baseName & '.json') Then
		$baseName &= '-' & @YEAR & @MON & @MDAY & @HOUR & @MIN & @SEC
	EndIf
	Local $fileName = $baseName & '.json'
	$action_recorder_file = $ACTION_RECORDING_FOLDER & $fileName
	DirCreate($ACTION_RECORDING_FOLDER)

	ActionRecorderPrepare($name, $campaignStep, ActionRecordingSetting('recorder', 'kill_foes', '0') == '1')
	Local $header = $action_recorder_header
	Local $start = $header['start']
	If Not $action_recorder_capture Then
		Warn('Packet capture unavailable: ' & $packet_capture_error)
		Warn('Recording path, maps, targets and skills only: dialogs, NPC talks, pickups and travel cannot be seen')
	EndIf

	If Not ActionRecorderSave() Then
		Error('Cannot write ' & $action_recorder_file)
		PacketCaptureStop()
		Return False
	EndIf
	Notice('Recording to ' & $fileName)
	If IsArray($campaignStep) Then Info('Campaign step ' & $campaignStep[0] & ' of ' & $campaignStep[1] & ', for ' _
		& ($campaignStep[2] > 0 ? 'the ' & ActionRecordingProfessionName($campaignStep[2]) & 's' : 'every class') _
		& ($campaignStep[3] == '' ? '' : ', ' & $campaignStep[3] & ' side') & ': move it to src/campaign when it is done')
	Info('Recording: ' & ActionRecordingCategoryLabels($action_recorder_categories))
	If ActionRecordingCategoryLabels($action_recorder_categories, False) <> 'none' Then _
		Info('Not recording: ' & ActionRecordingCategoryLabels($action_recorder_categories, False))
	If $header['kill_foes'] Then Info('Playback will kill the foes on the way with skills 1 to 8')
	Info('Start: ' & $start['map_name'] & ' (' & $start['x'] & ', ' & $start['y'] & ')' & ($start['hard_mode'] ? ', hard mode' : '') _
		& ', ' & GetHeroCount() & ' hero(es)')
	Info('Play now. Pause the bot to end the recording.')
	Return True
EndFunc


;~ Forget the last recording, describe where this one starts and capture the packets
Func ActionRecorderPrepare($name, $campaignStep, $killFoes)
	$action_recorder_timer = TimerInit()
	ReDim $action_recorder_lines[256]
	$action_recorder_line_count = 0
	Local $noCounts[]
	$action_recorder_counts = $noCounts
	Local $noRawTimes[]
	$action_recorder_raw_times = $noRawTimes
	$action_recorder_map = GetMapID()
	$action_recorder_target = -1
	$action_recorder_casting = 0
	$action_recorder_last_state = 0
	$action_recorder_last_save = 0
	$action_recorder_snapshot_due = 0
	ActionRecorderReadPosition()
	$action_recorder_path_x = $action_recorder_x
	$action_recorder_path_y = $action_recorder_y
	ActionRecorderReadRecharges()

	Local $start[]
	$start['map'] = $action_recorder_map
	$start['map_name'] = ActionRecordingMapName($action_recorder_map)
	$start['map_type'] = GetMapType()
	$start['district'] = GetDistrict()
	$start['region'] = GetRegion()
	$start['hard_mode'] = GetIsHardMode() == True
	$start['x'] = $action_recorder_x
	$start['y'] = $action_recorder_y

	Local $header[]
	$header['format'] = $ACTION_RECORDING_FORMAT
	$header['version'] = $ACTION_RECORDING_VERSION
	$header['name'] = $name
	$header['recorded'] = $action_recorder_categories
	; Not used while recording: Playback picks it up with the recording
	$header['kill_foes'] = $killFoes
	If IsArray($campaignStep) Then
		Local $campaign[]
		$campaign['index'] = $campaignStep[0]
		$campaign['campaign'] = $campaignStep[1]
		$campaign['class'] = $campaignStep[2] > 0 ? ActionRecordingProfessionName($campaignStep[2]) : ''
		$campaign['faction'] = $campaignStep[3]
		$header['campaign'] = $campaign
	EndIf
	$header['created'] = @YEAR & '-' & @MON & '-' & @MDAY & ' ' & @HOUR & ':' & @MIN & ':' & @SEC
	$header['start'] = $start
	$header['party'] = ActionRecordingPartySnapshot()
	$action_recorder_header = $header

	$action_recorder_capture = PacketCaptureStart()
	$action_recorder_header['packet_capture'] = $action_recorder_capture
EndFunc


;~ Name typed for the recording
Func ActionRecorderName()
	Local $name = StringStripWS(ActionRecordingSetting('recorder', 'name', ''), 3)
	Return $name == '' ? 'recording' : $name
EndFunc


;~ Campaign step the recorder is set to record: [index, campaign, profession ID (0: every class), faction, name], Null when no campaign is chosen
Func ActionRecorderCampaignStep()
	Local $campaign = ActionRecordingSetting('recorder', 'campaign', '')
	If $campaign == '' Then Return Null
	Local $index = Int(ActionRecordingSetting('recorder', 'index', '1'))
	If $index < 1 Then $index = 1
	Local $profession = ActionRecordingProfessionID(ActionRecordingSetting('recorder', 'class', ''))
	Local $faction = ActionRecordingFactionName(ActionRecordingSetting('recorder', 'faction', ''))
	Local $step[5] = [$index, $campaign, $profession, $faction, ActionRecorderName()]
	Return $step
EndFunc


;~ File name of the next recording, without extension and without the date added to ordinary recordings
Func ActionRecorderFileBaseName()
	Local $step = ActionRecorderCampaignStep()
	Local $baseName = ActionRecorderName()
	If IsArray($step) Then $baseName = ActionRecordingCampaignFileName($step[0], $step[1], $step[2], $step[3], $step[4])
	Return StringRegExpReplace($baseName, '[\\/:*?"<>|]', '_')
EndFunc


;~ Close the recording
Func ActionRecorderStop()
	ActionRecorderTick()
	PacketCaptureStop()
	Local $event = ActionRecorderEvent('stop')
	; Playback fails when it ends without vanquishing a map the recording vanquished
	$event['vanquished'] = GetMapType() == $ID_EXPLORABLE And GetIsHardMode() == True And GetAreaVanquished()
	ActionRecorderAdd($event)
	$action_recorder_header['vanquished'] = $event['vanquished']
	If $event['vanquished'] Then Info('The map is vanquished: Playback will check that it vanquishes it too')
	ActionRecorderSave()
	Notice('Recording saved: ' & $action_recorder_line_count & ' events in ' & ConvertTimeToMinutesString(ActionRecorderNow()))
	Info(ActionRecorderSummary())
	If $packet_capture_lost > 0 Then Warn($packet_capture_lost & ' packet(s) were sent faster than they could be read and are missing')
	Info('File: ' & $action_recorder_file)
EndFunc


;~ One polling cycle
Func ActionRecorderTick()
	Local $mapID = GetMapID()
	Local $loaded = $mapID <> 0 And GetMyID() <> 0 And GetAgentExists(GetMyID())

	; Packets are read even while loading: travel and mission entry happen right before it
	If $action_recorder_capture Then
		For $packet In PacketCaptureRead()
			ActionRecorderPacket($packet)
		Next
	EndIf
	If Not $loaded Then Return

	If $mapID <> $action_recorder_map Then
		$action_recorder_map = $mapID
		ActionRecorderReadPosition()
		Local $mapEvent = ActionRecorderEvent('map')
		$mapEvent['map_name'] = ActionRecordingMapName($mapID)
		$mapEvent['map_type'] = GetMapType()
		$mapEvent['district'] = GetDistrict()
		$mapEvent['region'] = GetRegion()
		$mapEvent['hard_mode'] = GetIsHardMode() == True
		ActionRecorderAdd($mapEvent)
		$action_recorder_path_x = $action_recorder_x
		$action_recorder_path_y = $action_recorder_y
		$action_recorder_target = -1
		$action_recorder_casting = 0
		ActionRecorderReadRecharges()
		$action_recorder_snapshot_due = ActionRecorderNow() + 1500
	EndIf

	ActionRecorderReadPosition()
	ActionRecorderPath()
	If ActionValue($action_recorder_categories, 'abilities', True) Then
		ActionRecorderSkills()
		ActionRecorderTarget()
	EndIf

	Local $now = ActionRecorderNow()
	; The listener saves when it wants, and has no use for the state of the party
	If IsFunc($action_recorder_listener) Then Return
	If $action_recorder_snapshot_due <> 0 And $now >= $action_recorder_snapshot_due Then
		$action_recorder_snapshot_due = 0
		Local $partyEvent = ActionRecorderEvent('party')
		$partyEvent['party'] = ActionRecordingPartySnapshot()
		ActionRecorderAdd($partyEvent)
	EndIf
	If $now - $action_recorder_last_state >= $ACTION_RECORDER_STATE_INTERVAL_MS Then
		$action_recorder_last_state = $now
		ActionRecorderState()
	EndIf
	If $now - $action_recorder_last_save >= $ACTION_RECORDER_SAVE_INTERVAL_MS Then
		$action_recorder_last_save = $now
		ActionRecorderSave()
	EndIf
EndFunc


;~ Path walked: a point every few steps, and where the player stops
Func ActionRecorderPath()
	Local $distance = ComputeDistance($action_recorder_x, $action_recorder_y, $action_recorder_path_x, $action_recorder_path_y)
	If $distance < $ACTION_RECORDER_PATH_STOP_STEP Then Return
	If $distance < $ACTION_RECORDER_PATH_STEP And IsPlayerMoving() Then Return
	ActionRecorderAdd(ActionRecorderEvent('pos'))
	$action_recorder_path_x = $action_recorder_x
	$action_recorder_path_y = $action_recorder_y
EndFunc


;~ Skills: the casting skill of the player, and recharges starting (instant skills are never seen casting)
;~ With packet capture they are only observations ('cast'), without it they become the replayed 'skill' events
Func ActionRecorderSkills()
	Local $me = GetMyAgent()
	Local $casting = DllStructGetData($me, 'Skill')
	Local $skillbar = GetSkillbar()
	Local $seenSlot = 0
	If $casting <> $action_recorder_casting Then
		$action_recorder_casting = $casting
		If $casting <> 0 Then
			$seenSlot = ActionRecordingSkillSlot($casting)
			ActionRecorderObservedSkill($seenSlot, $casting, 'casting')
		EndIf
	EndIf
	For $slot = 1 To 8
		Local $recharge = DllStructGetData($skillbar, 'Recharge' & $slot)
		Local $wasReady = $action_recorder_recharges[$slot] == 0
		$action_recorder_recharges[$slot] = $recharge
		If $wasReady And $recharge <> 0 And $slot <> $seenSlot Then
			; A cast that started earlier already produced its event when it began
			If DllStructGetData($skillbar, 'SkillID' & $slot) == $casting And $casting <> 0 Then ContinueLoop
			ActionRecorderObservedSkill($slot, DllStructGetData($skillbar, 'SkillID' & $slot), 'recharge')
		EndIf
	Next
EndFunc


Func ActionRecorderObservedSkill($slot, $skillID, $source)
	Local $event = ActionRecorderEvent($action_recorder_capture ? 'cast' : 'skill')
	$event['slot'] = $slot
	$event['skill'] = $skillID
	$event['source'] = $source
	ActionRecorderDescribeAgent($event, GetCurrentTargetID())
	ActionRecorderAdd($event)
EndFunc


Func ActionRecorderReadRecharges()
	Local $skillbar = GetSkillbar()
	For $slot = 1 To 8
		$action_recorder_recharges[$slot] = DllStructGetData($skillbar, 'Recharge' & $slot)
	Next
EndFunc


;~ Target changes
Func ActionRecorderTarget()
	Local $targetID = GetCurrentTargetID()
	If $targetID == $action_recorder_target Then Return
	$action_recorder_target = $targetID
	Local $event = ActionRecorderEvent('target')
	ActionRecorderDescribeAgent($event, $targetID)
	ActionRecorderAdd($event)
EndFunc


;~ Health, energy and target, every few seconds
Func ActionRecorderState()
	Local $me = GetMyAgent()
	Local $event = ActionRecorderEvent('state')
	$event['hp'] = Round(DllStructGetData($me, 'HealthPercent') * 100, 1)
	$event['energy'] = Round(GetEnergy($me), 1)
	$event['dead'] = GetIsDead($me)
	$event['target'] = GetCurrentTargetID()
	$event['party_size'] = GetPartySize()
	ActionRecorderAdd($event)
EndFunc


;~ Turn an outgoing packet into an event
Func ActionRecorderPacket($packet)
	Local $header = $packet['header']
	For $ignored In $ACTION_RECORDER_IGNORED_HEADERS
		If $header == $ignored Then Return
	Next
	; Unticked kinds of actions are left out in ActionRecorderAdd
	Local $data = $packet['data']
	Local $event = Null

	Switch $header
		Case $HEADER_MOVE_TO_COORD
			$event = ActionRecorderEvent('move')
			$event['to_x'] = Round(PacketF32($data, 4))
			$event['to_y'] = Round(PacketF32($data, 8))
		Case $HEADER_USE_SKILL
			$event = ActionRecorderSkillPacket($data)
		Case $HEADER_USE_HERO_SKILL
			$event = ActionRecorderHeroSkillPacket($data)
		Case $HEADER_ACTION_ATTACK
			$event = ActionRecorderAgentEvent('attack', $data, 4)
			$event['call'] = PacketU32($data, 8)
		Case $HEADER_CALL_TARGET
			$event = ActionRecorderAgentEvent('call_target', $data, 8)
			$event['call_type'] = PacketU32($data, 4)
		Case $HEADER_ACTION_CANCEL
			$event = ActionRecorderEvent('cancel')
		Case $HEADER_INTERACT_NPC
			$event = ActionRecorderAgentEvent('npc', $data, 4)
		Case $HEADER_INTERACT_PLAYER
			$event = ActionRecorderAgentEvent('follow', $data, 4)
		Case $HEADER_SIGNPOST_RUN
			$event = ActionRecorderAgentEvent('signpost', $data, 4)
		Case $HEADER_ITEM_INTERACT
			$event = ActionRecorderAgentEvent('pickup', $data, 4)
		Case $HEADER_OPEN_CHEST
			$event = ActionRecorderEvent('open_chest')
			$event['value'] = PacketU32($data, 4)
		Case $HEADER_DIALOG_SEND
			$event = ActionRecorderEvent('dialog')
			$event['id'] = PacketU32($data, 4)
			$event['hex'] = '0x' & Hex($event['id'], 8)
		Case $HEADER_MAP_TRAVEL
			$event = ActionRecorderEvent('travel')
			$event['to_map'] = PacketU32($data, 4)
			$event['to_map_name'] = ActionRecordingMapName($event['to_map'])
			$event['region'] = PacketU32($data, 8)
			$event['district'] = PacketU32($data, 12)
			$event['language'] = PacketU32($data, 16)
		Case $HEADER_PARTY_ENTER_CHALLENGE
			$event = ActionRecorderEvent('enter_mission')
		Case $HEADER_PARTY_ENTER_FOREIGN_MISSION
			$event = ActionRecorderEvent('enter_foreign_mission')
		Case $HEADER_PARTY_RETURN_TO_OUTPOST
			$event = ActionRecorderEvent('return_outpost')
		Case $HEADER_PARTY_LEAVE
			$event = ActionRecorderEvent('leave_party')
		Case $HEADER_SWITCH_SET
			$event = ActionRecorderEvent('weapon_set')
			$event['set'] = PacketU32($data, 4)
		Case $HEADER_SET_DIFFICULTY
			$event = ActionRecorderEvent('difficulty')
			$event['mode'] = PacketU32($data, 4)
		Case $HEADER_HERO_ADD
			$event = ActionRecorderEvent('hero_add')
			$event['hero_id'] = PacketU32($data, 4)
			$event['name'] = PartyHeroName($event['hero_id'])
		Case $HEADER_HERO_KICK
			$event = ActionRecorderEvent('hero_kick')
			$event['hero_id'] = PacketU32($data, 4)
		Case $HEADER_PARTY_INVITE_NPC
			$event = ActionRecorderAgentEvent('henchman_add', $data, 4)
		Case $HEADER_PARTY_KICK_NPC
			$event = ActionRecorderAgentEvent('henchman_kick', $data, 4)
		Case $HEADER_HERO_FLAG_SINGLE
			$event = ActionRecorderEvent('hero_flag')
			$event['hero'] = ActionRecordingHeroIndex(PacketU32($data, 4))
			ActionRecorderFlagPosition($event, $data, 8)
		Case $HEADER_HERO_FLAG_ALL
			$event = ActionRecorderEvent('flag_all')
			ActionRecorderFlagPosition($event, $data, 4)
		Case $HEADER_HERO_BEHAVIOR
			$event = ActionRecorderEvent('hero_behavior')
			$event['hero'] = ActionRecordingHeroIndex(PacketU32($data, 4))
			$event['behavior'] = PacketU32($data, 8)
		Case $HEADER_HERO_LOCK_TARGET
			$event = ActionRecorderAgentEvent('hero_lock_target', $data, 8)
			$event['hero'] = ActionRecordingHeroIndex(PacketU32($data, 4))
		Case $HEADER_HERO_SKILL_TOGGLE
			$event = ActionRecorderEvent('hero_skill_toggle')
			$event['hero'] = ActionRecordingHeroIndex(PacketU32($data, 4))
			$event['slot'] = PacketU32($data, 8) + 1
		Case $HEADER_ITEM_USE, $HEADER_ITEM_EQUIP
			$event = ActionRecorderEvent($header == $HEADER_ITEM_USE ? 'item_use' : 'item_equip')
			ActionRecorderDescribeItem($event, PacketU32($data, 4))
		Case $HEADER_BUFF_DROP
			$event = ActionRecorderEvent('drop_buff')
			$event['buff_id'] = PacketU32($data, 4)
		Case $HEADER_SEND_CHAT
			$event = ActionRecorderChatPacket($data)
		Case $HEADER_CINEMATIC_SKIP
			$event = ActionRecorderEvent('skip_cinematic')
		Case $HEADER_LOAD_SKILLBAR, $HEADER_SET_SKILLBAR_SKILL, $HEADER_ATTRIBUTE_INCREASE, $HEADER_ATTRIBUTE_DECREASE, _
				$HEADER_ATTRIBUTE_LOAD, $HEADER_PROFESSION_CHANGE, $HEADER_PLAYER_ATTR_SET
			$event = ActionRecorderEvent('build_change')
			$action_recorder_snapshot_due = ActionRecorderNow() + 1500
		Case Else
			; Unknown or unhandled: kept raw, at most a few times per second per header (keyboard movement spams)
			Local $now = ActionRecorderNow()
			Local $key = String($header)
			If MapExists($action_recorder_raw_times, $key) And $now - $action_recorder_raw_times[$key] < $ACTION_RECORDER_RAW_PACKET_INTERVAL_MS Then Return
			$action_recorder_raw_times[$key] = $now
			$event = ActionRecorderEvent('packet')
	EndSwitch

	$event['header'] = '0x' & Hex($header, 2)
	$event['size'] = $packet['size']
	$event['raw'] = PacketHex($data)
	ActionRecorderAdd($event)
EndFunc


;~ Skill used by the player: [header, skill ID, 0, target, call target] (fields found by value to be safe)
Func ActionRecorderSkillPacket($data)
	Local $event = ActionRecorderEvent('skill')
	Local $skillID = 0, $slot = 0, $skillOffset = 0
	For $offset = 4 To 12 Step 4
		Local $value = PacketU32($data, $offset)
		Local $found = ActionRecordingSkillSlot($value)
		If $found <> 0 Then
			$skillID = $value
			$slot = $found
			$skillOffset = $offset
			ExitLoop
		EndIf
	Next
	If $skillID == 0 Then $skillID = PacketU32($data, 4)
	Local $targetID = 0
	Local $offsets[] = [12, 8, 16]
	For $offset In $offsets
		If $offset == $skillOffset Then ContinueLoop
		Local $candidate = PacketU32($data, $offset)
		If $candidate <> 0 And ($candidate == GetMyID() Or GetAgentExists($candidate)) Then
			$targetID = $candidate
			ExitLoop
		EndIf
	Next
	$event['skill'] = $skillID
	$event['slot'] = $slot
	$event['call'] = PacketU32($data, 16)
	$event['source'] = 'packet'
	ActionRecorderDescribeAgent($event, $targetID)
	Return $event
EndFunc


;~ Skill used by a hero from its panel: hero, target and slot are recognised by value
Func ActionRecorderHeroSkillPacket($data)
	Local $event = ActionRecorderEvent('hero_skill')
	Local $heroIndex = 0, $heroOffset = 0
	For $offset = 4 To 12 Step 4
		$heroIndex = ActionRecordingHeroIndex(PacketU32($data, $offset))
		If $heroIndex <> 0 Then
			$heroOffset = $offset
			ExitLoop
		EndIf
	Next
	Local $slot = 0, $targetID = 0
	For $offset = 4 To 12 Step 4
		If $offset == $heroOffset Then ContinueLoop
		Local $value = PacketU32($data, $offset)
		If $value <= 7 And $slot == 0 Then
			$slot = $value + 1
		ElseIf $targetID == 0 Then
			$targetID = $value
		EndIf
	Next
	$event['hero'] = $heroIndex
	$event['slot'] = $slot
	$event['skill'] = ($heroIndex <> 0 And $slot <> 0) ? GetSkillbarSkillID($slot, $heroIndex) : 0
	ActionRecorderDescribeAgent($event, $targetID)
	Return $event
EndFunc


;~ Chat line, '/resign' for instance: [header, ?, text] - text position is checked
Func ActionRecorderChatPacket($data)
	Local $event = ActionRecorderEvent('chat')
	Local $text = PacketWString($data, 8)
	If StringLen($text) < 1 Then $text = PacketWString($data, 4)
	$event['channel'] = StringLeft($text, 1)
	$event['text'] = StringTrimLeft($text, 1)
	Return $event
EndFunc


;~ Event about an agent whose ID is in the packet
Func ActionRecorderAgentEvent($type, $data, $offset)
	Local $event = ActionRecorderEvent($type)
	ActionRecorderDescribeAgent($event, PacketU32($data, $offset))
	Return $event
EndFunc


;~ Hero flag position, or cleared flag
Func ActionRecorderFlagPosition(ByRef $event, $data, $offset)
	If PacketU32($data, $offset) == $ACTION_RECORDER_FLAG_CLEARED Then
		$event['clear'] = True
	Else
		$event['clear'] = False
		$event['to_x'] = Round(PacketF32($data, $offset))
		$event['to_y'] = Round(PacketF32($data, $offset + 4))
	EndIf
EndFunc


;~ Everything needed to find an agent again in another instance: kind, model, allegiance, position...
Func ActionRecorderDescribeAgent(ByRef $event, $agentID)
	$event['target_id'] = $agentID
	If $agentID == 0 Then
		$event['target_kind'] = 'none'
		Return
	EndIf
	If $agentID == GetMyID() Then
		$event['target_kind'] = 'self'
		Return
	EndIf
	Local $heroIndex = ActionRecordingHeroIndex($agentID)
	If $heroIndex <> 0 Then
		$event['target_kind'] = 'hero'
		$event['target_hero'] = $heroIndex
	EndIf
	If Not GetAgentExists($agentID) Then
		If $heroIndex == 0 Then $event['target_kind'] = 'gone'
		Return
	EndIf
	Local $agent = GetAgentByID($agentID)
	Local $type = DllStructGetData($agent, 'Type')
	$event['target_type'] = $type
	$event['target_model'] = DllStructGetData($agent, 'ModelID')
	$event['target_allegiance'] = DllStructGetData($agent, 'Allegiance')
	$event['target_x'] = Round(DllStructGetData($agent, 'X'))
	$event['target_y'] = Round(DllStructGetData($agent, 'Y'))
	If $heroIndex <> 0 Then Return
	Switch $type
		Case $ID_AGENT_TYPE_ITEM
			$event['target_kind'] = 'item'
			Local $item = GetItemByAgentID($agentID)
			If $item <> Null Then $event['target_item_model'] = DllStructGetData($item, 'ModelID')
		Case $ID_AGENT_TYPE_STATIC
			$event['target_kind'] = 'gadget'
			$event['target_gadget'] = DllStructGetData($agent, 'GadgetID')
		Case Else
			If DllStructGetData($agent, 'LoginNumber') > 0 Then
				$event['target_kind'] = 'player'
				$event['target_name'] = GetPlayerName($agent)
			ElseIf DllStructGetData($agent, 'Allegiance') == $ID_ALLEGIANCE_FOE Then
				$event['target_kind'] = 'foe'
			Else
				$event['target_kind'] = 'npc'
			EndIf
	EndSwitch
EndFunc


;~ Item used or equipped: its model, so it can be found again in the inventory
Func ActionRecorderDescribeItem(ByRef $event, $itemID)
	$event['item_id'] = $itemID
	Local $item = GetItemByItemID($itemID)
	If $item == Null Then Return
	$event['item_model'] = DllStructGetData($item, 'ModelID')
	$event['item_type'] = DllStructGetData($item, 'Type')
EndFunc


;~ New event with time, map and player position
Func ActionRecorderEvent($type)
	Local $event[]
	$event['t'] = ActionRecorderNow()
	$event['type'] = $type
	$event['map'] = $action_recorder_map
	$event['x'] = $action_recorder_x
	$event['y'] = $action_recorder_y
	Return $event
EndFunc


Func ActionRecorderAdd($event)
	Local $category = ActionRecordingCategory($event['type'])
	If $category <> '' And Not ActionValue($action_recorder_categories, $category, True) Then Return
	If IsFunc($action_recorder_listener) Then
		$action_recorder_listener($event)
		Return
	EndIf
	ActionRecorderAddLine($event)
	ActionRecorderLog($event)
EndFunc


;~ Put an event in the file
Func ActionRecorderAddLine($event)
	If $action_recorder_line_count >= UBound($action_recorder_lines) Then ReDim $action_recorder_lines[UBound($action_recorder_lines) * 2]
	$action_recorder_lines[$action_recorder_line_count] = _JSON_GenerateCompact($event)
	$action_recorder_line_count += 1
	Local $type = $event['type']
	$action_recorder_counts[$type] = (MapExists($action_recorder_counts, $type) ? $action_recorder_counts[$type] : 0) + 1
EndFunc


;~ Console line for the actions worth seeing while playing
Func ActionRecorderLog($event)
	Local $text = ActionRecordingEventText($event)
	If $text <> '' Then Info('[rec ' & Round($event['t'] / 1000, 1) & 's] ' & $text)
EndFunc


;~ Write the whole recording, one event per line
Func ActionRecorderSave()
	$action_recorder_header['duration_ms'] = ActionRecorderNow()
	$action_recorder_header['event_count'] = $action_recorder_line_count
	$action_recorder_header['counts'] = $action_recorder_counts
	Local $content = '{"recording": ' & _JSON_GenerateCompact($action_recorder_header) & ',' & @CRLF & '"events": [' & @CRLF
	For $i = 0 To $action_recorder_line_count - 1
		$content &= $action_recorder_lines[$i] & ($i < $action_recorder_line_count - 1 ? ',' : '') & @CRLF
	Next
	$content &= ']}' & @CRLF
	Local $file = FileOpen($action_recorder_file, $FO_OVERWRITE + $FO_CREATEPATH + $FO_UTF8_NOBOM)
	If $file == -1 Then Return False
	FileWrite($file, $content)
	FileClose($file)
	Return True
EndFunc


Func ActionRecorderSummary()
	Local $text = ''
	For $type In MapKeys($action_recorder_counts)
		$text &= ($text == '' ? '' : ', ') & $type & ' ' & $action_recorder_counts[$type]
	Next
	Return $text
EndFunc


Func ActionRecorderReadPosition()
	Local $me = GetMyAgent()
	$action_recorder_x = Round(DllStructGetData($me, 'X'))
	$action_recorder_y = Round(DllStructGetData($me, 'Y'))
EndFunc


Func ActionRecorderNow()
	Return $action_recorder_timer == Null ? 0 : Round(TimerDiff($action_recorder_timer))
EndFunc
#EndRegion Recorder

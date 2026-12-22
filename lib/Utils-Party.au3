#CS ===========================================================================
; Copyright 2026 caustic-kronos
;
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
#CE ===========================================================================

#include-once
#include <Array.au3>
#include <FileConstants.au3>
#include <Math.au3>
#include 'GWA2.au3'
#include 'GWA2_ID.au3'
#include 'GWA2_ID_Maps.au3'
#include 'JSON.au3'
#include 'Utils.au3'
#include 'Utils-Console.au3'

Global Const $PARTY_BASE64_ALPHABET = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/'

; Teams of the Team tab, one per party size, shared by all bots
Global Const $TEAM_SIZES[] = [$ID_TEAM_SIZE_SMALL, $ID_TEAM_SIZE_MEDIUM, $ID_TEAM_SIZE_LARGE]
Global Const $TEAMS_FILE = @ScriptDir & '\conf\teams.json'
Global Const $TEAM_HERO_JOIN_TIMEOUT_MS = 2500

; 'team_<size>.<option>' -> value. Options: load_all_builds, load_player_build, player_build,
; and for each hero hero_<n>, load_hero_<n>_build, hero_<n>_build
Global $party_teams[]
; Team the bot set up last: its size (0: none yet), and the heroes in the party after that
Global $team_in_place_size = 0
Global $team_in_place_heroes = 0
; Skills of the player after that
Global $team_player_skills = ''
; Heroes that could be added when some of them did not join: '<team size>|<places>' -> count
Global $team_incomplete[]


#Region Teams
;~ Options of one team
Func TeamOptionNames($teamSize)
	Local $names[3 + 3 * ($teamSize - 1)] = ['load_all_builds', 'load_player_build', 'player_build']
	For $i = 1 To $teamSize - 1
		$names[3 * $i] = 'hero_' & $i
		$names[3 * $i + 1] = 'load_hero_' & $i & '_build'
		$names[3 * $i + 2] = 'hero_' & $i & '_build'
	Next
	Return $names
EndFunc


;~ Option of a team: '' or False when it was never set
Func TeamGet($teamSize, $option)
	Local $key = 'team_' & $teamSize & '.' & $option
	If MapExists($party_teams, $key) Then Return $party_teams[$key]
	Return StringLeft($option, 5) == 'load_' ? False : ''
EndFunc


Func TeamSet($teamSize, $option, $value)
	$party_teams['team_' & $teamSize & '.' & $option] = $value
EndFunc


Func TeamHeroCount($teamSize)
	Local $count = 0
	For $i = 1 To $teamSize - 1
		If TeamGet($teamSize, 'hero_' & $i) <> '' Then $count += 1
	Next
	Return $count
EndFunc


;~ Reads the teams of the Team tab from their file
Func LoadPartyTeams()
	If Not FileExists($TEAMS_FILE) Then Return
	Local $file = FileOpen($TEAMS_FILE, $FO_READ + $FO_UTF8)
	Local $json = _JSON_Parse(FileRead($file))
	FileClose($file)
	ReadPartyTeams($json)
EndFunc


Func ReadPartyTeams($json)
	For $teamSize In $TEAM_SIZES
		For $option In TeamOptionNames($teamSize)
			Local $value = _JSON_Get($json, 'team_' & $teamSize & '.' & $option)
			If @error == 0 Then TeamSet($teamSize, $option, $value)
		Next
	Next
EndFunc


Func SavePartyTeams()
	Local $json
	For $teamSize In $TEAM_SIZES
		For $option In TeamOptionNames($teamSize)
			_JSON_addChangeDelete($json, 'team_' & $teamSize & '.' & $option, TeamGet($teamSize, $option))
		Next
	Next
	Local $file = FileOpen($TEAMS_FILE, $FO_OVERWRITE + $FO_CREATEPATH + $FO_UTF8)
	If $file == -1 Then
		Warn('Could not save the teams in ' & $TEAMS_FILE)
		Return
	EndIf
	FileWrite($file, _JSON_Generate($json))
	FileClose($file)
EndFunc


;~ Teams used to be saved with the options of each bot: the first one found in use becomes the 8-man team
Func AdoptTeamOfOldConfiguration($json)
	If FileExists($TEAMS_FILE) Or _JSON_Get($json, 'team.automatic_team_setup') <> True Then Return
	Local $found = False
	For $option In TeamOptionNames($ID_TEAM_SIZE_LARGE)
		Local $value = _JSON_Get($json, 'team.' & $option)
		If @error <> 0 Then ContinueLoop
		TeamSet($ID_TEAM_SIZE_LARGE, $option, $value)
		$found = True
	Next
	If $found Then SavePartyTeams()
EndFunc


;~ Copies the party currently in game, heroes and builds, into one of the teams. Returns False if there is nothing to copy.
Func ImportPartyToTeam($teamSize)
	Local $heroCount = GetHeroCount()
	If GetMapID() == 0 Or $heroCount <= 0 Then
		Warn('No heroes in the party: add them in game, then import')
		Return False
	EndIf
	If $heroCount > $teamSize - 1 Then Warn('The party has ' & $heroCount & ' heroes, only the first ' & ($teamSize - 1) & ' fit in the ' & $teamSize & '-man team')
	TeamSet($teamSize, 'player_build', PartyBuildCode(0, PartyAttributeTable(0)))
	Local $slot = 0
	For $heroIndex = 1 To $heroCount
		If $slot == $teamSize - 1 Then ExitLoop
		Local $heroName = PartyHeroName(PartyHeroCatalogID($heroIndex))
		If Not MapExists($HERO_IDS_FROM_NAMES, $heroName) Then
			Warn('Leaving out ' & $heroName & ', it is not known to the hub')
			ContinueLoop
		EndIf
		$slot += 1
		TeamSet($teamSize, 'hero_' & $slot, $heroName)
		TeamSet($teamSize, 'hero_' & $slot & '_build', PartyBuildCode($heroIndex, PartyAttributeTable($heroIndex)))
		TeamSet($teamSize, 'load_hero_' & $slot & '_build', True)
	Next
	For $i = $slot + 1 To $teamSize - 1
		TeamSet($teamSize, 'hero_' & $i, '')
		TeamSet($teamSize, 'hero_' & $i & '_build', '')
		TeamSet($teamSize, 'load_hero_' & $i & '_build', False)
	Next
	SavePartyTeams()
	Info('Imported ' & $slot & ' hero(es) and their builds into the ' & $teamSize & '-man team')
	Return True
EndFunc


;~ Largest party allowed on the current map
Func MapPartySize()
	Local $size = DllStructGetData(GetAreaInfoByID(GetMapID()), 'max_party_size')
	Return $size > 0 ? $size : $ID_TEAM_SIZE_LARGE
EndFunc


;~ Team to use for a party size: the one of that size, otherwise the first larger one, otherwise a smaller one. 0 when no team was made.
Func TeamSizeForParty($partySize)
	Local $first = UBound($TEAM_SIZES) - 1
	While $first > 0 And $partySize <= $TEAM_SIZES[$first - 1]
		$first -= 1
	WEnd
	For $i = $first To UBound($TEAM_SIZES) - 1
		If TeamHeroCount($TEAM_SIZES[$i]) > 0 Then Return $TEAM_SIZES[$i]
	Next
	For $i = $first - 1 To 0 Step -1
		If TeamHeroCount($TEAM_SIZES[$i]) > 0 Then Return $TEAM_SIZES[$i]
	Next
	Return 0
EndFunc


;~ In an outpost, puts the team made for its party size in the party, unless it is there already
Func EnsureTeamForCurrentMap($loadPlayerBuild = True)
	If GetMapType() <> $ID_OUTPOST Then Return
	Local $partySize = MapPartySize()
	Local $teamSize = TeamSizeForParty($partySize)
	If $teamSize == 0 Then
		If $team_in_place_size <> -1 Then Warn('Automatic team setup is on, but no team was made in the Team tab: keeping the party as it is')
		$team_in_place_size = -1
		Return
	EndIf
	If $loadPlayerBuild Then SetupPlayerOfTeam($teamSize)

	Local $places = $partySize - 1
	Local $wanted = _Min(TeamHeroCount($teamSize), $places)
	Local $key = $teamSize & '|' & $places
	; Heroes that did not join last time are not waited for at every outpost
	If MapExists($team_incomplete, $key) Then $wanted = _Min($wanted, $team_incomplete[$key])
	If $team_in_place_size <> $teamSize Or GetHeroCount() < $wanted Then
		Info('Party of ' & $partySize & ': setting up the ' & $teamSize & '-man team')
		SetupHeroesOfTeam($teamSize, $places)
		If GetHeroCount() < $wanted Then
			Warn('Only ' & GetHeroCount() & ' of ' & $wanted & ' heroes joined, check the Team tab')
			$team_incomplete[$key] = GetHeroCount()
		EndIf
	EndIf
	$team_in_place_size = $teamSize
	$team_in_place_heroes = GetHeroCount()
	If $loadPlayerBuild Then $team_player_skills = PlayerSkills()
EndFunc


;~ Skills on the bar of the player, as text
Func PlayerSkills()
	Local $skills = ''
	For $i = 1 To 8
		$skills &= GetSkillbarSkillID($i) & '|'
	Next
	Return $skills
EndFunc


;~ After a travel: outposts of another party size need another team.
;~ Only touches a party the hub made itself: solo bots and bots with a team of their own keep theirs.
Func UpdateTeamAfterTravel()
	If Not IsTeamAutoSetup() Or $team_in_place_size <= 0 Then Return
	; The party is known a moment after the map
	Local $timer = TimerInit()
	While (GetMapType() == $ID_LOADING Or GetMyID() == 0) And TimerDiff($timer) < 15000
		Sleep(250)
	WEnd
	RandomSleep(1000)
	If GetMapType() <> $ID_OUTPOST Then Return
	Local $expected = _Min($team_in_place_heroes, MapPartySize() - 1)
	If $expected <= 0 Or GetHeroCount() <> $expected Then Return
	For $heroIndex = 1 To $expected
		If Not TeamHasHero($team_in_place_size, PartyHeroName(PartyHeroCatalogID($heroIndex))) Then Return
	Next
	; A bot that loaded a build of its own since then keeps it
	EnsureTeamForCurrentMap(PlayerSkills() == $team_player_skills)
EndFunc


Func TeamHasHero($teamSize, $heroName)
	For $i = 1 To $teamSize - 1
		If TeamGet($teamSize, 'hero_' & $i) == $heroName Then Return True
	Next
	Return False
EndFunc


;~ Loads the player build of a team, if it has one to load
Func SetupPlayerOfTeam($teamSize)
	If Not TeamGet($teamSize, 'load_player_build') Then Return
	Local $build = TeamGet($teamSize, 'player_build')
	If $build == '' Or HeroHasTemplate(0, $build) Then Return
	Info('Loading the player build of the ' & $teamSize & '-man team')
	LoadSkillTemplate($build)
	RandomSleep(500)
EndFunc


;~ Replaces the heroes of the party with those of a team, as many as there are places, and loads their builds
Func SetupHeroesOfTeam($teamSize, $places)
	LeaveParty()
	Local $timer = TimerInit()
	While GetHeroCount() > 0 And TimerDiff($timer) < $TEAM_HERO_JOIN_TIMEOUT_MS
		Sleep(100)
	WEnd
	For $i = 1 To $teamSize - 1
		If GetHeroCount() >= $places Then ExitLoop
		Local $hero = TeamGet($teamSize, 'hero_' & $i)
		If $hero == '' Then ContinueLoop
		Local $heroIndex = AddHeroAndWait($hero)
		If $heroIndex == 0 Then
			Warn($hero & ' did not join the party')
			ContinueLoop
		EndIf
		If Not TeamGet($teamSize, 'load_hero_' & $i & '_build') Then ContinueLoop
		Local $build = TeamGet($teamSize, 'hero_' & $i & '_build')
		If $build == '' Then ContinueLoop
		RandomSleep(500)
		If HeroHasTemplate($heroIndex, $build) Then ContinueLoop
		Info('Loading the build of ' & $hero)
		LoadSkillTemplate($build, $heroIndex)
	Next
EndFunc


;~ Adds a hero by name, returns its place in the party, 0 if it did not join
Func AddHeroAndWait($heroName)
	If Not MapExists($HERO_IDS_FROM_NAMES, $heroName) Then Return 0
	Local $heroID = $HERO_IDS_FROM_NAMES[$heroName]
	If GetHeroNumberByHeroID($heroID) == Null Then AddHero($heroID)
	Local $timer = TimerInit()
	While TimerDiff($timer) < $TEAM_HERO_JOIN_TIMEOUT_MS
		Local $heroIndex = GetHeroNumberByHeroID($heroID)
		If $heroIndex <> Null Then Return $heroIndex
		Sleep(100)
	WEnd
	Return 0
EndFunc
#EndRegion Teams


;~ Prints the build code of the player and of up to 7 heroes
Func DumpPartyBuilds()
	Local $heroCount = GetHeroCount()
	Info('Party builds (' & $heroCount & ' hero(es))')
	PartyPrintBuildCode(0, 'Player')
	For $heroIndex = 1 To $heroCount
		PartyPrintBuildCode($heroIndex, PartyHeroName(PartyHeroCatalogID($heroIndex)))
	Next
	Return $PAUSE
EndFunc


Func PartyPrintBuildCode($heroIndex, $name)
	Local $code = PartyBuildCode($heroIndex, PartyAttributeTable($heroIndex))
	If HeroHasTemplate($heroIndex, $code) Then
		Out('[' & $heroIndex & '] ' & $name & '  ' & $code, $LVL_NOTICE)
	Else
		Out('[' & $heroIndex & '] ' & $name & '  ' & $code & ' [MISMATCH]', $LVL_WARNING)
	EndIf
EndFunc


;~ Hero catalog id (e.g. $ID_NORGU) of the hero sitting at the given party index
Func PartyHeroCatalogID($heroIndex)
	If $heroIndex <= 0 Then Return Null
	Local $offset[] = [0, 0x18, 0x4C, 0x54, 0x24, 8 + 0x18 * ($heroIndex - 1)]
	Local $heroID = MemoryReadPtr(GetProcessHandle(), $base_address_ptr, $offset)
	Return $heroID[1]
EndFunc


Func PartyHeroName($heroID)
	If $heroID == Null Then Return 'unknown hero'
	Local $index = _ArraySearch($HERO_IDS, $heroID)
	If $index < 0 Then Return 'hero ' & $heroID
	Return $HERO_NAMES[$index]
EndFunc


Func PartyPrimaryAndSecondary($heroIndex)
	Local $professions[2]
	If $heroIndex == 0 Then
		Local $me = GetMyAgent()
		$professions[0] = DllStructGetData($me, 'Primary')
		$professions[1] = DllStructGetData($me, 'Secondary')
	Else
		$professions[0] = GetHeroProfession($heroIndex)
		$professions[1] = GetHeroProfession($heroIndex, True)
	EndIf
	For $i = 0 To 1
		If $professions[$i] == Null Then $professions[$i] = 0
	Next
	Return $professions
EndFunc


;~ [attribute id, points spent] pairs of the given party index; points are the rune-less values a template stores
Func PartyAttributeTable($heroIndex)
	Local $table[UBound($ATTRIBUTES_DOUBLE_ARRAY)][2]
	For $row = 0 To UBound($ATTRIBUTES_DOUBLE_ARRAY) - 1
		Local $attributeID = $ATTRIBUTES_DOUBLE_ARRAY[$row][0]
		Local $level = GetAttributeByID($attributeID, False, $heroIndex)
		If $level == Null Then $level = 0
		$table[$row][0] = $attributeID
		$table[$row][1] = $level
	Next
	Return $table
EndFunc


;~ Encodes the professions, attributes and skillbar of the given party index as a skill template code
Func PartyBuildCode($heroIndex, $attributes)
	Local $professions = PartyPrimaryAndSecondary($heroIndex)

	Local $spentAttributes[UBound($attributes)][2]
	Local $attributeCount = 0
	Local $attributeBits = 4
	For $row = 0 To UBound($attributes) - 1
		If $attributes[$row][1] <= 0 Then ContinueLoop
		$spentAttributes[$attributeCount][0] = $attributes[$row][0]
		$spentAttributes[$attributeCount][1] = $attributes[$row][1]
		$attributeCount += 1
		$attributeBits = _Max($attributeBits, PartyBitLength($attributes[$row][0]))
	Next

	Local $skills[8]
	Local $skillBits = 8
	For $slot = 1 To 8
		Local $skillID = GetSkillbarSkillID($slot, $heroIndex)
		If $skillID == Null Then $skillID = 0
		$skills[$slot - 1] = $skillID
		$skillBits = _Max($skillBits, PartyBitLength($skillID))
	Next

	Local $highestProfession = _Max($professions[0], $professions[1])
	Local $professionCode = 0
	If $highestProfession > 0 Then $professionCode = _Max(0, Ceiling(PartyBitLength($highestProfession) / 2) - 2)
	Local $professionWidth = $professionCode * 2 + 4

	Local $bits = PartyBits(14, 4) & PartyBits(0, 4) & PartyBits($professionCode, 2)
	$bits &= PartyBits($professions[0], $professionWidth) & PartyBits($professions[1], $professionWidth)
	$bits &= PartyBits($attributeCount, 4) & PartyBits($attributeBits - 4, 4)
	For $i = 0 To $attributeCount - 1
		$bits &= PartyBits($spentAttributes[$i][0], $attributeBits) & PartyBits($spentAttributes[$i][1], 4)
	Next
	$bits &= PartyBits($skillBits - 8, 4)
	For $i = 0 To 7
		$bits &= PartyBits($skills[$i], $skillBits)
	Next

	$bits &= '0'
	While Mod(StringLen($bits), 6) <> 0
		$bits &= '0'
	WEnd
	Return PartyBitsToBase64($bits)
EndFunc


;~ Fixed width binary representation of a value, lowest bit first
Func PartyBits($value, $width)
	Local $bits = ''
	For $i = 1 To $width
		$bits &= Mod($value, 2) == 0 ? '0' : '1'
		$value = Floor($value / 2)
	Next
	Return $bits
EndFunc


Func PartyBitLength($value)
	Local $bits = 0
	While $value > 0
		$value = Floor($value / 2)
		$bits += 1
	WEnd
	Return $bits
EndFunc


Func PartyBitsToBase64($bits)
	Local $code = ''
	For $i = 1 To StringLen($bits) Step 6
		Local $chunk = StringMid($bits, $i, 6)
		Local $value = 0
		For $j = 1 To 6
			If StringMid($chunk, $j, 1) == '1' Then $value += 2 ^ ($j - 1)
		Next
		$code &= StringMid($PARTY_BASE64_ALPHABET, $value + 1, 1)
	Next
	Return $code
EndFunc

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
;
; Builds tab: shows the recommended builds of the selected bot as skill bars, with class and attributes.
; - The builds of every bot are listed in lib/BotsHub-Builds-Catalog.au3.
; - Skill names, professions and elites come from lib/BotsHub-Skills.tsv.
; - Skill icons and descriptions are not shipped: when the tab is displayed, those the bot still misses are downloaded from the
;   Guild Wars Wiki to data/ (ignored by git). Until then, skills are drawn as tiles with their initials.
#CE ===========================================================================

#include-once
#include <Array.au3>
#include <Crypt.au3>
#include <FileConstants.au3>
#include <GDIPlus.au3>
#include <InetConstants.au3>
#include <WinAPIHObj.au3>
#include <SendMessage.au3>
#include 'BotsHub-GUI-Theme.au3'
#include 'GWA2_ID.au3'
#include 'Utils.au3'

Global Const $BUILDS_SKILLS_PATH = @ScriptDir & '\lib\BotsHub-Skills.tsv'
Global Const $BUILDS_ICONS_FOLDER = @ScriptDir & '\data\skill_icons\'
Global Const $BUILDS_DESCRIPTIONS_FOLDER = @ScriptDir & '\data\skill_descriptions\'
Global Const $BUILDS_ICONS_URL = 'https://wiki.guildwars.com/images/'
; Answers with the wiki text of up to 50 pages at once
Global Const $BUILDS_DESCRIPTIONS_URL = 'https://wiki.guildwars.com/api.php?action=query&format=xml&redirects=1&prop=revisions&rvprop=content&rvslots=main&rvsection=0&titles='
Global Const $BUILDS_DESCRIPTIONS_PER_REQUEST = 50
Global Const $BUILDS_PARALLEL_DOWNLOADS = 6

Global Const $BUILDS_MAX_CLASSES = 11
Global Const $BUILDS_MAX_HEROES = 7
Global Const $BUILDS_MAX_LINKS = 4
Global Const $BUILDS_ANY_CLASS = -1
Global Const $BUILDS_PLAYER_ICON_SIZE = 44
Global Const $BUILDS_HERO_ICON_SIZE = 32

; Indexed by profession ID ($ID_WARRIOR = 1 ... $ID_DERVISH = 10)
Global Const $BUILDS_PROFESSION_NAMES[] = ['Any', 'Warrior', 'Ranger', 'Monk', 'Necromancer', 'Mesmer', 'Elementalist', 'Assassin', 'Ritualist', 'Paragon', 'Dervish']
Global Const $BUILDS_PROFESSION_SHORT_NAMES[] = ['Any', 'W', 'R', 'Mo', 'N', 'Me', 'E', 'A', 'Rt', 'P', 'D']
Global Const $BUILDS_PROFESSION_COLOURS[] = [0x8A909A, 0xE3B341, 0x8BC34A, 0x7FA8E8, 0x3FA77A, 0xB56FD0, 0xE0605A, 0xD9518B, 0x3FB8B0, 0xD08A3C, 0x8C86D9]
Global Const $BUILDS_ELITE_COLOUR = 0xF2C94C

Global Const $BUILDS_GENERAL_PLAYER_LINKS[][2] = [ _
	['Necromancer: Assassin''s Promise Death Magic', 'https://gwpvx.fandom.com/wiki/Build:N/A_Assassin%27s_Promise_Death_Magic'], _
	['Elementalist: Assassin''s Promise', 'https://gwpvx.fandom.com/wiki/Build:E/A_Assassin%27s_Promise'], _
	['Mesmer: Assassin''s Promise', 'https://gwpvx.fandom.com/wiki/Build:Me/A_Assassin%27s_Promise']]
Global Const $BUILDS_GENERAL_HEROES_LINKS[][2] = [ _
	['7 heroes: Mercenary Mesmerway', 'https://gwpvx.fandom.com/wiki/Build:Team_-_7_Hero_Mercenary_Mesmerway'], _
	['5 heroes: Mesmerway', 'https://gwpvx.fandom.com/wiki/Build:Team_-_5_Hero_Mesmerway'], _
	['3 heroes: Dual Mesmer', 'https://gwpvx.fandom.com/wiki/Build:Team_-_3_Hero_Dual_Mesmer'], _
	['3 heroes: Balanced', 'https://gwpvx.fandom.com/wiki/Build:Team_-_3_Hero_Balanced']]

; Builds of the selected bot. An empty player code means 'any simple build'.
Global $builds_player_codes[0]
; [name, code, player build it belongs to or $BUILDS_ANY_CLASS]
Global $builds_heroes[0][3]
Global $builds_general_heroes = False
Global $builds_selected_class = 0
Global $builds_needs_drawing = True
Global $builds_page_visible = False

Global $builds_skills[]					; skill ID -> [name, profession, elite], filled on first use
Global $builds_attribute_names[]
Global $builds_tiles[]					; '<skill ID>|<size>|<has icon>' -> bitmap handle
Global $builds_tile_handles[]			; the same bitmap handles (as strings), to know which ones must be kept

; Downloads: a job is a skill ID (its icon) or a list of skill IDs separated by '|' (their descriptions)
Global $builds_jobs[0]
Global $builds_downloads[]				; download handle (as string) -> [handle, job, temporary file]
Global $builds_attempted[]				; job or 'D<skill ID>' -> True: what failed is only tried again when the user asks
Global $builds_jobs_total = 0, $builds_jobs_done = 0

; Controls
Global $gui_builds_class_pills[$BUILDS_MAX_CLASSES]
Global $gui_builds_player_bar, $gui_builds_player_title, $gui_builds_player_attributes, $gui_builds_player_copy
Global $gui_builds_player_tiles[8], $gui_builds_player_skills[8], $gui_builds_player_links[$BUILDS_MAX_LINKS]
Global $gui_builds_download_button, $gui_builds_heroes_note, $gui_builds_heroes_links[$BUILDS_MAX_LINKS]
Global $gui_builds_hero_bars[$BUILDS_MAX_HEROES], $gui_builds_hero_names[$BUILDS_MAX_HEROES], $gui_builds_hero_classes[$BUILDS_MAX_HEROES]
Global $gui_builds_hero_tiles[$BUILDS_MAX_HEROES][8], $gui_builds_hero_attributes[$BUILDS_MAX_HEROES], $gui_builds_hero_copies[$BUILDS_MAX_HEROES]
Global $gui_builds_codes[]				; copy button -> template code
Global $gui_builds_urls[]				; link -> address


#Region Builds of the selected bot
;~ Add a build the character can play the bot with
Func AddPlayerBuild($code)
	ReDim $builds_player_codes[UBound($builds_player_codes) + 1]
	$builds_player_codes[UBound($builds_player_codes) - 1] = $code
EndFunc


;~ Add a hero build. $playerBuild is the index of the player build this hero goes with, when the team depends on the class played.
Func AddHeroBuild($name, $code, $playerBuild = $BUILDS_ANY_CLASS)
	Local $index = UBound($builds_heroes)
	ReDim $builds_heroes[$index + 1][3]
	$builds_heroes[$index][0] = $name
	$builds_heroes[$index][1] = $code
	$builds_heroes[$index][2] = $playerBuild
EndFunc


;~ The bot works with any simple character build and any solid hero team
Func AddGeneralBuilds()
	AddPlayerBuild('')
	$builds_general_heroes = True
EndFunc


;~ Forget the builds of the previous bot
Func ResetRecommendedBuilds()
	ReDim $builds_player_codes[0]
	ReDim $builds_heroes[0][3]
	$builds_general_heroes = False
	$builds_selected_class = 0
EndFunc
#EndRegion Builds of the selected bot


#Region Template decoding
;~ Decode a skill template code. Returns a map (primary, secondary, attributes as [[ID, level]], skills as 8 IDs), or Null when the code is not valid
Func DecodeSkillTemplate($code)
	$code = StringStripWS($code, 8)
	If Not StringRegExp($code, '^[A-Za-z0-9+/]{8,}$') Then Return Null
	Local $bits = ''
	For $character In StringSplit($code, '', 2)
		$bits &= StringRight('000000' & Base64ToBin64($character), 6)
	Next
	Local $position = 1
	; Template type: 14 is a skill template
	If ReadTemplateBits($bits, $position, 4) <> 14 Then Return Null
	ReadTemplateBits($bits, $position, 4)
	Local $professionBits = ReadTemplateBits($bits, $position, 2) * 2 + 4
	Local $build[]
	$build['primary'] = ReadTemplateBits($bits, $position, $professionBits)
	$build['secondary'] = ReadTemplateBits($bits, $position, $professionBits)
	If $build['primary'] < 1 Or $build['primary'] > 10 Or $build['secondary'] > 10 Then Return Null
	Local $attributesCount = ReadTemplateBits($bits, $position, 4)
	Local $attributeBits = ReadTemplateBits($bits, $position, 4) + 4
	Local $attributes[$attributesCount][2]
	For $i = 0 To $attributesCount - 1
		$attributes[$i][0] = ReadTemplateBits($bits, $position, $attributeBits)
		$attributes[$i][1] = ReadTemplateBits($bits, $position, 4)
	Next
	Local $skillBits = ReadTemplateBits($bits, $position, 4) + 8
	Local $skills[8]
	For $i = 0 To 7
		$skills[$i] = ReadTemplateBits($bits, $position, $skillBits)
	Next
	$build['attributes'] = $attributes
	$build['skills'] = $skills
	Return $build
EndFunc


;~ Read the next bits of a template as a number
Func ReadTemplateBits(ByRef $bits, ByRef $position, $count)
	Local $value = Bin64ToDec(StringMid($bits, $position, $count))
	$position += $count
	Return $value
EndFunc


;~ [name, profession, elite] of a skill
Func SkillDetails($skillID)
	If UBound(MapKeys($builds_skills)) == 0 Then
		For $line In StringSplit(StringStripCR(FileRead($BUILDS_SKILLS_PATH)), @LF, 2)
			Local $fields = StringSplit($line, @TAB, 2)
			If UBound($fields) <> 4 Then ContinueLoop
			Local $skill[3] = [$fields[1], Int($fields[2]), $fields[3] == '1']
			$builds_skills[Int($fields[0])] = $skill
		Next
	EndIf
	If MapExists($builds_skills, $skillID) Then Return $builds_skills[$skillID]
	Local $unknown[3] = ['Skill ' & $skillID, 0, False]
	Return $unknown
EndFunc


;~ Attributes in the room of a hero row (2 lines): the highest ones first, the smallest are left out when they do not fit
Func ShortAttributesText($attributes)
	_ArraySort($attributes, 1, 0, 0, 1)
	Local $text = AttributesText($attributes, True)
	If StringLen($text) <= 50 Then Return $text
	While StringLen($text) > 46 And UBound($attributes) > 1
		ReDim $attributes[UBound($attributes) - 1][2]
		$text = AttributesText($attributes, True)
	WEnd
	Return $text & ', ' & ChrW(0x2026)
EndFunc


;~ '12 Domination Magic, 8 Inspiration Magic', without the second word when $short is set
Func AttributesText($attributes, $short = False)
	If UBound(MapKeys($builds_attribute_names)) == 0 Then
		For $i = 0 To UBound($ATTRIBUTES_DOUBLE_ARRAY) - 1
			$builds_attribute_names[$ATTRIBUTES_DOUBLE_ARRAY[$i][0]] = $ATTRIBUTES_DOUBLE_ARRAY[$i][1]
		Next
	EndIf
	Local $text = ''
	For $i = 0 To UBound($attributes) - 1
		Local $name = MapExists($builds_attribute_names, $attributes[$i][0]) ? $builds_attribute_names[$attributes[$i][0]] : 'Attribute ' & $attributes[$i][0]
		If $short Then $name = StringRegExpReplace($name, ' (Magic|Mastery|Prayers|Power|Survival)$', '')
		$text &= ($text == '' ? '' : ', ') & $attributes[$i][1] & ' ' & $name
	Next
	Return $text
EndFunc


;~ 'Assassin / Mesmer', or 'A/Me' when $short is set
Func ProfessionsText($build, $short = False)
	Local $names = $short ? $BUILDS_PROFESSION_SHORT_NAMES : $BUILDS_PROFESSION_NAMES
	If $build['secondary'] == 0 Then Return $names[$build['primary']]
	Return $names[$build['primary']] & ($short ? '/' : ' / ') & $names[$build['secondary']]
EndFunc
#EndRegion Template decoding


#Region Builds page
;~ Builds tab: a skill bar for the character with one button per class the bot can be played with, and one skill bar per hero
Func CreateBuildsPage()
	_GDIPlus_Startup()
	CreateMutedLabel('Character', 16, 13, 60)
	For $i = 0 To $BUILDS_MAX_CLASSES - 1
		$gui_builds_class_pills[$i] = FlatButton('', 80, 10, 44, 20)
		GUICtrlSetOnEvent($gui_builds_class_pills[$i], 'GuiBuildsClassHandler')
	Next

	$gui_builds_player_bar = ThemeLine(16, 40, 4, 118)
	$gui_builds_player_title = GUICtrlCreateLabel('', 30, 38, 510, 18)
	GUICtrlSetFont($gui_builds_player_title, 10, $FW_SEMIBOLD, $GUI_FONTNORMAL, $THEME_FONT)
	GUICtrlSetColor($gui_builds_player_title, $THEME_TEXT_STRONG)
	$gui_builds_player_attributes = GUICtrlCreateLabel('', 30, 58, 520, 16)
	$gui_builds_player_copy = CreateCopyButton(560, 40)
	For $i = 0 To 7
		Local $x = 30 + $i * 74
		$gui_builds_player_tiles[$i] = GUICtrlCreatePic('', $x + (70 - $BUILDS_PLAYER_ICON_SIZE) / 2, 77, $BUILDS_PLAYER_ICON_SIZE, $BUILDS_PLAYER_ICON_SIZE)
		$gui_builds_player_skills[$i] = GUICtrlCreateLabel('', $x, 122, 72, 40, $SS_CENTER)
		GUICtrlSetFont($gui_builds_player_skills[$i], 8, $FW_NORMAL, $GUI_FONTNORMAL, $THEME_FONT)
	Next
	For $i = 0 To $BUILDS_MAX_LINKS - 1
		$gui_builds_player_links[$i] = CreateLink(30, 62 + $i * 22)
		$gui_builds_heroes_links[$i] = CreateLink(30, 208 + $i * 22)
	Next

	CreateMutedLabel('Heroes', 16, 167, 60)
	$gui_builds_download_button = FlatButton('', 480, 162, 140, 20)
	GUICtrlSetOnEvent($gui_builds_download_button, 'GuiBuildsRetryHandler')
	ThemedTip($gui_builds_download_button, 'Skill icons and descriptions come from the Guild Wars Wiki (wiki.guildwars.com) and are kept in the data folder')
	$gui_builds_heroes_note = CreateMutedLabel('', 30, 188, 580)
	For $i = 0 To $BUILDS_MAX_HEROES - 1
		Local $y = 188 + $i * 36
		$gui_builds_hero_bars[$i] = ThemeLine(16, $y, 4, 32)
		$gui_builds_hero_names[$i] = GUICtrlCreateLabel('', 28, $y + 1, 114, 15)
		GUICtrlSetColor($gui_builds_hero_names[$i], $THEME_TEXT_STRONG)
		$gui_builds_hero_classes[$i] = CreateMutedLabel('', 28, $y + 16, 114)
		For $j = 0 To 7
			$gui_builds_hero_tiles[$i][$j] = GUICtrlCreatePic('', 146 + $j * 34, $y, $BUILDS_HERO_ICON_SIZE, $BUILDS_HERO_ICON_SIZE)
		Next
		$gui_builds_hero_attributes[$i] = GUICtrlCreateLabel('', 424, $y + 2, 136, 28)
		GUICtrlSetFont($gui_builds_hero_attributes[$i], 8, $FW_NORMAL, $GUI_FONTNORMAL, $THEME_FONT)
		$gui_builds_hero_copies[$i] = CreateCopyButton(566, $y + 6, 54)
	Next
EndFunc


Func CreateMutedLabel($text, $x, $y, $width)
	Local $label = GUICtrlCreateLabel($text, $x, $y, $width, 16)
	GUICtrlSetColor($label, $THEME_TEXT_MUTED)
	Return $label
EndFunc


Func CreateCopyButton($x, $y, $width = 60)
	Local $button = FlatButton('Copy', $x, $y, $width, 20)
	GUICtrlSetOnEvent($button, 'GuiBuildsCopyHandler')
	ThemedTip($button, 'Copy the template code of this build')
	Return $button
EndFunc


Func CreateLink($x, $y)
	Local $link = GUICtrlCreateLabel('', $x, $y, 400, 18)
	GUICtrlSetColor($link, $THEME_ACCENT_TEXT)
	GUICtrlSetCursor($link, 0)
	GUICtrlSetOnEvent($link, 'GuiBuildsLinkHandler')
	Return $link
EndFunc


;~ The Builds tab was shown or hidden: builds are only drawn while it is visible
Func SetBuildsPageVisible($visible)
	$builds_page_visible = $visible
	If $visible And $builds_needs_drawing Then RefreshBuildsPage()
EndFunc


;~ Draw the builds of the selected bot, now or when the tab is opened
Func RefreshBuildsPage()
	$builds_needs_drawing = Not $builds_page_visible
	If Not $builds_page_visible Then Return
	DrawClassPills()
	DrawPlayerBuild()
	DrawHeroBuilds()
	KeepTooltipsOpen()
	DownloadMissingSkills()
	UpdateDownloadButton()
EndFunc


;~ One button per class
Func DrawClassPills()
	Local $x = 80
	For $i = 0 To $BUILDS_MAX_CLASSES - 1
		Local $visible = $i < UBound($builds_player_codes)
		ShowBuildControl($gui_builds_class_pills[$i], $visible)
		If Not $visible Then ContinueLoop
		Local $text = 'Any class', $tip = 'Any class', $colour = $BUILDS_PROFESSION_COLOURS[0]
		If $builds_player_codes[$i] <> '' Then
			Local $build = DecodeSkillTemplate($builds_player_codes[$i])
			$text = IsMap($build) ? ProfessionsText($build, True) : '?'
			$tip = IsMap($build) ? ProfessionsText($build) : 'This template code cannot be read'
			If IsMap($build) Then $colour = $BUILDS_PROFESSION_COLOURS[$build['primary']]
		EndIf
		Local $width = ThemeMeasureText($text) + 16
		GUICtrlSetPos($gui_builds_class_pills[$i], $x, 10, $width, 20)
		GUICtrlSetData($gui_builds_class_pills[$i], $text)
		ThemedTip($gui_builds_class_pills[$i], $tip)
		If $i == $builds_selected_class Then
			ThemeSetButtonColors($gui_builds_class_pills[$i], $colour, $THEME_ON_ACCENT)
		Else
			ThemeSetButtonColors($gui_builds_class_pills[$i], $THEME_BG_FIELD, $colour)
		EndIf
		$x += $width + 4
	Next
EndFunc


;~ Build of the selected class
Func DrawPlayerBuild()
	Local $hasBuilds = UBound($builds_player_codes) > 0
	Local $code = $hasBuilds ? $builds_player_codes[$builds_selected_class] : ''
	Local $build = DecodeSkillTemplate($code)
	Local $decoded = IsMap($build)
	Local $title = 'No character build is set for this bot'
	If $decoded Then
		$title = ProfessionsText($build)
	ElseIf $code <> '' Then
		$title = 'This template code cannot be read: ' & $code
	ElseIf $hasBuilds Then
		$title = 'Any simple build played from skill 1 to skill 8, such as:'
	EndIf
	GUICtrlSetData($gui_builds_player_title, $title)
	GUICtrlSetBkColor($gui_builds_player_bar, $decoded ? $BUILDS_PROFESSION_COLOURS[$build['primary']] : $THEME_BORDER)
	GUICtrlSetData($gui_builds_player_attributes, $decoded ? AttributesText($build['attributes']) : '')
	ShowBuildControl($gui_builds_player_attributes, $decoded)
	ShowBuildControl($gui_builds_player_copy, $code <> '')
	$gui_builds_codes[$gui_builds_player_copy] = $code
	For $i = 0 To 7
		ShowBuildControl($gui_builds_player_tiles[$i], $decoded)
		ShowBuildControl($gui_builds_player_skills[$i], $decoded)
		If Not $decoded Then ContinueLoop
		Local $skillID = ($build['skills'])[$i]
		DrawSkillTile($gui_builds_player_tiles[$i], $skillID, $BUILDS_PLAYER_ICON_SIZE)
		Local $skill = SkillDetails($skillID)
		GUICtrlSetData($gui_builds_player_skills[$i], $skillID == 0 ? '' : $skill[0])
		GUICtrlSetColor($gui_builds_player_skills[$i], $skill[2] ? $BUILDS_ELITE_COLOUR : $THEME_TEXT)
	Next
	SetLinks($gui_builds_player_links, $BUILDS_GENERAL_PLAYER_LINKS, $hasBuilds And $code == '')
EndFunc


;~ Hero builds going with the selected class
Func DrawHeroBuilds()
	Local $row = 0
	For $i = 0 To UBound($builds_heroes) - 1
		If $row == $BUILDS_MAX_HEROES Then ExitLoop
		If $builds_heroes[$i][2] <> $BUILDS_ANY_CLASS And $builds_heroes[$i][2] <> $builds_selected_class Then ContinueLoop
		DrawHeroBuild($row, $builds_heroes[$i][0], $builds_heroes[$i][1])
		$row += 1
	Next
	For $i = $row To $BUILDS_MAX_HEROES - 1
		ShowHeroRow($i, False)
	Next
	Local $note = 'No hero build is set for this bot'
	If $builds_general_heroes Then $note = 'A solid hero team, such as:'
	GUICtrlSetData($gui_builds_heroes_note, $note)
	ShowBuildControl($gui_builds_heroes_note, $row == 0)
	SetLinks($gui_builds_heroes_links, $BUILDS_GENERAL_HEROES_LINKS, $row == 0 And $builds_general_heroes)
EndFunc


Func DrawHeroBuild($row, $name, $code)
	ShowHeroRow($row, True)
	GUICtrlSetData($gui_builds_hero_names[$row], $name)
	ThemedTip($gui_builds_hero_names[$row], $name)
	$gui_builds_codes[$gui_builds_hero_copies[$row]] = $code
	Local $build = DecodeSkillTemplate($code)
	If Not IsMap($build) Then
		GUICtrlSetBkColor($gui_builds_hero_bars[$row], $THEME_BORDER)
		GUICtrlSetData($gui_builds_hero_classes[$row], $code == '' ? 'No build' : 'Unreadable code')
		GUICtrlSetData($gui_builds_hero_attributes[$row], '')
		ThemedTip($gui_builds_hero_attributes[$row], '')
		ShowBuildControl($gui_builds_hero_copies[$row], $code <> '')
		For $i = 0 To 7
			ShowBuildControl($gui_builds_hero_tiles[$row][$i], False)
		Next
		Return
	EndIf
	GUICtrlSetBkColor($gui_builds_hero_bars[$row], $BUILDS_PROFESSION_COLOURS[$build['primary']])
	; Long names such as 'Necromancer / Ritualist' do not fit in the column
	Local $professions = ProfessionsText($build)
	If ThemeMeasureText($professions) > 112 Then $professions = $BUILDS_PROFESSION_NAMES[$build['primary']] & ' / ' & $BUILDS_PROFESSION_SHORT_NAMES[$build['secondary']]
	GUICtrlSetData($gui_builds_hero_classes[$row], $professions)
	ThemedTip($gui_builds_hero_classes[$row], ProfessionsText($build))
	GUICtrlSetData($gui_builds_hero_attributes[$row], ShortAttributesText($build['attributes']))
	ThemedTip($gui_builds_hero_attributes[$row], AttributesText($build['attributes']))
	For $i = 0 To 7
		DrawSkillTile($gui_builds_hero_tiles[$row][$i], ($build['skills'])[$i], $BUILDS_HERO_ICON_SIZE)
	Next
EndFunc


Func ShowHeroRow($row, $visible)
	ShowBuildControl($gui_builds_hero_bars[$row], $visible)
	ShowBuildControl($gui_builds_hero_names[$row], $visible)
	ShowBuildControl($gui_builds_hero_classes[$row], $visible)
	ShowBuildControl($gui_builds_hero_attributes[$row], $visible)
	ShowBuildControl($gui_builds_hero_copies[$row], $visible)
	For $i = 0 To 7
		ShowBuildControl($gui_builds_hero_tiles[$row][$i], $visible)
	Next
EndFunc


Func ShowBuildControl($controlID, $visible)
	GUICtrlSetState($controlID, $visible ? $GUI_SHOW : $GUI_HIDE)
EndFunc


Func SetLinks(ByRef $controls, Const ByRef $links, $visible)
	For $i = 0 To UBound($controls) - 1
		Local $used = $visible And $i < UBound($links)
		ShowBuildControl($controls[$i], $used)
		If Not $used Then ContinueLoop
		GUICtrlSetData($controls[$i], $links[$i][0])
		ThemedTip($controls[$i], $links[$i][1])
		$gui_builds_urls[$controls[$i]] = $links[$i][1]
	Next
EndFunc


Func GuiBuildsClassHandler()
	For $i = 0 To UBound($builds_player_codes) - 1
		If @GUI_CtrlId <> $gui_builds_class_pills[$i] Then ContinueLoop
		$builds_selected_class = $i
		RefreshBuildsPage()
		Return
	Next
EndFunc


Func GuiBuildsCopyHandler()
	If Not MapExists($gui_builds_codes, @GUI_CtrlId) Then Return
	Local $button = @GUI_CtrlId
	ClipPut($gui_builds_codes[$button])
	GUICtrlSetData($button, 'Copied')
	AdlibRegister('ResetCopyButtons', 1200)
EndFunc


Func ResetCopyButtons()
	AdlibUnRegister('ResetCopyButtons')
	For $button In MapKeys($gui_builds_codes)
		If GUICtrlRead($button) == 'Copied' Then GUICtrlSetData($button, 'Copy')
	Next
EndFunc


Func GuiBuildsLinkHandler()
	If MapExists($gui_builds_urls, @GUI_CtrlId) Then ShellExecute($gui_builds_urls[@GUI_CtrlId])
EndFunc
#EndRegion Builds page


#Region Skill tiles
;~ Show a skill in a picture control, with its name as tooltip
Func DrawSkillTile($controlID, $skillID, $size)
	Local $skill = SkillDetails($skillID)
	If $skillID == 0 Then
		GUICtrlSetTip($controlID, 'Empty slot')
	Else
		Local $description = SkillDescription($skillID)
		GUICtrlSetTip($controlID, $description == '' ? 'No description' : $description, $skill[0] & ($skill[2] ? ' (elite)' : ''))
	EndIf
	Local $iconPath = $BUILDS_ICONS_FOLDER & $skillID & '.jpg'
	Local $hasIcon = $skillID <> 0 And FileExists($iconPath)
	Local $key = $skillID & '|' & $size & '|' & $hasIcon
	If Not MapExists($builds_tiles, $key) Then
		$builds_tiles[$key] = CreateSkillBitmap($skillID, $skill, $size, $hasIcon ? $iconPath : '')
		$builds_tile_handles[String($builds_tiles[$key])] = True
	EndIf
	Local $previous = GUICtrlSendMsg($controlID, $STM_SETIMAGE, $IMAGE_BITMAP, $builds_tiles[$key])
	; Windows may have made its own copy of the previous bitmap: delete that one, keep ours
	If $previous <> 0 And Not MapExists($builds_tile_handles, String(Ptr($previous))) Then _WinAPI_DeleteObject($previous)
EndFunc


;~ Draw a skill: its icon, or a tile in the colour of its profession with its initials. Elites have a gold border.
Func CreateSkillBitmap($skillID, $skill, $size, $iconPath)
	Local $bitmap = _GDIPlus_BitmapCreateFromScan0($size, $size, $GDIP_PXF24RGB)
	Local $graphics = _GDIPlus_ImageGetGraphicsContext($bitmap)
	_GDIPlus_GraphicsSetInterpolationMode($graphics, $GDIP_INTERPOLATIONMODE_HIGHQUALITYBICUBIC)
	_GDIPlus_GraphicsSetTextRenderingHint($graphics, $GDIP_TEXTRENDERINGHINTANTIALIASGRIDFIT)
	Local $colour = $BUILDS_PROFESSION_COLOURS[$skill[1]]
	_GDIPlus_GraphicsClear($graphics, BitOR(0xFF000000, $skillID == 0 ? $THEME_BG_PANEL : MixColours($colour, $THEME_BG, 0.3)))
	Local $icon = $iconPath == '' ? 0 : _GDIPlus_ImageLoadFromFile($iconPath)
	If $icon <> 0 Then
		_GDIPlus_GraphicsDrawImageRect($graphics, $icon, 0, 0, $size, $size)
		_GDIPlus_ImageDispose($icon)
	ElseIf $skillID <> 0 Then
		Local $brush = _GDIPlus_BrushCreateSolid(BitOR(0xFF000000, MixColours($colour, 0xFFFFFF, 0.6)))
		Local $family = _GDIPlus_FontFamilyCreate($THEME_FONT)
		Local $font = _GDIPlus_FontCreate($family, $size * 0.32, 1, 2)
		Local $format = _GDIPlus_StringFormatCreate(0x1000)	; no line wrapping
		_GDIPlus_StringFormatSetAlign($format, 1)
		_GDIPlus_StringFormatSetLineAlign($format, 1)
		_GDIPlus_GraphicsDrawStringEx($graphics, SkillInitials($skill[0]), $font, _GDIPlus_RectFCreate(0, 0, $size, $size), $format, $brush)
		_GDIPlus_StringFormatDispose($format)
		_GDIPlus_FontDispose($font)
		_GDIPlus_FontFamilyDispose($family)
		_GDIPlus_BrushDispose($brush)
	EndIf
	Local $border = $skill[2] ? $BUILDS_ELITE_COLOUR : $THEME_BORDER
	Local $pen = _GDIPlus_PenCreate(BitOR(0xFF000000, $border), 1)
	_GDIPlus_GraphicsDrawRect($graphics, 0, 0, $size - 1, $size - 1, $pen)
	If $skill[2] Then _GDIPlus_GraphicsDrawRect($graphics, 1, 1, $size - 3, $size - 3, $pen)
	_GDIPlus_PenDispose($pen)
	Local $handle = _GDIPlus_BitmapCreateHBITMAPFromBitmap($bitmap)
	_GDIPlus_GraphicsDispose($graphics)
	_GDIPlus_BitmapDispose($bitmap)
	Return $handle
EndFunc


;~ 'Shadow Form' -> 'SF', 'Aegis' -> 'Ae'
Func SkillInitials($name)
	Local $words = StringRegExp($name, "[A-Za-z][A-Za-z']*", 3)
	If @error Then Return '?'
	If UBound($words) == 1 Then Return StringLeft($words[0], 2)
	Local $initials = ''
	For $word In $words
		If StringRegExp($word, '^(of|the|a|an|and|to|in|on|with)$') Then ContinueLoop
		$initials &= StringUpper(StringLeft($word, 1))
	Next
	Return StringLeft($initials, 3)
EndFunc


;~ Mix two RGB colours, $share being the part of the first one (0 to 1)
Func MixColours($first, $second, $share)
	Local $mixed = 0
	For $shift = 0 To 16 Step 8
		Local $a = BitAND(BitShift($first, $shift), 0xFF), $b = BitAND(BitShift($second, $shift), 0xFF)
		$mixed = BitOR($mixed, BitShift(Round($a * $share + $b * (1 - $share)), -$shift))
	Next
	Return $mixed
EndFunc
#EndRegion Skill tiles


#Region Skill descriptions
;~ Description of a skill, wrapped to be shown as a tooltip. Empty when it is not known (yet).
Func SkillDescription($skillID)
	Local Static $descriptions[]
	If MapExists($descriptions, $skillID) Then Return $descriptions[$skillID]
	Local $path = $BUILDS_DESCRIPTIONS_FOLDER & $skillID & '.txt'
	If Not FileExists($path) Then Return ''
	Local $text = ''
	For $line In StringSplit(StringStripCR(ReadUtf8File($path)), @LF, 2)
		$text &= ($text == '' ? '' : @CRLF) & WrapText($line, 70)
	Next
	$descriptions[$skillID] = $text
	Return $text
EndFunc


Func ReadUtf8File($path)
	Local $file = FileOpen($path, $FO_UTF8_NOBOM)
	If $file == -1 Then Return ''
	Local $text = FileRead($file)
	FileClose($file)
	Return $text
EndFunc


;~ Break a text into lines of at most $length characters
Func WrapText($text, $length)
	Local $wrapped = '', $line = ''
	For $word In StringSplit($text, ' ', 2)
		If $line <> '' And StringLen($line) + 1 + StringLen($word) > $length Then
			$wrapped &= $line & @CRLF
			$line = ''
		EndIf
		$line &= ($line == '' ? '' : ' ') & $word
	Next
	Return $wrapped & $line
EndFunc


;~ Windows hides tooltips after 5 seconds, too short to read a skill: raise it to 30 seconds for the tooltips of this program
Func KeepTooltipsOpen()
	Local $windows = WinList('[CLASS:tooltips_class32]')
	For $i = 1 To $windows[0][0]
		; TTM_SETDELAYTIME = 0x403, TTDT_AUTOPOP = 2
		If WinGetProcess($windows[$i][1]) == @AutoItPID Then _SendMessage($windows[$i][1], 0x403, 2, 30000)
	Next
EndFunc


;~ Save the descriptions found in an answer of the wiki. Returns False when it is not a valid answer.
Func SaveDescriptions($answer, $skillIDs)
	If Not StringInStr($answer, '<pages>') Then Return False
	Local $pages[], $redirects[]
	For $page In StringSplit($answer, '<page ', 3)
		Local $title = StringRegExp($page, '^[^>]*\stitle="([^"]*)"', 1)
		If Not @error Then $pages[DecodeXml($title[0])] = $page
	Next
	Local $renamed = StringRegExp($answer, '<[nr] from="([^"]*)" to="([^"]*)"', 3)
	If Not @error Then
		For $i = 0 To UBound($renamed) - 2 Step 2
			$redirects[DecodeXml($renamed[$i])] = DecodeXml($renamed[$i + 1])
		Next
	EndIf
	For $skillID In StringSplit($skillIDs, '|', 2)
		Local $skill = SkillDetails(Int($skillID)), $name = $skill[0]
		If MapExists($redirects, $name) Then $name = $redirects[$name]
		If MapExists($redirects, $name) Then $name = $redirects[$name]
		; A skill without description gets an empty file, not to ask for it again
		Local $file = FileOpen($BUILDS_DESCRIPTIONS_FOLDER & $skillID & '.txt', BitOR($FO_OVERWRITE, $FO_UTF8_NOBOM))
		If $file == -1 Then Return False
		If MapExists($pages, $name) Then FileWrite($file, ParseDescription(DecodeXml($pages[$name])))
		FileClose($file)
	Next
	Return True
EndFunc


;~ Costs and description of a skill, from the wiki text of its page
Func ParseDescription($page)
	Local $description = WikiField($page, 'description')
	If $description == '' Then Return ''
	Local $costs = WikiField($page, 'type')
	Local Const $fields[][2] = [['energy', ' energy'], ['adrenaline', ' adrenaline'], ['upkeep', ' upkeep'], ['sacrifice', ' health sacrifice'], _
		['overcast', ' overcast'], ['activation', 's cast'], ['recharge', 's recharge']]
	For $i = 0 To UBound($fields) - 1
		Local $value = WikiField($page, $fields[$i][0])
		If $value <> '' Then $costs &= ($costs == '' ? '' : ', ') & $value & $fields[$i][1]
	Next
	Return $costs & @CRLF & $description
EndFunc


;~ A field of the skill box of a wiki page as plain text
Func WikiField($page, $field)
	Local $match = StringRegExp($page, '\|\s*' & $field & '\h*=\s*([^\s|}][^\r\n]*)', 1)
	If @error Then Return ''
	Local $text = $match[0]
	; {{gr|5|17}} is a value growing with the attribute, {{sic}} a remark, {{1/4}} a fraction
	$text = StringRegExpReplace($text, '\{\{gr2?\|([^|}]*)\|([^|}]*)[^}]*\}\}', '$1...$2')
	$text = StringRegExpReplace($text, '\{\{sic[^}]*\}\}', '')
	$text = StringRegExpReplace($text, '\{\{(?:[^{}|]*\|)?([^{}]*)\}\}', '$1')
	$text = StringRegExpReplace($text, '\[\[(?:[^\]|]*\|)?([^\]]*)\]\]', '$1')
	$text = StringRegExpReplace($text, "<[^>]*>|'{2,}", '')
	$text = StringReplace($text, '&nbsp;', ' ')
	Return StringStripWS($text, 7)
EndFunc


Func DecodeXml($text)
	$text = StringReplace(StringReplace($text, '&quot;', '"'), '&#039;', "'")
	$text = StringReplace(StringReplace($text, '&lt;', '<'), '&gt;', '>')
	Return StringReplace($text, '&amp;', '&')
EndFunc
#EndRegion Skill descriptions


#Region Downloads
;~ IDs of the skills of the selected bot, for every class and hero, that have no file in $folder yet
Func MissingSkills($folder, $extension)
	Local $missing[]
	For $code In $builds_player_codes
		AddMissingSkills($missing, $code, $folder, $extension)
	Next
	For $i = 0 To UBound($builds_heroes) - 1
		AddMissingSkills($missing, $builds_heroes[$i][1], $folder, $extension)
	Next
	Return MapKeys($missing)
EndFunc


Func AddMissingSkills(ByRef $missing, $code, $folder, $extension)
	Local $build = DecodeSkillTemplate($code)
	If Not IsMap($build) Then Return
	For $skillID In $build['skills']
		If $skillID <> 0 And Not FileExists($folder & $skillID & $extension) Then $missing[$skillID] = True
	Next
EndFunc


;~ Start downloading the icons and descriptions the selected bot misses
Func DownloadMissingSkills()
	For $skillID In MissingSkills($BUILDS_ICONS_FOLDER, '.jpg')
		If MapExists($builds_attempted, String($skillID)) Then ContinueLoop
		$builds_attempted[String($skillID)] = True
		AddDownloadJob($skillID)
	Next
	; Last added, first started: descriptions come before icons
	Local $skillIDs = '', $count = 0
	For $skillID In MissingSkills($BUILDS_DESCRIPTIONS_FOLDER, '.txt')
		If MapExists($builds_attempted, 'D' & $skillID) Then ContinueLoop
		$builds_attempted['D' & $skillID] = True
		$skillIDs &= '|' & $skillID
		$count += 1
		If $count == $BUILDS_DESCRIPTIONS_PER_REQUEST Then
			AddDownloadJob($skillIDs)
			$skillIDs = ''
			$count = 0
		EndIf
	Next
	If $count > 0 Then AddDownloadJob($skillIDs)
	If UBound($builds_jobs) == 0 Then Return
	DirCreate($BUILDS_ICONS_FOLDER)
	DirCreate($BUILDS_DESCRIPTIONS_FOLDER)
	AdlibRegister('ContinueDownloads', 200)
EndFunc


;~ $job is a skill ID for an icon, or '|ID|ID...' for descriptions
Func AddDownloadJob($job)
	ReDim $builds_jobs[UBound($builds_jobs) + 1]
	$builds_jobs[UBound($builds_jobs) - 1] = String($job)
	$builds_jobs_total += 1
EndFunc


;~ Called several times per second while there are downloads in the background
Func ContinueDownloads()
	Local Static $lastRefresh = TimerInit(), $changed = False
	For $key In MapKeys($builds_downloads)
		Local $download = $builds_downloads[$key]
		If Not InetGetInfo($download[0], $INET_DOWNLOADCOMPLETE) Then ContinueLoop
		Local $success = InetGetInfo($download[0], $INET_DOWNLOADSUCCESS)
		InetClose($download[0])
		MapRemove($builds_downloads, $key)
		If $success Then SaveDownload($download[1], $download[2])
		$changed = True
		FileDelete($download[2])
		$builds_jobs_done += 1
	Next

	While UBound($builds_jobs) > 0 And UBound(MapKeys($builds_downloads)) < $BUILDS_PARALLEL_DOWNLOADS
		Local $job = $builds_jobs[UBound($builds_jobs) - 1]
		ReDim $builds_jobs[UBound($builds_jobs) - 1]
		Local $isIcon = StringLeft($job, 1) <> '|'
		; Several hubs can run at the same time: each one has its own temporary files
		Local $path = $BUILDS_ICONS_FOLDER & @AutoItPID & '-' & $builds_jobs_done & '-' & UBound($builds_jobs) & '.part'
		Local $url = $isIcon ? SkillIconURL(Int($job)) : DescriptionsURL(StringTrimLeft($job, 1))
		Local $handle = InetGet($url, $path, $INET_FORCERELOAD, $INET_DOWNLOADBACKGROUND)
		Local $started[3] = [$handle, $job, $path]
		$builds_downloads[String($handle)] = $started
	WEnd

	If UBound(MapKeys($builds_downloads)) == 0 Then
		AdlibUnRegister('ContinueDownloads')
		$builds_jobs_total = 0
		$builds_jobs_done = 0
	EndIf
	; Show what arrived, without redrawing all the time
	If $changed And ($builds_jobs_total == 0 Or TimerDiff($lastRefresh) > 500) Then
		$changed = False
		$lastRefresh = TimerInit()
		RefreshBuildsPage()
	EndIf
	UpdateDownloadButton()
EndFunc


Func SaveDownload($job, $path)
	If StringLeft($job, 1) == '|' Then
		SaveDescriptions(ReadUtf8File($path), StringTrimLeft($job, 1))
	ElseIf IsJpegFile($path) Then
		; An error page of the wiki is not kept as an icon
		FileMove($path, $BUILDS_ICONS_FOLDER & $job & '.jpg', 1)
	EndIf
EndFunc


;~ A JPEG starts with FF D8
Func IsJpegFile($path)
	Local $file = FileOpen($path, 16)
	If $file == -1 Then Return False
	Local $start = FileRead($file, 2)
	FileClose($file)
	Return $start == Binary('0xFFD8')
EndFunc


;~ Address of a skill icon. PvP, Luxon and Kurzick versions use the icon of the base skill.
Func SkillIconURL($skillID)
	Local $skill = SkillDetails($skillID)
	Local $file = StringReplace(StringRegExpReplace($skill[0], ' \((PvP|Luxon|Kurzick)\)$', ''), ' ', '_') & '.jpg'
	; The wiki sorts its files in folders named after the start of the MD5 of their name
	Local $hash = StringLower(StringTrimLeft(_Crypt_HashData($file, $CALG_MD5), 2))
	Return $BUILDS_ICONS_URL & StringLeft($hash, 1) & '/' & StringLeft($hash, 2) & '/' & EncodeUrl($file)
EndFunc


;~ Address giving the wiki pages of several skills, IDs separated by '|'
Func DescriptionsURL($skillIDs)
	Local $titles = ''
	For $skillID In StringSplit($skillIDs, '|', 2)
		Local $skill = SkillDetails(Int($skillID))
		$titles &= ($titles == '' ? '' : '%7C') & EncodeUrl($skill[0])
	Next
	Return $BUILDS_DESCRIPTIONS_URL & $titles
EndFunc


Func EncodeUrl($text)
	Local $encoded = ''
	For $character In StringSplit($text, '', 2)
		$encoded &= StringRegExp($character, '[A-Za-z0-9_.-]') ? $character : '%' & Hex(Asc($character), 2)
	Next
	Return $encoded
EndFunc


;~ Shows the progress of the downloads, then only stays there when something could not be downloaded
Func UpdateDownloadButton()
	Local $downloading = $builds_jobs_total > 0
	Local $failed = Not $downloading And UBound(MissingSkills($BUILDS_ICONS_FOLDER, '.jpg')) + UBound(MissingSkills($BUILDS_DESCRIPTIONS_FOLDER, '.txt')) > 0
	GUICtrlSetData($gui_builds_download_button, $downloading ? 'Loading skills ' & $builds_jobs_done & ' / ' & $builds_jobs_total : 'Retry missing icons')
	ShowBuildControl($gui_builds_download_button, $downloading Or $failed)
EndFunc


Func GuiBuildsRetryHandler()
	If $builds_jobs_total > 0 Then Return
	Local $none[]
	$builds_attempted = $none
	DownloadMissingSkills()
	UpdateDownloadButton()
EndFunc
#EndRegion Downloads

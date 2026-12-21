#CS ===========================================================================
; Author: caustic-kronos (aka Kronos, Night, Svarog)
; Contributor: Gahais
; Copyright 2025 caustic-kronos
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
; Layout: a top bar (character), a bot list on the left (categories, search), and on the right the selected
; bot header (variants, presets) above the tab pages. Each tab page and each bar is a child window.
#CE ===========================================================================

Opt('GUIOnEventMode', True)
Opt('GUICloseOnESC', False)

#Region Includes
#include-once
#include <GUIConstantsEx.au3>
#include <GuiListBox.au3>
#include <StaticConstants.au3>
#include <ButtonConstants.au3>
#include <WindowsConstants.au3>
#include <ComboConstants.au3>
#include <EditConstants.au3>
#include <FileConstants.au3>
#include <TreeViewConstants.au3>
#include <GuiRichEdit.au3>
#include <GuiTreeView.au3>
#include <GuiComboBox.au3>
#include <GuiEdit.au3>

#include '../lib/BotsHub-GUI-Theme.au3'
#include '../lib/BotsHub-Catalog.au3'
#include '../lib/JSON.au3'
#include '../lib/GWA2.au3'
#include '../lib/GWA2_Assembly.au3'
#include '../lib/GWA2_ID_Items.au3'
#include '../lib/Utils.au3'
#include '../lib/Utils-Console.au3'
#include '../lib/Utils-Items_Modstructs.au3'
#include '../lib/Utils-Storage.au3'

#include '../src/farms/CoF.au3'
#include '../src/farms/Corsairs.au3'
#include '../src/farms/DrakeFlesh.au3'
#include '../src/farms/DragonMoss.au3'
#include '../src/farms/EdenIris.au3'
#include '../src/farms/Feathers.au3'
#include '../src/farms/FoWTowerOfCourage.au3'
#include '../src/farms/Gemstones.au3'
#include '../src/farms/GemstoneMargonite.au3'
#include '../src/farms/GemstoneStygian.au3'
#include '../src/farms/GemstoneTorment.au3'
#include '../src/farms/JadeBrotherhood.au3'
#include '../src/farms/Kournans.au3'
#include '../src/farms/Lightbringer-Sunspear.au3'
#include '../src/farms/Lightbringer.au3'
#include '../src/farms/Mantids.au3'
#include '../src/farms/Minotaurs.au3'
#include '../src/farms/Raptors.au3'
#include '../src/farms/SiegeGolems.au3'
#include '../src/farms/SpiritSlaves.au3'
#include '../src/farms/SpiritSlavesSin.au3'
#include '../src/farms/Vaettirs.au3'
#include '../src/farms/VarajarBerserkers.au3'
#include '../src/farms/Zodiac.au3'
#include '../src/missions/Deldrimor.au3'
#include '../src/missions/FoW.au3'
#include '../src/missions/Froggy.au3'
#include '../src/missions/GlintChallenge.au3'
#include '../src/missions/Kilroy.au3'
#include '../src/missions/NexusChallenge.au3'
#include '../src/missions/SoO.au3'
#include '../src/missions/SunspearArmor.au3'
#include '../src/missions/TunnelsOfTheForsaken.au3'
#include '../src/missions/Underworld.au3'
#include '../src/missions/Voltaic.au3'
#include '../src/missions/WarSupplyKeiran.au3'
#include '../src/runs/Boreal.au3'
#include '../src/runs/Pongmei.au3'
#include '../src/runs/NfQ8ChestRun.au3'
#include '../src/runs/Tasca.au3'
#include '../src/titles/LDOA.au3'
#include '../src/utilities/ActionRecorder.au3'
#include '../src/utilities/ActionPlayback.au3'
#include '../src/utilities/RecordedBots.au3'
#include '../src/utilities/Follower.au3'
#include '../src/utilities/OmniFarmer.au3'
#include '../src/utilities/TestSuite.au3'
#include '../src/auto/AutoSweep.au3'
#include '../src/auto/AutoVanquish.au3'
#include '../src/auto/AutoExplore.au3'
#include '../src/vanquishes/Asuran.au3'
#include '../src/vanquishes/KurzickDrazach.au3'
#include '../src/vanquishes/KurzickFerndale.au3'
#include '../src/vanquishes/LuxonMountQinkai.au3'
#include '../src/vanquishes/LuxonSilentSurf.au3'
#include '../src/vanquishes/Norn.au3'
#include '../src/vanquishes/Vanguard.au3'
#EndRegion Includes

Global Const $GUI_WA_INACTIVE = 0
Global Const $GUI_WM_ACTIVATE = 0x0006
Global Const $GUI_WM_COMMAND = 0x0111
Global Const $GUI_COMBOBOX_DROPDOWN_OPENED = 7

Global Const $AVAILABLE_BAG_COUNTS = '|1|2|3|4|5'
Global Const $AVAILABLE_WEAPON_SLOTS = '|0|1|2|3|4'
Global Const $KIT_AMOUNT_CHOICE = '|0|1|2|3|4|5|6|7|8|9|10|11|12'

; Recently started farms, shown at the top of the bot list
Global Const $RECENT_FARMS_LIMIT = 5
Global Const $RECENT_FARMS_PATH = @ScriptDir & '/conf/recent_farms.txt'
Global Const $RECENT_FARMS_CATEGORY = 'Recent'
; Every bot variant keeps its own options in this folder, named after the farm (backslashes: FileOpen only creates missing folders for them)
Global Const $BOT_OPTIONS_FOLDER = @ScriptDir & '\conf\farm\bots\'
; Entries of the presets combo box that are not preset files
Global Const $GUI_PRESETS_PLACEHOLDER = 'Presets'
Global Const $GUI_PRESETS_SAVE = 'Save as preset' & ChrW(0x2026)
Global Const $GUI_SEPARATOR = '  ' & ChrW(0x00B7) & '  '

; Window layout
Global Const $GUI_WIDTH = 860
Global Const $GUI_HEIGHT = 676
Global Const $GUI_TOPBAR_HEIGHT = 44
Global Const $GUI_SIDEBAR_WIDTH = 220
Global Const $GUI_CONTENT_X = 236
Global Const $GUI_CONTENT_RIGHT = 840
Global Const $GUI_TABS_Y = 156
Global Const $GUI_PAGE_Y = 186
Global Const $GUI_PAGE_HEIGHT = 446
Global Const $GUI_BOTTOMBAR_HEIGHT = 44
Global Const $GUI_VARIANT_PILL_COUNT = 14

; Tab pages
Global Const $GUI_PAGE_MAIN = 0
Global Const $GUI_PAGE_OPTIONS = 1
Global Const $GUI_PAGE_TEAM = 2
Global Const $GUI_PAGE_INVENTORY = 3
Global Const $GUI_PAGE_INFO = 4
Global Const $GUI_PAGE_NAMES[] = ['Main', 'Options', 'Team', 'Inventory', 'Bot info']

#Region GUI

Global $gui_botshub, $gui_panel_top, $gui_panel_nav, $gui_panel_bottom, $gui_pages[5]
Global $gui_tab_labels[5], $gui_tab_positions[5][2], $gui_tab_underline, $gui_current_page = $GUI_PAGE_MAIN
Global $gui_input_search, $gui_tree_nav, $gui_dummy_navselect, $gui_dummy_search
Global $gui_label_botname, $gui_label_botmeta, $gui_variant_pills[$GUI_VARIANT_PILL_COUNT], $gui_combo_presets, $gui_button_resetoptions
Global $gui_console, $gui_combo_characterchoice, $gui_startbutton
Global $gui_label_manualmode, $gui_input_manualmode, $gui_button_manualmode, $gui_renderbutton, $gui_renderlabel, _
		$gui_label_bagscount, $gui_combo_bagscount, $gui_label_traveldistrict, $gui_combo_districtchoice, _
		$gui_label_weaponslot, $gui_combo_weaponslot
Global $gui_group_runinfos, _
		$gui_label_runs_text, $gui_label_runs_value, $gui_label_successes_text, $gui_label_successes_value, $gui_label_failures_text, $gui_label_failures_value, $gui_label_successratio_text, $gui_label_successratio_value, _
		$gui_label_time_text, $gui_label_time_value, $gui_label_timeperrun_text, $gui_label_timeperrun_value, $gui_label_experience_text, $gui_label_experience_value, $gui_label_chests_text, $gui_label_chests_value, _
		$gui_label_gold_text, $gui_label_gold_value, $gui_label_golditems_text, $gui_label_golditems_value, $gui_label_ectos_text, $gui_label_ectos_value, $gui_label_obsidianshards_text, $gui_label_obsidianshards_value, _
		$gui_label_sharedlootalert
Global $gui_group_itemslooted, _
		$gui_label_lockpicks_text, $gui_label_lockpicks_value, $gui_label_jadebracelets_text, $gui_label_jadebracelets_value, _
		$gui_label_glacialstones_text, $gui_label_glacialstones_value, $gui_label_destroyercores_text, $gui_label_destroyercores_value, _
		$gui_label_diessachalices_text, $gui_label_diessachalices_value, $gui_label_rinrelics_text, $gui_label_rinrelics_value, _
		$gui_label_warsupplies_text, $gui_label_warsupplies_value, $gui_label_ministerialcommendations_text, $gui_label_ministerialcommendations_value, _
		$gui_label_chunksofdrakeflesh_text, $gui_label_chunksofdrakeflesh_value, $gui_label_skalefins_text, $gui_label_skalefins_value, _
		$gui_label_wintersdaygifts_text, $gui_label_wintersdaygifts_value, $gui_label_deliciouscakes_text, $gui_label_deliciouscakes_value, _
		$gui_label_margonitegemstone_text, $gui_label_margonitegemstone_value, $gui_label_stygiangemstone_text, $gui_label_stygiangemstone_value, _
		$gui_label_titangemstone_text, $gui_label_titangemstone_value, $gui_label_tormentgemstone_text, $gui_label_tormentgemstone_value, _
		$gui_label_trickortreats_text, $gui_label_trickortreats_value, $gui_label_birthdaycupcakes_text, $gui_label_birthdaycupcakes_value, _
		$gui_label_goldeneggs_text, $gui_label_goldeneggs_value, $gui_label_pumpkinpieslices_text, $gui_label_pumpkinpieslices_value, _
		$gui_label_honeycombs_text, $gui_label_honeycombs_value, $gui_label_fruitcakes_text, $gui_label_fruitcakes_value, _
		$gui_label_sugarybluedrinks_text, $gui_label_sugarybluedrinks_value, $gui_label_chocolatebunnies_text, $gui_label_chocolatebunnies_value, _
		$gui_label_amberchunks_text, $gui_label_amberchunks_value, $gui_label_jadeiteshards_text, $gui_label_jadeiteshards_value, _
		$gui_label_lockpicksbroken_text, $gui_label_lockpicksbroken_value, $gui_label_greenitems_text, $gui_label_greenitems_value
Global $gui_group_titles, _
		$gui_label_asuratitle_text, $gui_label_asuratitle_value, $gui_label_deldrimortitle_text, $gui_label_deldrimortitle_value, $gui_label_norntitle_text, $gui_label_norntitle_value, _
		$gui_label_vanguardtitle_text, $gui_label_vanguardtitle_value, $gui_label_kurzicktitle_text, $gui_label_kurzicktitle_value, $gui_label_luxontitle_text, $gui_label_luxontitle_value, _
		$gui_label_lightbringertitle_text, $gui_label_lightbringertitle_value, $gui_label_sunspeartitle_text, $gui_label_sunspeartitle_value
Global $gui_group_runoptions, _
		$gui_checkbox_loopruns, $gui_checkbox_hardmode, $gui_checkbox_emergencytravel, $gui_checkbox_automaticteamsetup, $gui_checkbox_useconsumables, $gui_checkbox_useconsets, $gui_checkbox_usescrolls, $gui_checkbox_uselegionnaire
Global $gui_group_itemoptions, $gui_checkbox_sortitems, $gui_checkbox_collectdata, $gui_checkbox_salvageintocomponents, $gui_checkbox_farmmaterialsmidrun, _
		$gui_label_salvagekits, $gui_combo_salvagekits, $gui_label_identificationkits, $gui_combo_identificationkits
Global $gui_group_factionoptions, $gui_label_faction, $gui_radiobutton_donatepoints, $gui_radiobutton_buyfactionresources, $gui_radiobutton_buyfactionscrolls
Global $gui_group_teamoptions, $gui_teamlabel, $gui_teammemberlabel, $gui_teammemberbuildlabel, _
		$gui_label_hero_1, $gui_label_hero_2, $gui_label_hero_3, $gui_label_hero_4, $gui_label_hero_5, $gui_label_hero_6, $gui_label_hero_7, _
		$gui_label_player, $gui_combo_hero_1, $gui_combo_hero_2, $gui_combo_hero_3, $gui_combo_hero_4, $gui_combo_hero_5, $gui_combo_hero_6, $gui_combo_hero_7, _
		$gui_checkbox_load_build_all, $gui_checkbox_load_build_player, $gui_checkbox_load_build_hero_1, $gui_checkbox_load_build_hero_2, $gui_checkbox_load_build_hero_3, _
		$gui_checkbox_load_build_hero_4, $gui_checkbox_load_build_hero_5, $gui_checkbox_load_build_hero_6, $gui_checkbox_load_build_hero_7, _
		$gui_label_build_hero_1, $gui_label_build_hero_2, $gui_label_build_hero_3, $gui_label_build_hero_4, $gui_label_build_hero_5, $gui_label_build_hero_6, $gui_label_build_hero_7, _
		$gui_input_build_player, $gui_input_build_hero_1, $gui_input_build_hero_2, $gui_input_build_hero_3, $gui_input_build_hero_4, $gui_input_build_hero_5, $gui_input_build_hero_6, $gui_input_build_hero_7
Global $gui_checkbox_usescoutingitems, $gui_checkbox_usetrifecta, $gui_checkbox_usefeast
Global $gui_group_otheroptions, $gui_button_openstorage, $gui_checkbox_gooffline, $gui_checkbox_flashwhisper
Global $gui_label_characterbuilds, $gui_label_heroesbuilds, $gui_edit_characterbuilds, $gui_edit_heroesbuilds, $gui_label_farminformations
Global $gui_treeview_lootoptions, $gui_label_lootoptionswarning, $gui_expandlootoptionsbutton, $gui_reducelootoptionsbutton, $gui_loadlootoptionsbutton, $gui_savelootoptionsbutton, $gui_applylootoptionsbutton

; Bot list state
Global $nav_items[]				; tree item handle (as string) -> 'C:<category>', 'B:<bot index>' or 'F:<farm>'
Global $nav_bot_items[]			; bot index -> tree item handle
Global $nav_item_ids[0]			; control IDs of the tree items, deleted when the list is rebuilt
Global $nav_expanded[]			; category -> True when expanded
Global $nav_rebuilding = False
Global $nav_pending_item = 0
Global $nav_pending_by_mouse = False
Global $nav_last_variant[]		; bot index -> farm last picked for that bot
Global $gui_selected_bot = -1

; Action Recorder / Action Playback settings, shown on the main tab in place of the statistics
Global Const $GUI_FARM_ACTION_RECORDER = 'Action Recorder'
Global Const $GUI_FARM_ACTION_PLAYBACK = 'Action Playback'
Global $gui_panel_recorder, $gui_checkbox_recorder_killfoes, $gui_input_recorder_name, $gui_button_recorder_folder, $gui_dummy_recordername, _
	$gui_combo_recorder_campaign, $gui_combo_recorder_class, $gui_combo_recorder_faction, $gui_input_recorder_index, $gui_label_recorder_file
Global $gui_panel_playback, $gui_combo_playback_file, $gui_button_playback_refresh, $gui_label_playback_details, _
	$gui_checkbox_playback_killfoes, $gui_combo_playback_completion, $gui_button_playback_folder
; Campaign bots settings, shown on the main tab in place of the statistics
Global $gui_panel_campaign, $gui_combo_campaign_class, $gui_combo_campaign_faction, $gui_combo_campaign_start, $gui_combo_campaign_stop, _
	$gui_edit_campaign_steps, $gui_label_campaign_details, $gui_button_campaign_refresh, $gui_button_campaign_folder
Global Const $GUI_CAMPAIGN_NONE = 'None'
Global Const $GUI_CAMPAIGN_EVERY_CLASS = 'Every class'
Global Const $GUI_CAMPAIGN_CHARACTER_CLASS = 'Character''s class'
Global Const $GUI_CAMPAIGN_LAST_STEP = 'Last step'
Global $gui_button_reload_recordings
; One checkbox per kind of action ($ACTION_CATEGORIES): what is recorded, what is replayed
Global $gui_checkboxes_recorder[UBound($ACTION_CATEGORIES)], $gui_checkboxes_playback[UBound($ACTION_CATEGORIES)]
; Items collected and Titles controls: hidden while a recording tool shows its panel in their place
Global $gui_stats_first_control, $gui_stats_last_control, $gui_stats_hidden = False


;------------------------------------------------------
; Title...........:	_guiCreate
; Description.....:	Create the main GUI
;------------------------------------------------------
Func CreateBotsHubGUI()
	ThemeInit()
	CatalogInit($farm_map, $recorded_bot_rows)
	$nav_expanded[$RECENT_FARMS_CATEGORY] = True

	; -1, -1 automatically positions GUI in the middle of the screen
	$gui_botshub = GUICreate('GW Bot Hub', $GUI_WIDTH, $GUI_HEIGHT, -1, -1, BitOR($GUI_SS_DEFAULT_GUI, $WS_CLIPCHILDREN))
	ThemeApplyWindow($gui_botshub, $THEME_BG)
	ThemeDarkTitleBar($gui_botshub)
	GUISetOnEvent($GUI_EVENT_CLOSE, 'GuiMainButtonHandler', $gui_botshub)

	; Tree view notifications arrive inside a Windows message handler: the work is done afterwards, through these dummies
	$gui_dummy_navselect = GUICtrlCreateDummy()
	GUICtrlSetOnEvent($gui_dummy_navselect, 'GuiNavigationHandler')
	$gui_dummy_search = GUICtrlCreateDummy()
	GUICtrlSetOnEvent($gui_dummy_search, 'GuiNavigationHandler')

	CreateBotHeader()
	CreateTopBar()
	CreateNavigationPanel()
	CreateStartBar()

	For $page = 0 To UBound($GUI_PAGE_NAMES) - 1
		$gui_pages[$page] = ThemedPanel($GUI_SIDEBAR_WIDTH, $GUI_PAGE_Y, $GUI_WIDTH - $GUI_SIDEBAR_WIDTH, $GUI_PAGE_HEIGHT, $THEME_BG, $gui_botshub)
	Next
	GUISwitch($gui_pages[$GUI_PAGE_MAIN])
	CreateMainPage()
	GUISwitch($gui_pages[$GUI_PAGE_OPTIONS])
	CreateOptionsPage()
	GUISwitch($gui_pages[$GUI_PAGE_TEAM])
	CreateTeamPage()
	GUISwitch($gui_pages[$GUI_PAGE_INVENTORY])
	CreateInventoryPage()
	GUISwitch($gui_pages[$GUI_PAGE_INFO])
	CreateInfoPage()

	GUISwitch($gui_botshub)
	SelectPage($GUI_PAGE_MAIN)
	BuildNavigationTree()

	GUIRegisterMsg($WM_COMMAND, 'WM_COMMAND_Handler')
	GUIRegisterMsg($WM_NOTIFY, 'WM_NOTIFY_Handler')
EndFunc


;~ Top bar: application name and character choice
Func CreateTopBar()
	$gui_panel_top = ThemedPanel(0, 0, $GUI_WIDTH, $GUI_TOPBAR_HEIGHT, $THEME_BG_BAR, $gui_botshub)
	Local $title = GUICtrlCreateLabel('GW Bot Hub', 16, 12, 92, 20)
	GUICtrlSetFont($title, 10.5, $FW_SEMIBOLD, $GUI_FONTNORMAL, $THEME_FONT)
	GUICtrlSetColor($title, $THEME_TEXT_STRONG)
	Local $version = GUICtrlCreateLabel('v' & $GW_BOT_HUB_VERSION, 110, 16, 60, 16)
	GUICtrlSetColor($version, $THEME_TEXT_MUTED)
	Local $characterLabel = GUICtrlCreateLabel('Character', 556, 15, 68, 16, $SS_RIGHT)
	GUICtrlSetColor($characterLabel, $THEME_TEXT_MUTED)
	$gui_combo_characterchoice = ThemedCombo('No character selected', 632, 11, 212, 22)
	ThemeLine(0, $GUI_TOPBAR_HEIGHT - 1, $GUI_WIDTH, 1)
	GUISetState(@SW_SHOW, $gui_panel_top)
EndFunc


;~ Bot list on the left: search box and tree of categories and bots
Func CreateNavigationPanel()
	Local $height = $GUI_HEIGHT - $GUI_TOPBAR_HEIGHT
	$gui_panel_nav = ThemedPanel(0, $GUI_TOPBAR_HEIGHT, $GUI_SIDEBAR_WIDTH, $height, $THEME_BG_PANEL, $gui_botshub)
	$gui_input_search = ThemedInput('', 12, 12, $GUI_SIDEBAR_WIDTH - 82, 24)
	_GUICtrlEdit_SetCueBanner(GUICtrlGetHandle($gui_input_search), 'Search bots', True)
	ThemedTip($gui_input_search, 'Filter bots by name or variant')
	$gui_button_reload_recordings = FlatButton('Reload', $GUI_SIDEBAR_WIDTH - 64, 12, 51, 24)
	ThemedTip($gui_button_reload_recordings, 'Reload the recordings of the src folders: recorded bots and campaigns')
	GUICtrlSetOnEvent($gui_button_reload_recordings, 'GuiNavigationHandler')
	$gui_tree_nav = ThemedTreeView(6, 46, $GUI_SIDEBAR_WIDTH - 13, $height - 54, _
		BitOR($TVS_HASBUTTONS, $TVS_LINESATROOT, $TVS_SHOWSELALWAYS, $TVS_FULLROWSELECT, $TVS_DISABLEDRAGDROP), 0, $THEME_BG_PANEL)
	_GUICtrlTreeView_SetHeight(GUICtrlGetHandle($gui_tree_nav), 22)
	_GUICtrlTreeView_SetIndent(GUICtrlGetHandle($gui_tree_nav), 12)
	ThemeLine($GUI_SIDEBAR_WIDTH - 1, 0, 1, $height)
	GUISetState(@SW_SHOW, $gui_panel_nav)
EndFunc


;~ Start bar at the bottom: progress of the current run and start/pause button
Func CreateStartBar()
	Local $width = $GUI_WIDTH - $GUI_SIDEBAR_WIDTH
	$gui_panel_bottom = ThemedPanel($GUI_SIDEBAR_WIDTH, $GUI_HEIGHT - $GUI_BOTTOMBAR_HEIGHT, $width, $GUI_BOTTOMBAR_HEIGHT, $THEME_BG_BAR, $gui_botshub)
	ThemeLine(0, 0, $width, 1)
	ThemeProgressCreate(16, 19, $width - 176, 6)
	$gui_startbutton = FlatButton('Start', $width - 144, 9, 128, 26)
	GUICtrlSetFont($gui_startbutton, 9, $FW_SEMIBOLD, $GUI_FONTNORMAL, $THEME_FONT)
	ThemeSetButtonColors($gui_startbutton, $THEME_ACCENT, $THEME_ON_ACCENT)
	GUICtrlSetOnEvent($gui_startbutton, 'GuiStartButtonHandler')
	GUISetState(@SW_SHOW, $gui_panel_bottom)
EndFunc


;~ Selected bot: name, details, variants, tabs, presets
Func CreateBotHeader()
	GUISwitch($gui_botshub)
	$gui_label_botname = GUICtrlCreateLabel('Choose a bot', $GUI_CONTENT_X, 52, $GUI_CONTENT_RIGHT - $GUI_CONTENT_X, 26)
	GUICtrlSetFont($gui_label_botname, 13, $FW_SEMIBOLD, $GUI_FONTNORMAL, $THEME_FONT)
	GUICtrlSetColor($gui_label_botname, $THEME_TEXT_STRONG)
	$gui_label_botmeta = GUICtrlCreateLabel('Pick a bot from the list on the left', $GUI_CONTENT_X, 80, $GUI_CONTENT_RIGHT - $GUI_CONTENT_X, 16)
	GUICtrlSetColor($gui_label_botmeta, $THEME_TEXT_MUTED)

	For $i = 0 To $GUI_VARIANT_PILL_COUNT - 1
		$gui_variant_pills[$i] = FlatButton('', $GUI_CONTENT_X, 104, 60, 20)
		GUICtrlSetOnEvent($gui_variant_pills[$i], 'GuiVariantHandler')
		GUICtrlSetState($gui_variant_pills[$i], $GUI_HIDE)
	Next

	Local $x = $GUI_CONTENT_X - 10
	For $page = 0 To UBound($GUI_PAGE_NAMES) - 1
		Local $width = ThemeMeasureText($GUI_PAGE_NAMES[$page], 9, $FW_SEMIBOLD) + 22
		$gui_tab_labels[$page] = GUICtrlCreateLabel($GUI_PAGE_NAMES[$page], $x, $GUI_TABS_Y, $width, 26, BitOR($SS_CENTER, $SS_CENTERIMAGE))
		GUICtrlSetFont($gui_tab_labels[$page], 9, $FW_SEMIBOLD, $GUI_FONTNORMAL, $THEME_FONT)
		GUICtrlSetCursor($gui_tab_labels[$page], 0)
		GUICtrlSetOnEvent($gui_tab_labels[$page], 'GuiTabHandler')
		$gui_tab_positions[$page][0] = $x
		$gui_tab_positions[$page][1] = $width
		$x += $width
	Next
	$gui_tab_underline = ThemeLine($GUI_CONTENT_X - 10, $GUI_TABS_Y + 26, 40, 2, $THEME_ACCENT)
	ThemeLine($GUI_SIDEBAR_WIDTH, $GUI_TABS_Y + 28, $GUI_WIDTH - $GUI_SIDEBAR_WIDTH, 1)

	$gui_combo_presets = ThemedCombo('', 616, $GUI_TABS_Y + 1, 140, 22, BitOR($CBS_DROPDOWNLIST, $WS_VSCROLL))
	GUICtrlSetOnEvent($gui_combo_presets, 'GuiPresetsHandler')
	ThemedTip($gui_combo_presets, 'Copy a saved preset into this bot''s options, or save its options as a new preset')
	$gui_button_resetoptions = FlatButton('Reset', 762, $GUI_TABS_Y + 1, 78, 22)
	GUICtrlSetOnEvent($gui_button_resetoptions, 'GuiResetOptionsHandler')
	ThemedTip($gui_button_resetoptions, 'Replace this bot''s options with the Default Farm Configuration')
EndFunc


;~ Main tab: statistics and console
Func CreateMainPage()
	$gui_console = _GUICtrlRichEdit_Create($gui_pages[$GUI_PAGE_MAIN], '', 16, 181, 276, 255, BitOR($ES_MULTILINE, $ES_READONLY, $WS_VSCROLL))
	_GUICtrlRichEdit_SetCharColor($gui_console, $COLOR_WHITE)
	_GUICtrlRichEdit_SetBkColor($gui_console, ThemeBGR($THEME_BG_CONSOLE))
	ThemeDarkControl($gui_console)
	SetConsole($gui_console)

	; === Run Infos ===
	$gui_group_runinfos = ThemedGroup('Informations', 16, 10, 276, 165)
	$gui_label_runs_text = GUICtrlCreateLabel('Runs:', 26, 35, 76, 16, $SS_LEFTNOWORDWRAP)
	$gui_label_runs_value = GUICtrlCreateLabel('0', 100, 35, 40, 16, $SS_RIGHT)
	$gui_label_successes_text = GUICtrlCreateLabel('Successes:', 26, 55, 76, 16, $SS_LEFTNOWORDWRAP)
	$gui_label_successes_value = GUICtrlCreateLabel('0', 100, 55, 40, 16, $SS_RIGHT)
	$gui_label_failures_text = GUICtrlCreateLabel('Failures:', 26, 75, 76, 16, $SS_LEFTNOWORDWRAP)
	$gui_label_failures_value = GUICtrlCreateLabel('0', 100, 75, 40, 16, $SS_RIGHT)
	$gui_label_successratio_text = GUICtrlCreateLabel('Success Ratio:', 26, 95, 76, 16, $SS_LEFTNOWORDWRAP)
	$gui_label_successratio_value = GUICtrlCreateLabel('0', 100, 95, 40, 16, $SS_RIGHT)
	$gui_label_time_text = GUICtrlCreateLabel('Time:', 26, 115, 76, 16, $SS_LEFTNOWORDWRAP)
	$gui_label_time_value = GUICtrlCreateLabel('0', 100, 115, 40, 16, $SS_RIGHT)
	$gui_label_timeperrun_text = GUICtrlCreateLabel('Time per run:', 26, 135, 76, 16, $SS_LEFTNOWORDWRAP)
	$gui_label_timeperrun_value = GUICtrlCreateLabel('0', 100, 135, 40, 16, $SS_RIGHT)

	$gui_label_experience_text = GUICtrlCreateLabel('Experience:', 152, 35, 86, 16, $SS_LEFTNOWORDWRAP)
	$gui_label_experience_value = GUICtrlCreateLabel('0', 236, 35, 46, 16, $SS_RIGHT)
	$gui_label_chests_text = GUICtrlCreateLabel('Chests:', 152, 55, 86, 16, $SS_LEFTNOWORDWRAP)
	$gui_label_chests_value = GUICtrlCreateLabel('0', 236, 55, 46, 16, $SS_RIGHT)
	$gui_label_gold_text = GUICtrlCreateLabel('Gold:', 152, 75, 86, 16, $SS_LEFTNOWORDWRAP)
	$gui_label_gold_value = GUICtrlCreateLabel('0', 236, 75, 46, 16, $SS_RIGHT)
	$gui_label_golditems_text = GUICtrlCreateLabel('Gold Items:', 152, 95, 86, 16, $SS_LEFTNOWORDWRAP)
	$gui_label_golditems_value = GUICtrlCreateLabel('0', 236, 95, 46, 16, $SS_RIGHT)
	$gui_label_ectos_text = GUICtrlCreateLabel('Ectos:', 152, 115, 86, 16, $SS_LEFTNOWORDWRAP)
	$gui_label_ectos_value = GUICtrlCreateLabel('0', 236, 115, 46, 16, $SS_RIGHT)
	$gui_label_obsidianshards_text = GUICtrlCreateLabel('Obsidian Shards:', 152, 135, 86, 16, $SS_LEFTNOWORDWRAP)
	$gui_label_obsidianshards_value = GUICtrlCreateLabel('0', 236, 135, 46, 16, $SS_RIGHT)
	$gui_label_sharedlootalert = GUICtrlCreateLabel('', 26, 155, 256, 16)
	GUICtrlSetColor($gui_label_sharedlootalert, $THEME_DANGER_TEXT)
	GUICtrlSetFont($gui_label_sharedlootalert, 8.5, 800)
	GUICtrlSetState($gui_label_sharedlootalert, $GUI_HIDE)

	; === Items Looted ===
	; Control IDs are consecutive: everything from this dummy to the last title value is one block
	$gui_stats_first_control = GUICtrlCreateDummy()
	$gui_group_itemslooted = ThemedGroup('Items collected', 300, 10, 330, 310)
	$gui_label_lockpicks_text = GUICtrlCreateLabel('Lockpicks:', 310, 35, 118, 16, $SS_LEFTNOWORDWRAP)
	$gui_label_lockpicks_value = GUICtrlCreateLabel('0', 428, 35, 36, 16, $SS_RIGHT)
	$gui_label_margonitegemstone_text = GUICtrlCreateLabel('Margonite Gemstones:', 310, 55, 118, 16, $SS_LEFTNOWORDWRAP)
	$gui_label_margonitegemstone_value = GUICtrlCreateLabel('0', 428, 55, 36, 16, $SS_RIGHT)
	$gui_label_stygiangemstone_text = GUICtrlCreateLabel('Stygian Gemstones:', 310, 75, 118, 16, $SS_LEFTNOWORDWRAP)
	$gui_label_stygiangemstone_value = GUICtrlCreateLabel('0', 428, 75, 36, 16, $SS_RIGHT)
	$gui_label_titangemstone_text = GUICtrlCreateLabel('Titan Gemstones:', 310, 95, 118, 16, $SS_LEFTNOWORDWRAP)
	$gui_label_titangemstone_value = GUICtrlCreateLabel('0', 428, 95, 36, 16, $SS_RIGHT)
	$gui_label_tormentgemstone_text = GUICtrlCreateLabel('Torment Gemstones:', 310, 115, 118, 16, $SS_LEFTNOWORDWRAP)
	$gui_label_tormentgemstone_value = GUICtrlCreateLabel('0', 428, 115, 36, 16, $SS_RIGHT)
	$gui_label_glacialstones_text = GUICtrlCreateLabel('Glacial Stones:', 310, 135, 118, 16, $SS_LEFTNOWORDWRAP)
	$gui_label_glacialstones_value = GUICtrlCreateLabel('0', 428, 135, 36, 16, $SS_RIGHT)
	$gui_label_destroyercores_text = GUICtrlCreateLabel('Destroyer Cores:', 310, 155, 118, 16, $SS_LEFTNOWORDWRAP)
	$gui_label_destroyercores_value = GUICtrlCreateLabel('0', 428, 155, 36, 16, $SS_RIGHT)
	$gui_label_diessachalices_text = GUICtrlCreateLabel('Diessa Chalices:', 310, 175, 118, 16, $SS_LEFTNOWORDWRAP)
	$gui_label_diessachalices_value = GUICtrlCreateLabel('0', 428, 175, 36, 16, $SS_RIGHT)
	$gui_label_rinrelics_text = GUICtrlCreateLabel('Rin Relics:', 310, 195, 118, 16, $SS_LEFTNOWORDWRAP)
	$gui_label_rinrelics_value = GUICtrlCreateLabel('0', 428, 195, 36, 16, $SS_RIGHT)
	$gui_label_warsupplies_text = GUICtrlCreateLabel('War Supplies:', 310, 215, 118, 16, $SS_LEFTNOWORDWRAP)
	$gui_label_warsupplies_value = GUICtrlCreateLabel('0', 428, 215, 36, 16, $SS_RIGHT)
	$gui_label_ministerialcommendations_text = GUICtrlCreateLabel('Min. Commendations:', 310, 235, 118, 16, $SS_LEFTNOWORDWRAP)
	$gui_label_ministerialcommendations_value = GUICtrlCreateLabel('0', 428, 235, 36, 16, $SS_RIGHT)
	$gui_label_jadebracelets_text = GUICtrlCreateLabel('Jade Bracelets:', 310, 255, 118, 16, $SS_LEFTNOWORDWRAP)
	$gui_label_jadebracelets_value = GUICtrlCreateLabel('0', 428, 255, 36, 16, $SS_RIGHT)
	$gui_label_jadeiteshards_text = GUICtrlCreateLabel('Jadeite Shards:', 310, 275, 118, 16, $SS_LEFTNOWORDWRAP)
	$gui_label_jadeiteshards_value = GUICtrlCreateLabel('0', 428, 275, 36, 16, $SS_RIGHT)
	$gui_label_lockpicksbroken_text = GUICtrlCreateLabel('Lockpicks broken:', 310, 295, 118, 16, $SS_LEFTNOWORDWRAP)
	$gui_label_lockpicksbroken_value = GUICtrlCreateLabel('0', 428, 295, 36, 16, $SS_RIGHT)

	$gui_label_chunksofdrakeflesh_text = GUICtrlCreateLabel('Drake Flesh Chunks:', 474, 35, 112, 16, $SS_LEFTNOWORDWRAP)
	$gui_label_chunksofdrakeflesh_value = GUICtrlCreateLabel('0', 586, 35, 36, 16, $SS_RIGHT)
	$gui_label_skalefins_text = GUICtrlCreateLabel('Skale Fins:', 474, 55, 112, 16, $SS_LEFTNOWORDWRAP)
	$gui_label_skalefins_value = GUICtrlCreateLabel('0', 586, 55, 36, 16, $SS_RIGHT)
	$gui_label_wintersdaygifts_text = GUICtrlCreateLabel('Wintersday Gifts:', 474, 75, 112, 16, $SS_LEFTNOWORDWRAP)
	$gui_label_wintersdaygifts_value = GUICtrlCreateLabel('0', 586, 75, 36, 16, $SS_RIGHT)
	$gui_label_birthdaycupcakes_text = GUICtrlCreateLabel('Birthday Cupcakes:', 474, 95, 112, 16, $SS_LEFTNOWORDWRAP)
	$gui_label_birthdaycupcakes_value = GUICtrlCreateLabel('0', 586, 95, 36, 16, $SS_RIGHT)
	$gui_label_trickortreats_text = GUICtrlCreateLabel('Trick or Treat Bags:', 474, 115, 112, 16, $SS_LEFTNOWORDWRAP)
	$gui_label_trickortreats_value = GUICtrlCreateLabel('0', 586, 115, 36, 16, $SS_RIGHT)
	$gui_label_pumpkinpieslices_text = GUICtrlCreateLabel('Slices of Pumpkin Pie:', 474, 135, 112, 16, $SS_LEFTNOWORDWRAP)
	$gui_label_pumpkinpieslices_value = GUICtrlCreateLabel('0', 586, 135, 36, 16, $SS_RIGHT)
	$gui_label_goldeneggs_text = GUICtrlCreateLabel('Golden Eggs:', 474, 155, 112, 16, $SS_LEFTNOWORDWRAP)
	$gui_label_goldeneggs_value = GUICtrlCreateLabel('0', 586, 155, 36, 16, $SS_RIGHT)
	$gui_label_honeycombs_text = GUICtrlCreateLabel('Honey Combs:', 474, 175, 112, 16, $SS_LEFTNOWORDWRAP)
	$gui_label_honeycombs_value = GUICtrlCreateLabel('0', 586, 175, 36, 16, $SS_RIGHT)
	$gui_label_fruitcakes_text = GUICtrlCreateLabel('Fruit Cakes:', 474, 195, 112, 16, $SS_LEFTNOWORDWRAP)
	$gui_label_fruitcakes_value = GUICtrlCreateLabel('0', 586, 195, 36, 16, $SS_RIGHT)
	$gui_label_sugarybluedrinks_text = GUICtrlCreateLabel('Sugary Blue Drinks:', 474, 215, 112, 16, $SS_LEFTNOWORDWRAP)
	$gui_label_sugarybluedrinks_value = GUICtrlCreateLabel('0', 586, 215, 36, 16, $SS_RIGHT)
	$gui_label_chocolatebunnies_text = GUICtrlCreateLabel('Chocolate Bunnies:', 474, 235, 112, 16, $SS_LEFTNOWORDWRAP)
	$gui_label_chocolatebunnies_value = GUICtrlCreateLabel('0', 586, 235, 36, 16, $SS_RIGHT)
	$gui_label_deliciouscakes_text = GUICtrlCreateLabel('Delicious Cakes:', 474, 255, 112, 16, $SS_LEFTNOWORDWRAP)
	$gui_label_deliciouscakes_value = GUICtrlCreateLabel('0', 586, 255, 36, 16, $SS_RIGHT)
	$gui_label_amberchunks_text = GUICtrlCreateLabel('Amber Chunks:', 474, 275, 112, 16, $SS_LEFTNOWORDWRAP)
	$gui_label_amberchunks_value = GUICtrlCreateLabel('0', 586, 275, 36, 16, $SS_RIGHT)
	$gui_label_greenitems_text = GUICtrlCreateLabel('Green items:', 474, 295, 112, 16, $SS_LEFTNOWORDWRAP)
	$gui_label_greenitems_value = GUICtrlCreateLabel('0', 586, 295, 36, 16, $SS_RIGHT)

	; === Titles ===
	$gui_group_titles = ThemedGroup('Titles', 300, 326, 330, 111)
	$gui_label_asuratitle_text = GUICtrlCreateLabel('Asura:', 310, 351, 118, 16, $SS_LEFTNOWORDWRAP)
	$gui_label_asuratitle_value = GUICtrlCreateLabel('0', 428, 351, 36, 16, $SS_RIGHT)
	$gui_label_deldrimortitle_text = GUICtrlCreateLabel('Deldrimor:', 310, 371, 118, 16, $SS_LEFTNOWORDWRAP)
	$gui_label_deldrimortitle_value = GUICtrlCreateLabel('0', 428, 371, 36, 16, $SS_RIGHT)
	$gui_label_norntitle_text = GUICtrlCreateLabel('Norn:', 310, 391, 118, 16, $SS_LEFTNOWORDWRAP)
	$gui_label_norntitle_value = GUICtrlCreateLabel('0', 428, 391, 36, 16, $SS_RIGHT)
	$gui_label_vanguardtitle_text = GUICtrlCreateLabel('Vanguard:', 310, 411, 118, 16, $SS_LEFTNOWORDWRAP)
	$gui_label_vanguardtitle_value = GUICtrlCreateLabel('0', 428, 411, 36, 16, $SS_RIGHT)

	$gui_label_kurzicktitle_text = GUICtrlCreateLabel('Kurzick:', 474, 351, 112, 16, $SS_LEFTNOWORDWRAP)
	$gui_label_kurzicktitle_value = GUICtrlCreateLabel('0', 586, 351, 36, 16, $SS_RIGHT)
	$gui_label_luxontitle_text = GUICtrlCreateLabel('Luxon:', 474, 371, 112, 16, $SS_LEFTNOWORDWRAP)
	$gui_label_luxontitle_value = GUICtrlCreateLabel('0', 586, 371, 36, 16, $SS_RIGHT)
	$gui_label_lightbringertitle_text = GUICtrlCreateLabel('Lightbringer:', 474, 391, 112, 16, $SS_LEFTNOWORDWRAP)
	$gui_label_lightbringertitle_value = GUICtrlCreateLabel('0', 586, 391, 36, 16, $SS_RIGHT)
	$gui_label_sunspeartitle_text = GUICtrlCreateLabel('Sunspear:', 474, 411, 112, 16, $SS_LEFTNOWORDWRAP)
	$gui_label_sunspeartitle_value = GUICtrlCreateLabel('0', 586, 411, 36, 16, $SS_RIGHT)
	$gui_stats_last_control = $gui_label_sunspeartitle_value

	CreateActionRecordingPanels()
EndFunc


;~ Settings of Action Recorder and Action Playback: they cover the statistics, which mean nothing for them
Func CreateActionRecordingPanels()
	Local $mainPage = $gui_pages[$GUI_PAGE_MAIN]

	; === Recorder ===
	$gui_panel_recorder = ThemedPanel(300, 10, 330, 427, $THEME_BG, $mainPage)
	ThemedGroup('Recorder', 0, 0, 330, 427)
	Local $label = GUICtrlCreateLabel('Record', 12, 26, 300, 16)
	GUICtrlSetColor($label, $THEME_TEXT_MUTED)
	CreateActionCategoryCheckboxes($gui_checkboxes_recorder, 44, 'Record')
	$gui_checkbox_recorder_killfoes = ThemedCheckbox('Kill foes on the way (skills 1 to 8)', 12, 178, 306)
	ThemedTip($gui_checkbox_recorder_killfoes, 'Saved with the recording, for Playback: like the vanquish bots, every foe in aggro range on the way' & @CRLF _
		& 'is killed by casting skills 1 to 8, and the loot is picked up after the fight.' & @CRLF _
		& 'Use a build that can be played from skill 1 to 8 (no combos). It can still be changed in Playback.')
	GUICtrlSetOnEvent($gui_checkbox_recorder_killfoes, 'GuiActionRecordingHandler')
	$label = GUICtrlCreateLabel('Campaign', 12, 206, 150, 16)
	GUICtrlSetColor($label, $THEME_TEXT_MUTED)
	$label = GUICtrlCreateLabel('Class', 168, 206, 150, 16)
	GUICtrlSetColor($label, $THEME_TEXT_MUTED)
	$gui_combo_recorder_campaign = ThemedCombo('', 12, 222, 150, 22, BitOR($CBS_DROPDOWNLIST, $WS_VSCROLL))
	ThemedTip($gui_combo_recorder_campaign, 'Campaign step: the file is named <index>_<campaign>_<class or faction>_<name>.json,' & @CRLF _
		& 'for the Campaign bots once moved to src/campaign. None: an ordinary recording, dated.')
	GUICtrlSetOnEvent($gui_combo_recorder_campaign, 'GuiActionRecordingHandler')
	$gui_combo_recorder_class = ThemedCombo('', 168, 222, 150, 22, BitOR($CBS_DROPDOWNLIST, $WS_VSCROLL))
	ThemedTip($gui_combo_recorder_class, 'Class the step is for. Every class: a generic step that every character plays.')
	GUICtrlSetOnEvent($gui_combo_recorder_class, 'GuiActionRecordingHandler')
	$label = GUICtrlCreateLabel('Faction', 12, 250, 150, 16)
	GUICtrlSetColor($label, $THEME_TEXT_MUTED)
	$label = GUICtrlCreateLabel('Step index', 168, 250, 150, 16)
	GUICtrlSetColor($label, $THEME_TEXT_MUTED)
	$gui_combo_recorder_faction = ThemedCombo('', 12, 266, 150, 22, $CBS_DROPDOWNLIST)
	ThemedTip($gui_combo_recorder_faction, 'Faction the step is for (Kurzick or Luxon side in Factions). None: every faction.')
	GUICtrlSetOnEvent($gui_combo_recorder_faction, 'GuiActionRecordingHandler')
	$gui_input_recorder_index = ThemedInput('', 168, 266, 150, 22, BitOR($ES_NUMBER, $ES_AUTOHSCROLL))
	ThemedTip($gui_input_recorder_index, 'Position of the step in the campaign: steps are played in index order.' & @CRLF _
		& 'A generic step and class steps can share an index: each character plays the one for its class, else the generic one.')
	Local $campaigns = '|' & $GUI_CAMPAIGN_NONE
	For $campaign In $CAMPAIGN_NAMES
		$campaigns &= '|' & $campaign
	Next
	GUICtrlSetData($gui_combo_recorder_campaign, $campaigns, $GUI_CAMPAIGN_NONE)
	Local $classes = '|' & $GUI_CAMPAIGN_EVERY_CLASS
	For $id = 1 To UBound($CAMPAIGN_PROFESSIONS) - 1
		$classes &= '|' & $CAMPAIGN_PROFESSIONS[$id]
	Next
	GUICtrlSetData($gui_combo_recorder_class, $classes, $GUI_CAMPAIGN_EVERY_CLASS)
	Local $factions = '|' & $GUI_CAMPAIGN_NONE
	For $faction In $CAMPAIGN_FACTIONS
		$factions &= '|' & $faction
	Next
	GUICtrlSetData($gui_combo_recorder_faction, $factions, $GUI_CAMPAIGN_NONE)

	$label = GUICtrlCreateLabel('Recording name', 12, 294, 300, 16)
	GUICtrlSetColor($label, $THEME_TEXT_MUTED)
	$gui_input_recorder_name = ThemedInput('', 12, 310, 306, 22)
	_GUICtrlEdit_SetCueBanner(GUICtrlGetHandle($gui_input_recorder_name), 'recording', True)
	ThemedTip($gui_input_recorder_name, 'Name of the recording. Without a campaign, the date is added to it.')
	$gui_label_recorder_file = GUICtrlCreateLabel('', 12, 338, 306, 46)
	GUICtrlSetColor($gui_label_recorder_file, $THEME_TEXT_MUTED)
	$gui_button_recorder_folder = FlatButton('Open recordings folder', 12, 388, 306, 24)
	GUICtrlSetOnEvent($gui_button_recorder_folder, 'GuiActionRecordingHandler')
	$gui_dummy_recordername = GUICtrlCreateDummy()
	GUICtrlSetOnEvent($gui_dummy_recordername, 'GuiActionRecordingHandler')

	; === Playback ===
	$gui_panel_playback = ThemedPanel(300, 10, 330, 427, $THEME_BG, $mainPage)
	ThemedGroup('Playback', 0, 0, 330, 427)
	$label = GUICtrlCreateLabel('Recording', 12, 26, 300, 16)
	GUICtrlSetColor($label, $THEME_TEXT_MUTED)
	$gui_combo_playback_file = ThemedCombo('', 12, 44, 228, 22, BitOR($CBS_DROPDOWNLIST, $WS_VSCROLL))
	$gui_button_playback_refresh = FlatButton('Refresh', 246, 44, 72, 22)
	$gui_label_playback_details = GUICtrlCreateLabel('', 12, 72, 306, 84)
	$label = GUICtrlCreateLabel('Replay', 12, 160, 300, 16)
	GUICtrlSetColor($label, $THEME_TEXT_MUTED)
	CreateActionCategoryCheckboxes($gui_checkboxes_playback, 178, 'Replay')
	$gui_checkbox_playback_killfoes = ThemedCheckbox('Kill foes on the way (skills 1 to 8)', 12, 310, 306)
	ThemedTip($gui_checkbox_playback_killfoes, 'Like the vanquish bots: every foe in aggro range on the way is killed by casting skills 1 to 8,' & @CRLF _
		& 'and the loot is picked up after the fight. Use a build that can be played from skill 1 to 8 (no combos).' & @CRLF _
		& 'Choosing a recording ticks it as it was recorded. Consets and summoning stones follow the Options tab.')
	GUICtrlSetOnEvent($gui_checkbox_playback_killfoes, 'GuiActionRecordingHandler')
	$label = GUICtrlCreateLabel('Complete at', 12, 342, 80, 16)
	GUICtrlSetColor($label, $THEME_TEXT_MUTED)
	Local $completions = ''
	For $i = 0 To UBound($ACTION_COMPLETIONS) - 1
		$completions &= '|' & $ACTION_COMPLETIONS[$i][1]
	Next
	$gui_combo_playback_completion = ThemedCombo('', 92, 338, 226, 22, $CBS_DROPDOWNLIST)
	GUICtrlSetData($gui_combo_playback_completion, $completions, $ACTION_COMPLETIONS[0][1])
	ThemedTip($gui_combo_playback_completion, 'End of the recording: done when every action has been replayed.' & @CRLF _
		& 'Final map reached: done as soon as the last map of the recording is loaded, failed if the playback ends elsewhere.' & @CRLF _
		& 'Map vanquished: done as soon as the map is vanquished (hard mode), failed if it is not at the end.' & @CRLF _
		& 'Tick Loop Runs on the Options tab to replay the recording again and again.')
	GUICtrlSetOnEvent($gui_combo_playback_completion, 'GuiActionRecordingHandler')
	$gui_button_playback_folder = FlatButton('Open recordings folder', 12, 388, 306, 24)
	GUICtrlSetOnEvent($gui_combo_playback_file, 'GuiActionRecordingHandler')
	GUICtrlSetOnEvent($gui_button_playback_refresh, 'GuiActionRecordingHandler')
	GUICtrlSetOnEvent($gui_button_playback_folder, 'GuiActionRecordingHandler')

	; === Campaign ===
	$gui_panel_campaign = ThemedPanel(300, 10, 330, 427, $THEME_BG, $mainPage)
	ThemedGroup('Campaign', 0, 0, 330, 427)
	$label = GUICtrlCreateLabel('Class', 12, 26, 150, 16)
	GUICtrlSetColor($label, $THEME_TEXT_MUTED)
	$label = GUICtrlCreateLabel('Faction', 168, 26, 150, 16)
	GUICtrlSetColor($label, $THEME_TEXT_MUTED)
	$gui_combo_campaign_class = ThemedCombo('', 12, 44, 150, 22, BitOR($CBS_DROPDOWNLIST, $WS_VSCROLL))
	ThemedTip($gui_combo_campaign_class, 'Class steps played: the ones of this class, the generic ones otherwise.' & @CRLF _
		& 'Character''s class: the primary profession of the character, read when the campaign starts.')
	$classes = '|' & $GUI_CAMPAIGN_CHARACTER_CLASS
	For $id = 1 To UBound($CAMPAIGN_PROFESSIONS) - 1
		$classes &= '|' & $CAMPAIGN_PROFESSIONS[$id]
	Next
	GUICtrlSetData($gui_combo_campaign_class, $classes, $GUI_CAMPAIGN_CHARACTER_CLASS)
	$gui_combo_campaign_faction = ThemedCombo('', 168, 44, 150, 22, $CBS_DROPDOWNLIST)
	ThemedTip($gui_combo_campaign_faction, 'Faction steps played (Kurzick or Luxon side in Factions). None: faction steps are skipped.')
	GUICtrlSetData($gui_combo_campaign_faction, $factions, $GUI_CAMPAIGN_NONE)
	$label = GUICtrlCreateLabel('Resume from step', 12, 76, 300, 16)
	GUICtrlSetColor($label, $THEME_TEXT_MUTED)
	$gui_combo_campaign_start = ThemedCombo('', 12, 94, 306, 22, BitOR($CBS_DROPDOWNLIST, $WS_VSCROLL))
	ThemedTip($gui_combo_campaign_start, 'First step played. It moves on after each step played: a stopped campaign goes on where it stopped,' & @CRLF _
		& 'and goes back to the first step once the campaign is complete.')
	$label = GUICtrlCreateLabel('Stop after step', 12, 124, 300, 16)
	GUICtrlSetColor($label, $THEME_TEXT_MUTED)
	$gui_combo_campaign_stop = ThemedCombo('', 12, 142, 306, 22, BitOR($CBS_DROPDOWNLIST, $WS_VSCROLL))
	ThemedTip($gui_combo_campaign_stop, 'Last step played before the bot pauses')
	$label = GUICtrlCreateLabel('Steps (> : played by the chosen class and faction)', 12, 174, 306, 16)
	GUICtrlSetColor($label, $THEME_TEXT_MUTED)
	$gui_edit_campaign_steps = ThemedEdit('', 12, 192, 306, 150, BitOR($ES_MULTILINE, $ES_READONLY, $WS_VSCROLL))
	$gui_label_campaign_details = GUICtrlCreateLabel('', 12, 348, 306, 34)
	GUICtrlSetColor($gui_label_campaign_details, $THEME_TEXT_MUTED)
	$gui_button_campaign_refresh = FlatButton('Reload steps', 12, 388, 150, 24)
	ThemedTip($gui_button_campaign_refresh, 'Read the recordings of the src folders again, after moving files there')
	$gui_button_campaign_folder = FlatButton('Open campaign folder', 168, 388, 150, 24)
	GUICtrlSetOnEvent($gui_combo_campaign_class, 'GuiCampaignHandler')
	GUICtrlSetOnEvent($gui_combo_campaign_faction, 'GuiCampaignHandler')
	GUICtrlSetOnEvent($gui_combo_campaign_start, 'GuiCampaignHandler')
	GUICtrlSetOnEvent($gui_combo_campaign_stop, 'GuiCampaignHandler')
	GUICtrlSetOnEvent($gui_button_campaign_refresh, 'GuiCampaignHandler')
	GUICtrlSetOnEvent($gui_button_campaign_folder, 'GuiCampaignHandler')

	GUISwitch($mainPage)
EndFunc


;~ One checkbox per kind of action, in two columns
Func CreateActionCategoryCheckboxes(ByRef $checkboxes, $y, $verb)
	Local $rows = Ceiling(UBound($ACTION_CATEGORIES) / 2)
	For $i = 0 To UBound($ACTION_CATEGORIES) - 1
		Local $column = Floor($i / $rows), $row = Mod($i, $rows)
		$checkboxes[$i] = ThemedCheckbox($ACTION_CATEGORIES[$i][1], 12 + $column * 156, $y + $row * 22, 152)
		ThemedTip($checkboxes[$i], $verb & ': ' & $ACTION_CATEGORIES[$i][2])
		GUICtrlSetOnEvent($checkboxes[$i], 'GuiActionRecordingHandler')
	Next
EndFunc


;~ Show the panel of the selected tool, with its saved settings
Func UpdateActionRecordingPanels()
	Local $recorder = $farm_name == $GUI_FARM_ACTION_RECORDER
	Local $playback = $farm_name == $GUI_FARM_ACTION_PLAYBACK
	Local $campaign = MapExists($campaign_farms, $farm_name)
	If $recorder Then
		SetActionCategoryCheckboxes($gui_checkboxes_recorder, ActionRecordingCategories('recorder'))
		GUICtrlSetState($gui_checkbox_recorder_killfoes, ActionRecordingSetting('recorder', 'kill_foes', '0') == '1' ? $GUI_CHECKED : $GUI_UNCHECKED)
		; The index first: changing the name saves both inputs
		GUICtrlSetData($gui_input_recorder_index, ActionRecordingSetting('recorder', 'index', '1'))
		GUICtrlSetData($gui_input_recorder_name, ActionRecordingSetting('recorder', 'name', ''))
		Local $recorderCampaign = ActionRecordingSetting('recorder', 'campaign', '')
		GUICtrlSetData($gui_combo_recorder_campaign, $recorderCampaign == '' ? $GUI_CAMPAIGN_NONE : $recorderCampaign)
		Local $recorderProfession = ActionRecordingProfessionID(ActionRecordingSetting('recorder', 'class', ''))
		GUICtrlSetData($gui_combo_recorder_class, $recorderProfession > 0 ? ActionRecordingProfessionName($recorderProfession) : $GUI_CAMPAIGN_EVERY_CLASS)
		Local $recorderFaction = ActionRecordingFactionName(ActionRecordingSetting('recorder', 'faction', ''))
		GUICtrlSetData($gui_combo_recorder_faction, $recorderFaction == '' ? $GUI_CAMPAIGN_NONE : $recorderFaction)
		UpdateRecorderFileLabel()
	EndIf
	If $campaign Then RefreshCampaignPanel()
	If $playback Then
		GUICtrlSetData($gui_combo_playback_completion, ActionRecordingCompletionLabel(ActionRecordingCompletion()))
		; Fills the ticks too, from the settings and the chosen recording
		RefreshPlaybackFiles()
	EndIf
	; The statistics labels would paint through the panel when they refresh: hide them instead of covering them
	SetStatisticsVisible(Not ($recorder Or $playback Or $campaign))
	GUISetState($recorder ? @SW_SHOW : @SW_HIDE, $gui_panel_recorder)
	GUISetState($playback ? @SW_SHOW : @SW_HIDE, $gui_panel_playback)
	GUISetState($campaign ? @SW_SHOW : @SW_HIDE, $gui_panel_campaign)
	; GUISetState makes the panel the current window: the main window must stay current
	GUISwitch($gui_botshub)
EndFunc


;~ Tick the checkboxes of the kinds of actions from saved settings
Func SetActionCategoryCheckboxes(ByRef $checkboxes, $categories)
	For $i = 0 To UBound($ACTION_CATEGORIES) - 1
		GUICtrlSetState($checkboxes[$i], $categories[$ACTION_CATEGORIES[$i][0]] ? $GUI_CHECKED : $GUI_UNCHECKED)
	Next
EndFunc


;~ Playback ticks: the saved ones, except the kinds of actions missing from the chosen recording, which are unticked and greyed out
Func ShowPlaybackSettings($header)
	Local $ticked = ActionRecordingCategories('playback')
	Local $recorded = IsMap($header) ? ActionRecordingRecordedCategories($header) : Null
	For $i = 0 To UBound($ACTION_CATEGORIES) - 1
		Local $key = $ACTION_CATEGORIES[$i][0]
		Local $inRecording = IsMap($recorded) ? $recorded[$key] : True
		ThemeSetEnabled($gui_checkboxes_playback[$i], $inRecording)
		; Brackets needed: AutoIt reads 'a And b ? x : y' as 'a And (b ? x : y)'
		GUICtrlSetState($gui_checkboxes_playback[$i], ($inRecording And $ticked[$key]) ? $GUI_CHECKED : $GUI_UNCHECKED)
	Next
	GUICtrlSetState($gui_checkbox_playback_killfoes, ActionRecordingSetting('playback', 'kill_foes', '0') == '1' ? $GUI_CHECKED : $GUI_UNCHECKED)
EndFunc


;~ A newly chosen recording brings its settings: everything it contains is ticked, kill foes as it was recorded
Func ApplyRecordingToPlaybackSettings($fileName)
	Local $header = ReadPlaybackHeader($fileName)
	If Not IsMap($header) Then Return
	Local $recorded = ActionRecordingRecordedCategories($header)
	For $i = 0 To UBound($ACTION_CATEGORIES) - 1
		ActionRecordingSetSetting('playback', $ACTION_CATEGORIES[$i][0], $recorded[$ACTION_CATEGORIES[$i][0]] ? 1 : 0)
	Next
	ActionRecordingSetSetting('playback', 'kill_foes', ActionRecordingKillFoes($header) ? 1 : 0)
EndFunc


;~ Show or hide the Items collected and Titles groups
Func SetStatisticsVisible($visible)
	If $gui_stats_hidden == Not $visible Then Return
	$gui_stats_hidden = Not $visible
	For $controlID = $gui_stats_first_control + 1 To $gui_stats_last_control
		GUICtrlSetState($controlID, $visible ? $GUI_SHOW : $GUI_HIDE)
	Next
EndFunc


;~ Fill the recordings list, keeping the chosen one
Func RefreshPlaybackFiles()
	Local $files = ActionRecordingList()
	Local $chosen = ActionRecordingSetting('playback', 'file', '')
	Local $found = False
	Local $list = ''
	For $file In $files
		$list &= '|' & $file
		If $file == $chosen Then $found = True
	Next
	If Not $found Then $chosen = UBound($files) > 0 ? $files[0] : ''
	GUICtrlSetData($gui_combo_playback_file, $list == '' ? '|' : $list, $chosen)
	; The saved recording is gone: the newest one is chosen, with its settings
	If $chosen <> ActionRecordingSetting('playback', 'file', '') Then
		ActionRecordingSetSetting('playback', 'file', $chosen)
		ApplyRecordingToPlaybackSettings($chosen)
	EndIf
	UpdatePlaybackDetails()
EndFunc


;~ Summary of the chosen recording, read from its first line only, and the playback ticks that go with it
Func UpdatePlaybackDetails()
	Local $header = ReadPlaybackHeader(GUICtrlRead($gui_combo_playback_file))
	ShowPlaybackSettings($header)
	GUICtrlSetData($gui_label_playback_details, IsMap($header) ? RecordingDetails($header) : $header)
EndFunc


;~ Summary of a recording, from its header
Func RecordingDetails($header)
	Local $start = ActionValue($header, 'start', Null)
	Local $party = ActionValue($header, 'party', Null)
	Local $heroes = ActionValue($party, 'heroes', Null)
	Local $details = 'Recorded on ' & ActionValue($header, 'created', '?') & @CRLF _
		& 'Start: ' & ActionValue($start, 'map_name', '?') & (ActionValue($start, 'hard_mode', False) ? ' (hard mode)' : '') & @CRLF _
		& 'Length: ' & ConvertTimeToMinutesString(ActionValue($header, 'duration_ms', 0)) & ', ' & ActionValue($header, 'event_count', 0) & ' events' _
		& ', heroes: ' & (IsArray($heroes) ? UBound($heroes) : 0) & @CRLF _
		& 'Packet capture: ' & (ActionValue($header, 'packet_capture', False) ? 'yes' : 'no - no dialogs, NPC talks, pickups or travel')
	If ActionValue($header, 'vanquished', False) Then $details &= @CRLF & 'Ends with the map vanquished'
	If ActionRecordingKillFoes($header) Then $details &= @CRLF & 'Recorded to kill foes on the way'
	Return $details
EndFunc


;~ Header of a recording of the recordings folder, or the text to show when there is none
Func ReadPlaybackHeader($fileName)
	If $fileName == '' Then Return 'No recording yet: record one with Action Recorder.'
	Return ActionRecordingReadHeader($ACTION_RECORDING_FOLDER & $fileName)
EndFunc


;~ Recorder and playback settings
Func GuiActionRecordingHandler()
	For $i = 0 To UBound($ACTION_CATEGORIES) - 1
		If @GUI_CtrlId == $gui_checkboxes_recorder[$i] Then
			ActionRecordingSetSetting('recorder', $ACTION_CATEGORIES[$i][0], GUICtrlRead(@GUI_CtrlId) == $GUI_CHECKED ? 1 : 0)
			Return
		EndIf
		If @GUI_CtrlId == $gui_checkboxes_playback[$i] Then
			ActionRecordingSetSetting('playback', $ACTION_CATEGORIES[$i][0], GUICtrlRead(@GUI_CtrlId) == $GUI_CHECKED ? 1 : 0)
			Return
		EndIf
	Next
	Switch @GUI_CtrlId
		Case $gui_dummy_recordername
			ActionRecordingSetSetting('recorder', 'name', StringStripWS(GUICtrlRead($gui_input_recorder_name), 3))
			ActionRecordingSetSetting('recorder', 'index', Int(GUICtrlRead($gui_input_recorder_index)))
			UpdateRecorderFileLabel()
		Case $gui_combo_recorder_campaign
			Local $campaign = GUICtrlRead($gui_combo_recorder_campaign)
			ActionRecordingSetSetting('recorder', 'campaign', $campaign == $GUI_CAMPAIGN_NONE ? '' : $campaign)
			UpdateRecorderFileLabel()
		Case $gui_combo_recorder_class
			Local $class = GUICtrlRead($gui_combo_recorder_class)
			ActionRecordingSetSetting('recorder', 'class', $class == $GUI_CAMPAIGN_EVERY_CLASS ? '' : $class)
			UpdateRecorderFileLabel()
		Case $gui_combo_recorder_faction
			Local $faction = GUICtrlRead($gui_combo_recorder_faction)
			ActionRecordingSetSetting('recorder', 'faction', $faction == $GUI_CAMPAIGN_NONE ? '' : $faction)
			UpdateRecorderFileLabel()
		Case $gui_combo_playback_file
			Local $fileName = GUICtrlRead($gui_combo_playback_file)
			If $fileName <> ActionRecordingSetting('playback', 'file', '') Then
				ActionRecordingSetSetting('playback', 'file', $fileName)
				ApplyRecordingToPlaybackSettings($fileName)
			EndIf
			UpdatePlaybackDetails()
		Case $gui_checkbox_recorder_killfoes
			ActionRecordingSetSetting('recorder', 'kill_foes', GUICtrlRead($gui_checkbox_recorder_killfoes) == $GUI_CHECKED ? 1 : 0)
		Case $gui_button_playback_refresh
			RefreshPlaybackFiles()
		Case $gui_checkbox_playback_killfoes
			ActionRecordingSetSetting('playback', 'kill_foes', GUICtrlRead($gui_checkbox_playback_killfoes) == $GUI_CHECKED ? 1 : 0)
		Case $gui_combo_playback_completion
			Local $chosenLabel = GUICtrlRead($gui_combo_playback_completion)
			For $i = 0 To UBound($ACTION_COMPLETIONS) - 1
				If $ACTION_COMPLETIONS[$i][1] == $chosenLabel Then ActionRecordingSetSetting('playback', 'completion', $ACTION_COMPLETIONS[$i][0])
			Next
		Case $gui_button_recorder_folder, $gui_button_playback_folder
			DirCreate($ACTION_RECORDING_FOLDER)
			ShellExecute($ACTION_RECORDING_FOLDER)
	EndSwitch
EndFunc


;~ Name of the next recording, and the campaign settings usable only when recording a campaign step
Func UpdateRecorderFileLabel()
	Local $campaign = ActionRecordingSetting('recorder', 'campaign', '') <> ''
	ThemeSetEnabled($gui_combo_recorder_class, $campaign)
	ThemeSetEnabled($gui_combo_recorder_faction, $campaign)
	ThemeSetEnabled($gui_input_recorder_index, $campaign)
	GUICtrlSetData($gui_label_recorder_file, 'File: ' & ActionRecorderFileBaseName() & ($campaign ? '.json' : '_<date>.json') & @CRLF _
		& ($campaign ? 'Move it to src/campaign when it is done.' : 'Move it to a src folder (farms, runs...) to make it a bot.') & @CRLF _
		& 'Press Start and play. Pause the bot to end the recording.')
EndFunc


;~ Campaign of the selected bot, '' when it is not a campaign bot
Func SelectedCampaign()
	If Not MapExists($campaign_farms, $farm_name) Then Return ''
	Return $campaign_farms[$farm_name]
EndFunc


;~ Settings and steps of the selected campaign
Func RefreshCampaignPanel()
	Local $campaign = SelectedCampaign()
	If $campaign == '' Then Return
	Local $class = CampaignSetting($campaign, 'class', $CAMPAIGN_CLASS_AUTO)
	Local $profession = $class == $CAMPAIGN_CLASS_AUTO ? 0 : ActionRecordingProfessionID($class)
	GUICtrlSetData($gui_combo_campaign_class, $profession > 0 ? ActionRecordingProfessionName($profession) : $GUI_CAMPAIGN_CHARACTER_CLASS)
	Local $faction = ActionRecordingFactionName(CampaignSetting($campaign, 'faction', ''))
	GUICtrlSetData($gui_combo_campaign_faction, $faction == '' ? $GUI_CAMPAIGN_NONE : $faction)

	Local $campaigns = CampaignReadSteps()
	Local $skipped = @extended
	Local $steps[0][5]
	If MapExists($campaigns, $campaign) Then $steps = $campaigns[$campaign]
	Local $start = Number(CampaignSetting($campaign, 'start', '0'))
	Local $stop = Number(CampaignSetting($campaign, 'stop', '0'))
	Local $startList = '', $startLabel = ''
	Local $stopList = '|' & $GUI_CAMPAIGN_LAST_STEP, $stopLabel = $GUI_CAMPAIGN_LAST_STEP
	Local $lines = '', $stepCount = 0, $playedCount = 0
	Local $row = 0
	While $row < UBound($steps)
		Local $lastRow = CampaignStepLastRow($steps, $row)
		Local $label = CampaignStepLabel($steps, $row)
		$stepCount += 1
		$startList &= '|' & $label
		$stopList &= '|' & $label
		If $startLabel == '' And $steps[$row][0] >= $start Then $startLabel = $label
		If $steps[$row][0] == $stop Then $stopLabel = $label
		; The character's class is only known when the campaign starts
		Local $chosen = $profession > 0 ? CampaignStepRecording($steps, $row, $lastRow, $profession, $faction) : -1
		If $chosen <> -1 Then $playedCount += 1
		For $stepRow = $row To $lastRow
			$lines &= ($stepRow == $chosen ? '> ' : '   ') & StringFormat('%04d', $steps[$stepRow][0]) & '  ' _
				& ActionRecordingCampaignSlot($steps[$stepRow][1], $steps[$stepRow][2]) & '  ' & $steps[$stepRow][3] & @CRLF
		Next
		$row = $lastRow + 1
	WEnd
	If $startLabel == '' And $stepCount > 0 Then $startLabel = CampaignStepLabel($steps, 0)
	If $stepCount == 0 Then $lines = 'No steps yet.' & @CRLF & 'Record them with Action Recorder, choosing ' & $campaign _
		& ' as campaign, then move the files to src/campaign and press Reload.'
	GUICtrlSetData($gui_combo_campaign_start, $startList == '' ? '|' : $startList, $startLabel)
	GUICtrlSetData($gui_combo_campaign_stop, $stopList, $stopLabel)
	GUICtrlSetData($gui_edit_campaign_steps, $lines)

	Local $details = $stepCount & ' step(s), ' & UBound($steps) & ' recording(s)'
	If $profession > 0 Then $details &= ', ' & $playedCount & ' step(s) for this class'
	If $skipped > 0 Then $details &= @CRLF & $skipped & ' file(s) of src/campaign left out: their name does not start with <index>_<campaign>_'
	GUICtrlSetData($gui_label_campaign_details, $details)
EndFunc


;~ Index at the start of a step label, 0 for any other text
Func CampaignLabelIndex($label)
	If Not StringRegExp($label, '^\d+') Then Return 0
	Return Number(StringRegExpReplace($label, '^(\d+).*$', '$1'))
EndFunc


;~ Campaign bot settings
Func GuiCampaignHandler()
	Local $campaign = SelectedCampaign()
	Switch @GUI_CtrlId
		Case $gui_combo_campaign_class
			If $campaign == '' Then Return
			Local $class = GUICtrlRead($gui_combo_campaign_class)
			CampaignSetSetting($campaign, 'class', $class == $GUI_CAMPAIGN_CHARACTER_CLASS ? $CAMPAIGN_CLASS_AUTO : $class)
			RefreshCampaignPanel()
		Case $gui_combo_campaign_faction
			If $campaign == '' Then Return
			Local $faction = GUICtrlRead($gui_combo_campaign_faction)
			CampaignSetSetting($campaign, 'faction', $faction == $GUI_CAMPAIGN_NONE ? '' : $faction)
			RefreshCampaignPanel()
		Case $gui_combo_campaign_start
			If $campaign == '' Then Return
			CampaignSetSetting($campaign, 'start', CampaignLabelIndex(GUICtrlRead($gui_combo_campaign_start)))
		Case $gui_combo_campaign_stop
			If $campaign == '' Then Return
			CampaignSetSetting($campaign, 'stop', CampaignLabelIndex(GUICtrlRead($gui_combo_campaign_stop)))
		Case $gui_button_campaign_refresh
			ReloadRecordedBots()
		Case $gui_button_campaign_folder
			DirCreate($CAMPAIGN_FOLDER)
			ShellExecute($CAMPAIGN_FOLDER)
	EndSwitch
EndFunc


;~ Read the recordings of the src folders again: new recorded bots and campaigns show up, removed ones go away
Func ReloadRecordedBots()
	If $runtime_status == 'RUNNING' Then
		Warn('Pause the bot before reloading the recordings')
		Return
	EndIf
	RegisterRecordedBots()
	CatalogInit($farm_map, $recorded_bot_rows)
	; Bot indexes changed with the catalog
	Local $noVariants[]
	$nav_last_variant = $noVariants
	If MapExists($farm_map, $farm_name) Then
		$gui_selected_bot = CatalogBotIndexOfFarm($farm_name)
	Else
		$farm_name = ''
		$gui_selected_bot = -1
	EndIf
	BuildNavigationTree()
	ApplyConfigToGUI()
	Info('Recordings reloaded: ' & UBound($recorded_bot_files) & ' recorded bot(s), ' & UBound($campaign_farms) & ' campaign(s)')
EndFunc


;~ Options tab
Func CreateOptionsPage()
	$gui_group_runoptions = ThemedGroup('Run options', 16, 10, 295, 155)
	$gui_checkbox_loopruns = ThemedCheckbox('Loop Runs', 26, 31)
	$gui_checkbox_hardmode = ThemedCheckbox('Hard Mode', 26, 56)
	$gui_label_weaponslot = GUICtrlCreateLabel('Use weapon slot for farm:', 26, 85)
	$gui_combo_weaponslot = ThemedCombo('0', 175, 81, 30, 20, BitOR($CBS_DROPDOWNLIST, $WS_VSCROLL))
	GUICtrlSetData($gui_combo_weaponslot, $AVAILABLE_WEAPON_SLOTS, '0')
	$gui_label_bagscount = GUICtrlCreateLabel('Use bags:', 26, 110)
	$gui_combo_bagscount = ThemedCombo('5', 175, 106, 30, 20, BitOR($CBS_DROPDOWNLIST, $WS_VSCROLL))
	GUICtrlSetData($gui_combo_bagscount, $AVAILABLE_BAG_COUNTS, '5')
	$gui_label_traveldistrict = GUICtrlCreateLabel('Travel district:', 26, 135)
	$gui_combo_districtchoice = ThemedCombo('Default', 175, 131, 95, 20, BitOR($CBS_DROPDOWNLIST, $WS_VSCROLL))
	GUICtrlSetData($gui_combo_districtchoice, $AVAILABLE_DISTRICTS, 'Default')

	$gui_checkbox_emergencytravel = ThemedCheckbox('Emergency Travel', 175, 31)
	ThemeSetEnabled($gui_checkbox_emergencytravel, False)

	$gui_group_itemoptions = ThemedGroup('Inventory management options', 16, 176, 295, 235)
	$gui_checkbox_sortitems = ThemedCheckbox('Sort items', 26, 196)
	$gui_checkbox_salvageintocomponents = ThemedCheckbox('Salvage into components', 26, 226)
	ThemeSetEnabled($gui_checkbox_salvageintocomponents, False)
	$gui_checkbox_farmmaterialsmidrun = ThemedCheckbox('Salvage during run', 26, 256)
	$gui_label_salvagekits = GUICtrlCreateLabel('Salvage kits:', 26, 289)
	$gui_combo_salvagekits = ThemedCombo('12', 95, 286, 40, 20, BitOR($CBS_DROPDOWNLIST, $WS_VSCROLL))
	GUICtrlSetData($gui_combo_salvagekits, $KIT_AMOUNT_CHOICE, '12')
	ThemeSetEnabled($gui_label_salvagekits, False)
	GUICtrlSetState($gui_combo_salvagekits, $GUI_DISABLE)
	$gui_label_identificationkits = GUICtrlCreateLabel('Identification kits:', 150, 289, 96, 16)
	$gui_combo_identificationkits = ThemedCombo('4', 250, 286, 40, 20, BitOR($CBS_DROPDOWNLIST, $WS_VSCROLL))
	GUICtrlSetData($gui_combo_identificationkits, $KIT_AMOUNT_CHOICE, '4')
	ThemeSetEnabled($gui_label_identificationkits, False)
	GUICtrlSetState($gui_combo_identificationkits, $GUI_DISABLE)
	$gui_checkbox_usescrolls = ThemedCheckbox('Use scrolls to enter elite zones', 26, 316)
	$gui_checkbox_collectdata = ThemedCheckbox('Collect data into database', 26, 346)

	$gui_group_factionoptions = ThemedGroup('Faction options', 325, 10, 295, 105)
	$gui_radiobutton_donatepoints = ThemedRadio('Donate Kurzick/Luxon points to alliance', 345, 31)
	$gui_radiobutton_buyfactionresources = ThemedRadio('Buy Amber Chunks/Jadeite Shards', 345, 56)
	$gui_radiobutton_buyfactionscrolls = ThemedRadio('Buy Urgoz''s Warren/The Deep Passage scrolls', 345, 81)
	GUICtrlSetState($gui_radiobutton_donatepoints, $GUI_CHECKED)

	$gui_group_otheroptions = ThemedGroup('Other options', 325, 124, 295, 304)
	$gui_checkbox_useconsumables = ThemedCheckbox('Use optional consumables', 350, 142)
	$gui_checkbox_useconsets = ThemedCheckbox('Use consets', 350, 167)
	$gui_checkbox_usetrifecta = ThemedCheckbox('Use Heroes'' Trifecta', 350, 192)
	$gui_checkbox_usefeast = ThemedCheckbox('Use Empowering Feast', 350, 217)
	$gui_checkbox_usescoutingitems = ThemedCheckbox('Use Bird''s Eye Compass + Stalker''s Ration', 350, 242)
	$gui_checkbox_uselegionnaire = ThemedCheckbox('Use Legionnaire summon', 350, 267)
	$gui_button_openstorage = FlatButton('Open Storage', 346, 293, 252, 24)
	$gui_checkbox_gooffline = ThemedCheckbox('Go offline when bot starts', 350, 320)
	$gui_checkbox_flashwhisper = ThemedCheckbox('Flash taskbar on whisper', 350, 342)
	$gui_renderbutton = FlatButton('Rendering enabled', 346, 366, 252, 24)

	ThemedTip($gui_checkbox_farmmaterialsmidrun, 'Salvage items during runs to save space. Bot will take some salvage kits in inventory for that.')
	ThemedTip($gui_checkbox_useconsumables, 'If bot uses consumables (cake, pie, speed boosts, etc), it will do it automatically.')
	ThemedTip($gui_checkbox_useconsets, 'If bot can use consets, it will do it automatically.')
	ThemedTip($gui_checkbox_usetrifecta, 'Keeps the three conset effects up in explorable areas with Heroes'' Trifecta, in normal and hard mode.' & @CRLF _
		& 'If consets are ticked too, they are used by the bots that support them once no Trifecta is left in the bags.')
	ThemedTip($gui_checkbox_usefeast, 'Keeps the Empowering Feast effects up in explorable areas.')
	ThemedTip($gui_checkbox_usescoutingitems, 'Keeps Bird''s Eye Compass and Stalker''s Ration effects up in explorable areas.' & @CRLF _
		& 'The infinite versions are used first, then the normal ones. Items must be in the bags.')
	ThemedTip($gui_checkbox_uselegionnaire, 'If enabled, farms that support summoning stones will summon the Legionnaire via the Legionnaire Summoning Crystal.')
	ThemedTip($gui_button_openstorage, 'Open Xunlai storage window. Works remotely - view only from explorable areas.')
	ThemedTip($gui_checkbox_gooffline, 'Set your status to offline in the friends list when the bot starts.')
	ThemedTip($gui_checkbox_flashwhisper, 'Flash the GW taskbar button when an incoming whisper is received while the window is not focused.')
	ThemedTip($gui_checkbox_usescrolls, 'Automatically uses scrolls required to enter elite zones (UW, FoW, Urgoz, Deep)')
	ThemedTip($gui_checkbox_sortitems, 'Sorts items in inventory to optimize space before loot management.')
	ThemedTip($gui_checkbox_collectdata, 'Collects data into SQLite database. Requires SQLite to be installed and configured. Keep unticked if unsure.')
	Local $factionPointsUsageTooltip = 'Option on how to spend faction points earned in Kurzick/Luxon farms'
	ThemedTip($gui_radiobutton_donatepoints, $factionPointsUsageTooltip)
	ThemedTip($gui_radiobutton_buyfactionresources, $factionPointsUsageTooltip)
	ThemedTip($gui_radiobutton_buyfactionscrolls, $factionPointsUsageTooltip)
	Local $weaponSlotTooltip = 'Choose a weapon slot to use - 0 means it will use the current weapon slot'
	ThemedTip($gui_label_weaponslot, $weaponSlotTooltip)
	ThemedTip($gui_combo_weaponslot, $weaponSlotTooltip)
	ThemedTip($gui_renderbutton, 'Disabling rendering can reduce power consumption')

	GUICtrlSetOnEvent($gui_checkbox_loopruns, 'GuiOptionsHandler')
	GUICtrlSetOnEvent($gui_checkbox_hardmode, 'GuiOptionsHandler')
	GUICtrlSetOnEvent($gui_checkbox_farmmaterialsmidrun, 'GuiOptionsHandler')
	GUICtrlSetOnEvent($gui_checkbox_useconsumables, 'GuiOptionsHandler')
	GUICtrlSetOnEvent($gui_checkbox_useconsets, 'GuiOptionsHandler')
	GUICtrlSetOnEvent($gui_checkbox_usescrolls, 'GuiOptionsHandler')
	GUICtrlSetOnEvent($gui_checkbox_uselegionnaire, 'GuiOptionsHandler')
	GUICtrlSetOnEvent($gui_checkbox_usescoutingitems, 'GuiOptionsHandler')
	GUICtrlSetOnEvent($gui_checkbox_usetrifecta, 'GuiOptionsHandler')
	GUICtrlSetOnEvent($gui_checkbox_usefeast, 'GuiOptionsHandler')
	GUICtrlSetOnEvent($gui_checkbox_gooffline, 'GuiOptionsHandler')
	GUICtrlSetOnEvent($gui_checkbox_flashwhisper, 'GuiOptionsHandler')
	GUICtrlSetOnEvent($gui_checkbox_sortitems, 'GuiOptionsHandler')
	GUICtrlSetOnEvent($gui_checkbox_collectdata, 'GuiOptionsHandler')
	GUICtrlSetOnEvent($gui_radiobutton_donatepoints, 'GuiOptionsHandler')
	GUICtrlSetOnEvent($gui_radiobutton_buyfactionresources, 'GuiOptionsHandler')
	GUICtrlSetOnEvent($gui_radiobutton_buyfactionscrolls, 'GuiOptionsHandler')
	GUICtrlSetOnEvent($gui_combo_weaponslot, 'GuiOptionsHandler')
	GUICtrlSetOnEvent($gui_combo_bagscount, 'GuiOptionsHandler')
	GUICtrlSetOnEvent($gui_combo_districtchoice, 'GuiOptionsHandler')
	GUICtrlSetOnEvent($gui_renderbutton, 'GuiOptionsHandler')
	GUICtrlSetOnEvent($gui_button_openstorage, 'GuiOptionsHandler')

	Local $manualModeTooltip = 'Manual Mode. Allows running a command with' & @CRLF _
							& 'any arguments on the fly by writing it in below field.' & @CRLF _
							& 'Syntax: fun(arg1, arg2, arg3, [...])'
	$gui_input_manualmode = ThemedInput('', 346, 394, 170, 22)
	$gui_button_manualmode = FlatButton('Run', 523, 394, 75, 22)
	ThemedTip($gui_label_manualmode, $manualModeTooltip)
	ThemedTip($gui_input_manualmode, $manualModeTooltip)
	ThemedTip($gui_button_manualmode, $manualModeTooltip)
	ThemeSetButtonColors($gui_button_manualmode, $THEME_ACCENT, $THEME_ON_ACCENT)
	GUICtrlSetOnEvent($gui_button_manualmode, 'GuiOptionsHandler')
EndFunc


;~ Team tab
Func CreateTeamPage()
	$gui_group_teamoptions = ThemedGroup('Team options', 16, 10, 604, 401)
	$gui_teamlabel = GUICtrlCreateLabel( _
		'Warning: enabling team setup overrides all bots team setup. Make sure your heroes have:' & @CRLF & _
		'- correct build' & @CRLF & _
		'- correct order' & @CRLF & _
		'- correct behaviour (passive/aggressive)' & @CRLF & _
		'If party size is 4 or 6, last heroes just will not be added to party.', 35, 41)
	$gui_checkbox_automaticteamsetup = ThemedCheckbox('Setup team automatically using team options section', 26, 111)
	$gui_teammemberlabel = GUICtrlCreateLabel('Team member', 142, 141, 100, 20)
	$gui_teammemberbuildlabel = GUICtrlCreateLabel('Team member build', 440, 141, 100, 20)
	$gui_checkbox_load_build_all = ThemedCheckbox('Load all builds:', 249, 138)

	; Player build setup
	$gui_label_player = GUICtrlCreateLabel('Player', 120, 168, 114, 20, BitOR($SS_CENTER, $SS_CENTERIMAGE))
	$gui_checkbox_load_build_player = ThemedCheckbox('Load Player Build:', 249, 168)
	$gui_input_build_player = ThemedInput('', 370, 168, 236, 20)
	GUICtrlSetBkColor($gui_label_player, $THEME_BG_FIELD)
	; Hero 1 setup
	$gui_label_hero_1 = GUICtrlCreateLabel('Selected Hero 1:', 26, 201, 100, 20)
	$gui_combo_hero_1 = ThemedCombo('Master of Whispers', 120, 198, 114, 20, BitOR($CBS_DROPDOWNLIST, $WS_VSCROLL))
	$gui_checkbox_load_build_hero_1 = ThemedCheckbox('Load Hero 1 Build:', 249, 198)
	$gui_input_build_hero_1 = ThemedInput('OAljUwGopSUBHVyBoBVVbh4B1YA', 370, 198, 236, 20)
	; Hero 2 setup
	$gui_label_hero_2 = GUICtrlCreateLabel('Selected Hero 2:', 26, 231, 100, 20)
	$gui_combo_hero_2 = ThemedCombo('Livia', 120, 228, 114, 20, BitOR($CBS_DROPDOWNLIST, $WS_VSCROLL))
	$gui_checkbox_load_build_hero_2 = ThemedCheckbox('Load Hero 2 Build:', 249, 228)
	$gui_input_build_hero_2 = ThemedInput('OAhjQoGYIP3hhWVVaO5EeDzxJ', 370, 228, 236, 20)
	; Hero 3 setup
	$gui_label_hero_3 = GUICtrlCreateLabel('Selected Hero 3:', 26, 261, 100, 20)
	$gui_combo_hero_3 = ThemedCombo('Gwen', 120, 258, 114, 20, BitOR($CBS_DROPDOWNLIST, $WS_VSCROLL))
	$gui_checkbox_load_build_hero_3 = ThemedCheckbox('Load Hero 3 Build:', 249, 258)
	$gui_input_build_hero_3 = ThemedInput('OQNEAqwD2ycC0AmupXOIDQEQj', 370, 258, 236, 20)
	; Hero 4 setup
	$gui_label_hero_4 = GUICtrlCreateLabel('Selected Hero 4:', 26, 291, 100, 20)
	$gui_combo_hero_4 = ThemedCombo('Olias', 120, 288, 114, 20, BitOR($CBS_DROPDOWNLIST, $WS_VSCROLL))
	$gui_checkbox_load_build_hero_4 = ThemedCheckbox('Load Hero 4 Build:', 249, 288)
	$gui_input_build_hero_4 = ThemedInput('OAhjUwGYoSUBHVoBbhVVWbTODTA', 370, 288, 236, 20)
	; Hero 5 setup
	$gui_label_hero_5 = GUICtrlCreateLabel('Selected Hero 5:', 26, 321, 100, 20)
	$gui_combo_hero_5 = ThemedCombo('Norgu', 120, 318, 114, 20, BitOR($CBS_DROPDOWNLIST, $WS_VSCROLL))
	$gui_checkbox_load_build_hero_5 = ThemedCheckbox('Load Hero 5 Build:', 249, 318)
	$gui_input_build_hero_5 = ThemedInput('OQNEAqwD2ycCwpmupXOIDcBQj', 370, 318, 236, 20)
	; Hero 6 setup
	$gui_label_hero_6 = GUICtrlCreateLabel('Selected Hero 6:', 26, 351, 100, 20)
	$gui_combo_hero_6 = ThemedCombo('Xandra', 120, 348, 114, 20, BitOR($CBS_DROPDOWNLIST, $WS_VSCROLL))
	$gui_checkbox_load_build_hero_6 = ThemedCheckbox('Load Hero 6 Build:', 249, 348)
	$gui_input_build_hero_6 = ThemedInput('OACiAyk8gNtePuwJ00ZOPLYA', 370, 348, 236, 20)
	; Hero 7 setup
	$gui_label_hero_7 = GUICtrlCreateLabel('Selected Hero 7:', 26, 381, 100, 20)
	$gui_combo_hero_7 = ThemedCombo('Razah', 120, 378, 114, 20, BitOR($CBS_DROPDOWNLIST, $WS_VSCROLL))
	$gui_checkbox_load_build_hero_7 = ThemedCheckbox('Load Hero 7 Build:', 249, 378)
	$gui_input_build_hero_7 = ThemedInput('OQNEAqwD2ycCaCmupXOIDMEQj', 370, 378, 236, 20)

	GUICtrlSetData($gui_combo_hero_1, $AVAILABLE_HEROES, 'Master of Whispers')
	GUICtrlSetData($gui_combo_hero_2, $AVAILABLE_HEROES, 'Livia')
	GUICtrlSetData($gui_combo_hero_3, $AVAILABLE_HEROES, 'Gwen')
	GUICtrlSetData($gui_combo_hero_4, $AVAILABLE_HEROES, 'Olias')
	GUICtrlSetData($gui_combo_hero_5, $AVAILABLE_HEROES, 'Norgu')
	GUICtrlSetData($gui_combo_hero_6, $AVAILABLE_HEROES, 'Xandra')
	GUICtrlSetData($gui_combo_hero_7, $AVAILABLE_HEROES, 'Razah')

	GUICtrlSetOnEvent($gui_checkbox_automaticteamsetup, 'GuiTeamTabButtonHandler')
	GUICtrlSetOnEvent($gui_combo_hero_1, 'GuiTeamTabButtonHandler')
	GUICtrlSetOnEvent($gui_combo_hero_2, 'GuiTeamTabButtonHandler')
	GUICtrlSetOnEvent($gui_combo_hero_3, 'GuiTeamTabButtonHandler')
	GUICtrlSetOnEvent($gui_combo_hero_4, 'GuiTeamTabButtonHandler')
	GUICtrlSetOnEvent($gui_combo_hero_5, 'GuiTeamTabButtonHandler')
	GUICtrlSetOnEvent($gui_combo_hero_6, 'GuiTeamTabButtonHandler')
	GUICtrlSetOnEvent($gui_combo_hero_7, 'GuiTeamTabButtonHandler')
	GUICtrlSetOnEvent($gui_checkbox_load_build_all, 'GuiTeamTabButtonHandler')
	GUICtrlSetOnEvent($gui_checkbox_load_build_player, 'GuiTeamTabButtonHandler')
	GUICtrlSetOnEvent($gui_checkbox_load_build_hero_1, 'GuiTeamTabButtonHandler')
	GUICtrlSetOnEvent($gui_checkbox_load_build_hero_2, 'GuiTeamTabButtonHandler')
	GUICtrlSetOnEvent($gui_checkbox_load_build_hero_3, 'GuiTeamTabButtonHandler')
	GUICtrlSetOnEvent($gui_checkbox_load_build_hero_4, 'GuiTeamTabButtonHandler')
	GUICtrlSetOnEvent($gui_checkbox_load_build_hero_5, 'GuiTeamTabButtonHandler')
	GUICtrlSetOnEvent($gui_checkbox_load_build_hero_6, 'GuiTeamTabButtonHandler')
	GUICtrlSetOnEvent($gui_checkbox_load_build_hero_7, 'GuiTeamTabButtonHandler')
	GUICtrlSetOnEvent($gui_input_build_player, 'GuiTeamTabButtonHandler')
	GUICtrlSetOnEvent($gui_input_build_hero_1, 'GuiTeamTabButtonHandler')
	GUICtrlSetOnEvent($gui_input_build_hero_2, 'GuiTeamTabButtonHandler')
	GUICtrlSetOnEvent($gui_input_build_hero_3, 'GuiTeamTabButtonHandler')
	GUICtrlSetOnEvent($gui_input_build_hero_4, 'GuiTeamTabButtonHandler')
	GUICtrlSetOnEvent($gui_input_build_hero_5, 'GuiTeamTabButtonHandler')
	GUICtrlSetOnEvent($gui_input_build_hero_6, 'GuiTeamTabButtonHandler')
	GUICtrlSetOnEvent($gui_input_build_hero_7, 'GuiTeamTabButtonHandler')
EndFunc


;~ Inventory tab
Func CreateInventoryPage()
	$gui_treeview_lootoptions = ThemedTreeView(75, 16, 545, 400, BitOR($TVS_HASLINES, $TVS_LINESATROOT, $TVS_HASBUTTONS, $TVS_CHECKBOXES, $TVS_FULLROWSELECT))
	BuildTreeViewFromCache($gui_treeview_lootoptions)

	$gui_expandlootoptionsbutton = FlatButton('Expand all', 16, 95, 55, 21)
	$gui_reducelootoptionsbutton = FlatButton('Reduce all', 16, 125, 55, 21)
	$gui_loadlootoptionsbutton = FlatButton('Load', 16, 155, 55, 21)
	$gui_savelootoptionsbutton = FlatButton('Save', 16, 185, 55, 21)
	$gui_label_lootoptionswarning = GUICtrlCreateLabel('Click apply to confirm your changes', 16, 215, 55, 84, $SS_CENTER)
	GUICtrlSetColor($gui_label_lootoptionswarning, $THEME_TEXT_MUTED)
	$gui_applylootoptionsbutton = FlatButton(@LF & 'Apply' & @LF & 'changes', 16, 275, 55, 63, $SS_CENTER)
	ThemeSetButtonColors($gui_applylootoptionsbutton, $THEME_ACCENT, $THEME_ON_ACCENT)

	GUICtrlSetOnEvent($gui_expandlootoptionsbutton, 'GuiLootTabButtonHandler')
	GUICtrlSetOnEvent($gui_reducelootoptionsbutton, 'GuiLootTabButtonHandler')
	GUICtrlSetOnEvent($gui_loadlootoptionsbutton, 'GuiLootTabButtonHandler')
	GUICtrlSetOnEvent($gui_savelootoptionsbutton, 'GuiLootTabButtonHandler')
	GUICtrlSetOnEvent($gui_applylootoptionsbutton, 'GuiLootTabButtonHandler')
EndFunc


;~ Bot info tab
Func CreateInfoPage()
	$gui_label_characterbuilds = GUICtrlCreateLabel('Recommended character builds:', 85, 11)
	GUICtrlSetColor($gui_label_characterbuilds, $THEME_TEXT_MUTED)
	$gui_edit_characterbuilds = ThemedEdit('', 30, 31, 270, 105, BitOR($ES_MULTILINE, $ES_READONLY, $WS_VSCROLL), $WS_EX_TOOLWINDOW)
	$gui_label_heroesbuilds = GUICtrlCreateLabel('Recommended Heroes builds:', 395, 11)
	GUICtrlSetColor($gui_label_heroesbuilds, $THEME_TEXT_MUTED)
	$gui_edit_heroesbuilds = ThemedEdit('', 335, 31, 270, 105, BitOR($ES_MULTILINE, $ES_READONLY, $WS_VSCROLL), $WS_EX_TOOLWINDOW)
	$gui_label_farminformations = GUICtrlCreateLabel('Farm informations:', 25, 151, 575, 280)
EndFunc


;~ Show a tab page
Func SelectPage($page)
	$gui_current_page = $page
	For $i = 0 To UBound($gui_pages) - 1
		ThemeSetTextColor($gui_tab_labels[$i], $i == $page ? $THEME_TEXT_STRONG : $THEME_TEXT_MUTED)
		If $i <> $page Then GUISetState(@SW_HIDE, $gui_pages[$i])
	Next
	GUISetState(@SW_SHOW, $gui_pages[$page])
	GUICtrlSetPos($gui_tab_underline, $gui_tab_positions[$page][0], $GUI_TABS_Y + 26, $gui_tab_positions[$page][1], 2)
	; GUISetState makes the page the current window: the main window must stay current (BotsHubMain shows it without a handle)
	GUISwitch($gui_botshub)
EndFunc


#Region Handlers
;~ Handles WM_COMMAND elements, like combobox arrow clicks
Func WM_COMMAND_Handler($windowHandle, $messageCode, $packedParameters, $controlHandle)
	Local $notificationCode = BitShift($packedParameters, 16)
	Local $controlID = BitAND($packedParameters, 0xFFFF)

	Switch $controlID
		Case $gui_combo_characterchoice
			If $notificationCode = $gui_combobox_dropdown_opened Then
				ScanAndUpdateGameClients()
				RefreshCharactersComboBox()
			EndIf
		Case $gui_input_search
			If $notificationCode = $EN_CHANGE Then GUICtrlSendToDummy($gui_dummy_search)
		Case $gui_input_recorder_name, $gui_input_recorder_index
			; Saved on every change: the Start button is a label and never takes the focus away from the input
			If $notificationCode = $EN_CHANGE Then GUICtrlSendToDummy($gui_dummy_recordername)
	EndSwitch
	Return $GUI_RUNDEFMSG
EndFunc


;~ Handles WM_NOTIFY elements, like treeview clicks
Func WM_NOTIFY_Handler($windowHandle, $messageCode, $unusedParam, $paramNotifyStruct)
	Local $notificationHeader = DllStructCreate('hwnd sourceHandle;int controlID;int notificationCode', $paramNotifyStruct)
	Local $sourceHandle = DllStructGetData($notificationHeader, 'sourceHandle')
	Local $notificationCode = DllStructGetData($notificationHeader, 'notificationCode')

	If $sourceHandle = GUICtrlGetHandle($gui_tree_nav) Then
		Switch $notificationCode
			Case $TVN_SELCHANGEDW, $TVN_SELCHANGEDA
				If $nav_rebuilding Then Return $GUI_RUNDEFMSG
				Local $selection = DllStructCreate($tagNMTREEVIEW, $paramNotifyStruct)
				$nav_pending_item = DllStructGetData($selection, 'NewhItem')
				; Action is TVC_BYMOUSE (1) when the item was clicked
				$nav_pending_by_mouse = DllStructGetData($selection, 'Action') == 1
				GUICtrlSendToDummy($gui_dummy_navselect)
			Case $TVN_ITEMEXPANDEDW, $TVN_ITEMEXPANDEDA
				; Remember which categories are open, so rebuilding the list keeps them open
				If $nav_rebuilding Or GUICtrlRead($gui_input_search) <> '' Then Return $GUI_RUNDEFMSG
				Local $expansion = DllStructCreate($tagNMTREEVIEW, $paramNotifyStruct)
				Local $itemKey = String(DllStructGetData($expansion, 'NewhItem'))
				If MapExists($nav_items, $itemKey) And StringLeft($nav_items[$itemKey], 2) == 'C:' Then
					$nav_expanded[StringTrimLeft($nav_items[$itemKey], 2)] = BitAND(DllStructGetData($expansion, 'Action'), $TVE_EXPAND) <> 0
				EndIf
		EndSwitch
		Return $GUI_RUNDEFMSG
	EndIf

	If $sourceHandle = GUICtrlGetHandle($gui_treeview_lootoptions) Then
		Switch $notificationCode
			Case $NM_CLICK
				Local $mousePos = _WinAPI_GetMousePos(True, $sourceHandle)
				Local $hitTestResult = _GUICtrlTreeView_HitTestEx($sourceHandle, DllStructGetData($mousePos, 1), DllStructGetData($mousePos, 2))
				Local $clickedItem = DllStructGetData($hitTestResult, 'Item')
				Local $hitFlags = DllStructGetData($hitTestResult, 'Flags')

				If $clickedItem <> 0 And BitAND($hitFlags, $TVHT_ONITEMSTATEICON) Then
					ToggleCheckboxCascade($sourceHandle, $clickedItem, True)
					ToggleCheckboxCascadeUpwards($sourceHandle, $clickedItem, True)
				EndIf

			Case $TVN_KEYDOWN
				Local $keyInfo = DllStructCreate('hwnd;int;int;short key;uint', $paramNotifyStruct)
				Local $selectedItem = _GUICtrlTreeView_GetSelection($sourceHandle)
				; Spacebar pressed
				If DllStructGetData($keyInfo, 'key') = 0x20 And $selectedItem Then
					ToggleCheckboxCascade($sourceHandle, $selectedItem, True)
					ToggleCheckboxCascadeUpwards($sourceHandle, $selectedItem, True)
				EndIf
		EndSwitch
	EndIf
	Return $GUI_RUNDEFMSG
EndFunc


;~ Toggles checkbox state on a TreeView item and cascades it to children
Func ToggleCheckboxCascade($treeViewHandle, $itemHandle, $toggleFromRoot = False)
	Local $isChecked = _GUICtrlTreeView_GetChecked($treeViewHandle, $itemHandle)
	; Clicked item check status is only changed after WM_NOTIFY is handled, so it needs to be inverted
	If $toggleFromRoot Then $isChecked = Not $isChecked

	If _GUICtrlTreeView_GetChildren($treeViewHandle, $itemHandle) Then
		Local $childHandle = _GUICtrlTreeView_GetFirstChild($treeViewHandle, $itemHandle)
		While $childHandle <> 0
			_GUICtrlTreeView_SetChecked($treeViewHandle, $childHandle, $isChecked)
			ToggleCheckboxCascade($treeViewHandle, $childHandle)
			$childHandle = _GUICtrlTreeView_GetNextChild($treeViewHandle, $childHandle)
		WEnd
	EndIf
EndFunc


;~ Toggles checkbox state on a TreeView item and cascades it to its parents
Func ToggleCheckboxCascadeUpwards($treeViewHandle, $itemHandle, $toggleFromRoot = False)
	Local $parentHandle = _GUICtrlTreeView_GetParentHandle($treeViewHandle, $itemHandle)
	If $parentHandle == 0 Or $parentHandle == $itemHandle Then Return

	Local $allChildrenChecked = True
	Local $childHandle = _GUICtrlTreeView_GetFirstChild($treeViewHandle, $parentHandle)
	While $childHandle <> 0
		Local $childChecked = _GUICtrlTreeView_GetChecked($treeViewHandle, $childHandle)
		; Clicked item check status is only changed after WM_NOTIFY is handled, so it needs to be inverted
		If $toggleFromRoot And $childHandle == $itemHandle Then $childChecked = Not $childChecked
		If Not $childChecked Then
			$allChildrenChecked = False
			ExitLoop
		EndIf
		$childHandle = _GUICtrlTreeView_GetNextChild($treeViewHandle, $childHandle)
	WEnd
	_GUICtrlTreeView_SetChecked($treeViewHandle, $parentHandle, $allChildrenChecked)
	ToggleCheckboxCascadeUpwards($treeViewHandle, $parentHandle)
EndFunc


;~ Function handling tab changes
Func GuiTabHandler()
	For $page = 0 To UBound($gui_tab_labels) - 1
		If @GUI_CtrlId == $gui_tab_labels[$page] Then Return SelectPage($page)
	Next
EndFunc


;~ Handle main GUI buttons usage
Func GuiMainButtonHandler()
	Switch @GUI_CtrlId
		Case $gui_combo_characterchoice
			$character_name = GUICtrlRead($gui_combo_characterchoice)
		Case $GUI_EVENT_CLOSE
			; restore rendering in case it was disabled
			EnableRendering()
			SaveCurrentBotOptions()
			Exit
		Case Else
			MsgBox(0, 'Error', 'This button is not coded yet.')
	EndSwitch
EndFunc


;~ Function handling start button
Func GuiStartButtonHandler()
	If Not ThemeIsEnabled($gui_startbutton) Then Return
	Switch $runtime_status
		Case 'UNINITIALIZED'
			$character_name = GUICtrlRead($gui_combo_characterchoice)
			If (Authentification($character_name) <> $SUCCESS) Then Return
			$runtime_status = 'INITIALIZED'
			GUICtrlSetData($gui_startbutton, 'Pause')
			ThemeSetButtonColors($gui_startbutton, $THEME_DANGER_BG, $THEME_DANGER_TEXT)
			$runtime_status = 'RUNNING'
		Case 'INITIALIZED'
			$runtime_status = 'RUNNING'
		Case 'RUNNING'
			; The button stays clickable but does nothing until the run ends (see WILL_PAUSE)
			GUICtrlSetData($gui_startbutton, 'Pausing after run')
			ThemeSetButtonColors($gui_startbutton, $THEME_WARNING_BG, $THEME_WARNING_TEXT)
			$runtime_status = 'WILL_PAUSE'
		Case 'WILL_PAUSE'
			; Already pausing after the current run
			Return
		Case 'PAUSED'
			GUICtrlSetData($gui_startbutton, 'Pause')
			ThemeSetButtonColors($gui_startbutton, $THEME_DANGER_BG, $THEME_DANGER_TEXT)
			$runtime_status = 'RUNNING'
		Case Else
			MsgBox(0, 'Error', 'Unknown status <' & $runtime_status & '>')
	EndSwitch
EndFunc


;~ Handle main GUI buttons usage
Func GuiOptionsHandler()
	Switch @GUI_CtrlId
		Case $gui_checkbox_loopruns
			$run_options_cache['run.loop_mode'] = GUICtrlRead($gui_checkbox_loopruns) == $GUI_CHECKED
		Case $gui_checkbox_hardmode
			$run_options_cache['run.hard_mode'] = GUICtrlRead($gui_checkbox_hardmode) == $GUI_CHECKED
		Case $gui_checkbox_farmmaterialsmidrun
			$run_options_cache['run.farm_materials_mid_run'] = GUICtrlRead($gui_checkbox_farmmaterialsmidrun) == $GUI_CHECKED
		Case $gui_checkbox_useconsumables
			$run_options_cache['run.consume_consumables'] = GUICtrlRead($gui_checkbox_useconsumables) == $GUI_CHECKED
		Case $gui_checkbox_useconsets
			$run_options_cache['run.use_consets'] = GUICtrlRead($gui_checkbox_useconsets) == $GUI_CHECKED
		Case $gui_checkbox_usescrolls
			$run_options_cache['run.use_scrolls'] = GUICtrlRead($gui_checkbox_usescrolls) == $GUI_CHECKED
		Case $gui_checkbox_uselegionnaire
			$run_options_cache['run.use_legionnaire'] = GUICtrlRead($gui_checkbox_uselegionnaire) == $GUI_CHECKED
		Case $gui_checkbox_usescoutingitems
			$run_options_cache['run.use_scouting_items'] = GUICtrlRead($gui_checkbox_usescoutingitems) == $GUI_CHECKED
		Case $gui_checkbox_usetrifecta
			$run_options_cache['run.use_trifecta'] = GUICtrlRead($gui_checkbox_usetrifecta) == $GUI_CHECKED
		Case $gui_checkbox_usefeast
			$run_options_cache['run.use_feast'] = GUICtrlRead($gui_checkbox_usefeast) == $GUI_CHECKED
		Case $gui_checkbox_gooffline
			$run_options_cache['run.go_offline'] = GUICtrlRead($gui_checkbox_gooffline) == $GUI_CHECKED
		Case $gui_checkbox_flashwhisper
			$run_options_cache['run.flash_whisper'] = GUICtrlRead($gui_checkbox_flashwhisper) == $GUI_CHECKED
		Case $gui_checkbox_sortitems
			$run_options_cache['run.sort_items'] = GUICtrlRead($gui_checkbox_sortitems) == $GUI_CHECKED
		Case $gui_checkbox_collectdata
			$run_options_cache['run.collect_data'] = GUICtrlRead($gui_checkbox_collectdata) == $GUI_CHECKED
		Case $gui_radiobutton_donatepoints
			$run_options_cache['run.donate_faction_points'] = True
			$run_options_cache['run.buy_faction_resources'] = False
			$run_options_cache['run.buy_faction_scrolls'] = False
		Case $gui_radiobutton_buyfactionresources
			$run_options_cache['run.donate_faction_points'] = False
			$run_options_cache['run.buy_faction_resources'] = True
			$run_options_cache['run.buy_faction_scrolls'] = False
		Case $gui_radiobutton_buyfactionscrolls
			$run_options_cache['run.donate_faction_points'] = False
			$run_options_cache['run.buy_faction_resources'] = False
			$run_options_cache['run.buy_faction_scrolls'] = True
		Case $gui_combo_weaponslot
			Local $weaponSlot = Number(GUICtrlRead($gui_combo_weaponslot))
			$weaponSlot = _Max($weaponSlot, 0)
			$weaponSlot = _Min($weaponSlot, 4)
			$run_options_cache['run.weapon_slot'] = $weaponSlot
		Case $gui_combo_bagscount
			$bags_count = Number(GUICtrlRead($gui_combo_bagscount))
			$bags_count = _Max($bags_count, 1)
			$bags_count = _Min($bags_count, 5)
			$run_options_cache['run.bags_count'] = $bags_count
		Case $gui_combo_districtchoice
			$district_name = GUICtrlRead($gui_combo_districtchoice)
			$run_options_cache['run.district'] = $district_name
		Case $gui_renderbutton
			$rendering_enabled = Not $rendering_enabled
			$run_options_cache['run.disable_rendering'] = Not $rendering_enabled
			RefreshRenderingButton()
			ToggleRendering()
		Case $gui_button_openstorage
			OpenXunlaiWindow()
			Return
		Case $gui_button_manualmode
			DynamicExecution(GUICtrlRead($gui_input_manualmode))
			Return
		Case Else
			MsgBox(0, 'Error', 'This button is not coded yet.')
			Return
	EndSwitch
	; Every option change is saved right away, for the selected bot only
	SaveCurrentBotOptions()
EndFunc


;~ Handle buttons in team tab
Func GuiTeamTabButtonHandler()
	Local $checked
	Switch @GUI_CtrlId
		Case $gui_checkbox_automaticteamsetup
			Local $autoTeamSetup = GUICtrlRead($gui_checkbox_automaticteamsetup) == $GUI_CHECKED
			$run_options_cache['team.automatic_team_setup'] = $autoTeamSetup
			UpdateTeamComboboxes($autoTeamSetup)
		; Saving the chosen heroes, in cache
		Case $gui_combo_hero_1
			$run_options_cache['team.hero_1'] = GUICtrlRead($gui_combo_hero_1)
		Case $gui_combo_hero_2
			$run_options_cache['team.hero_2'] = GUICtrlRead($gui_combo_hero_2)
		Case $gui_combo_hero_3
			$run_options_cache['team.hero_3'] = GUICtrlRead($gui_combo_hero_3)
		Case $gui_combo_hero_4
			$run_options_cache['team.hero_4'] = GUICtrlRead($gui_combo_hero_4)
		Case $gui_combo_hero_5
			$run_options_cache['team.hero_5'] = GUICtrlRead($gui_combo_hero_5)
		Case $gui_combo_hero_6
			$run_options_cache['team.hero_6'] = GUICtrlRead($gui_combo_hero_6)
		Case $gui_combo_hero_7
			$run_options_cache['team.hero_7'] = GUICtrlRead($gui_combo_hero_7)
		; Saving whether the player and hero builds are loaded, in cache
		Case $gui_checkbox_load_build_all
			Local $checked = GUICtrlRead($gui_checkbox_load_build_all) == $GUI_CHECKED
			$run_options_cache['team.load_all_builds'] = $checked
			; Setting all the run options to checked
			$run_options_cache['team.load_player_build'] = $checked
			$run_options_cache['team.load_hero_1_build'] = $checked
			$run_options_cache['team.load_hero_2_build'] = $checked
			$run_options_cache['team.load_hero_3_build'] = $checked
			$run_options_cache['team.load_hero_4_build'] = $checked
			$run_options_cache['team.load_hero_5_build'] = $checked
			$run_options_cache['team.load_hero_6_build'] = $checked
			$run_options_cache['team.load_hero_7_build'] = $checked
			; Setting all checkboxes checked/unchecked
			GUICtrlSetState($gui_checkbox_load_build_player, $checked ? $GUI_CHECKED : $GUI_UNCHECKED)
			GUICtrlSetState($gui_checkbox_load_build_hero_1, $checked ? $GUI_CHECKED : $GUI_UNCHECKED)
			GUICtrlSetState($gui_checkbox_load_build_hero_2, $checked ? $GUI_CHECKED : $GUI_UNCHECKED)
			GUICtrlSetState($gui_checkbox_load_build_hero_3, $checked ? $GUI_CHECKED : $GUI_UNCHECKED)
			GUICtrlSetState($gui_checkbox_load_build_hero_4, $checked ? $GUI_CHECKED : $GUI_UNCHECKED)
			GUICtrlSetState($gui_checkbox_load_build_hero_5, $checked ? $GUI_CHECKED : $GUI_UNCHECKED)
			GUICtrlSetState($gui_checkbox_load_build_hero_6, $checked ? $GUI_CHECKED : $GUI_UNCHECKED)
			GUICtrlSetState($gui_checkbox_load_build_hero_7, $checked ? $GUI_CHECKED : $GUI_UNCHECKED)
			; Setting all inputs enabled/disabled
			GUICtrlSetState($gui_input_build_player, $checked ? $GUI_ENABLE : $GUI_DISABLE)
			GUICtrlSetState($gui_input_build_hero_1, $checked ? $GUI_ENABLE : $GUI_DISABLE)
			GUICtrlSetState($gui_input_build_hero_2, $checked ? $GUI_ENABLE : $GUI_DISABLE)
			GUICtrlSetState($gui_input_build_hero_3, $checked ? $GUI_ENABLE : $GUI_DISABLE)
			GUICtrlSetState($gui_input_build_hero_4, $checked ? $GUI_ENABLE : $GUI_DISABLE)
			GUICtrlSetState($gui_input_build_hero_5, $checked ? $GUI_ENABLE : $GUI_DISABLE)
			GUICtrlSetState($gui_input_build_hero_6, $checked ? $GUI_ENABLE : $GUI_DISABLE)
			GUICtrlSetState($gui_input_build_hero_7, $checked ? $GUI_ENABLE : $GUI_DISABLE)
		Case $gui_checkbox_load_build_player
			$checked = GUICtrlRead($gui_checkbox_load_build_player) == $GUI_CHECKED
			$run_options_cache['team.load_player_build'] = $checked
			GUICtrlSetState($gui_input_build_player, $checked ? $GUI_ENABLE : $GUI_DISABLE)
		Case $gui_checkbox_load_build_hero_1
			$checked = GUICtrlRead($gui_checkbox_load_build_hero_1) == $GUI_CHECKED
			$run_options_cache['team.load_hero_1_build'] = $checked
			GUICtrlSetState($gui_input_build_hero_1, $checked ? $GUI_ENABLE : $GUI_DISABLE)
		Case $gui_checkbox_load_build_hero_2
			$checked = GUICtrlRead($gui_checkbox_load_build_hero_2) == $GUI_CHECKED
			$run_options_cache['team.load_hero_2_build'] = $checked
			GUICtrlSetState($gui_input_build_hero_2, $checked ? $GUI_ENABLE : $GUI_DISABLE)
		Case $gui_checkbox_load_build_hero_3
			$checked = GUICtrlRead($gui_checkbox_load_build_hero_3) == $GUI_CHECKED
			$run_options_cache['team.load_hero_3_build'] = $checked
			GUICtrlSetState($gui_input_build_hero_3, $checked ? $GUI_ENABLE : $GUI_DISABLE)
		Case $gui_checkbox_load_build_hero_4
			$checked = GUICtrlRead($gui_checkbox_load_build_hero_4) == $GUI_CHECKED
			$run_options_cache['team.load_hero_4_build'] = $checked
			GUICtrlSetState($gui_input_build_hero_4, $checked ? $GUI_ENABLE : $GUI_DISABLE)
		Case $gui_checkbox_load_build_hero_5
			$checked = GUICtrlRead($gui_checkbox_load_build_hero_5) == $GUI_CHECKED
			$run_options_cache['team.load_hero_5_build'] = $checked
			GUICtrlSetState($gui_input_build_hero_5, $checked ? $GUI_ENABLE : $GUI_DISABLE)
		Case $gui_checkbox_load_build_hero_6
			$checked = GUICtrlRead($gui_checkbox_load_build_hero_6) == $GUI_CHECKED
			$run_options_cache['team.load_hero_6_build'] = $checked
			GUICtrlSetState($gui_input_build_hero_6, $checked ? $GUI_ENABLE : $GUI_DISABLE)
		Case $gui_checkbox_load_build_hero_7
			$checked = GUICtrlRead($gui_checkbox_load_build_hero_7) == $GUI_CHECKED
			$run_options_cache['team.load_hero_7_build'] = $checked
			GUICtrlSetState($gui_input_build_hero_7, $checked ? $GUI_ENABLE : $GUI_DISABLE)
		; Saving the player and hero builds in cache
		Case $gui_input_build_player
			$run_options_cache['team.player_build'] = GUICtrlRead($gui_input_build_player)
		Case $gui_input_build_hero_1
			$run_options_cache['team.hero_1_build'] = GUICtrlRead($gui_input_build_hero_1)
		Case $gui_input_build_hero_2
			$run_options_cache['team.hero_2_build'] = GUICtrlRead($gui_input_build_hero_2)
		Case $gui_input_build_hero_3
			$run_options_cache['team.hero_3_build'] = GUICtrlRead($gui_input_build_hero_3)
		Case $gui_input_build_hero_4
			$run_options_cache['team.hero_4_build'] = GUICtrlRead($gui_input_build_hero_4)
		Case $gui_input_build_hero_5
			$run_options_cache['team.hero_5_build'] = GUICtrlRead($gui_input_build_hero_5)
		Case $gui_input_build_hero_6
			$run_options_cache['team.hero_6_build'] = GUICtrlRead($gui_input_build_hero_6)
		Case $gui_input_build_hero_7
			$run_options_cache['team.hero_7_build'] = GUICtrlRead($gui_input_build_hero_7)
		Case Else
			MsgBox(0, 'Error', 'This button is not coded yet.')
	EndSwitch
	SaveTeamOptionsToRunConfiguration()
EndFunc


;~ The team tab is the team the next session of this bot starts with, so every edit goes straight to the bot's options file
Func SaveTeamOptionsToRunConfiguration()
	SaveCurrentBotOptions()
EndFunc


;~ Handle loot tab buttons
Func GuiLootTabButtonHandler()
	Switch @GUI_CtrlId
		Case $gui_expandlootoptionsbutton
			_GUICtrlTreeView_Expand(GUICtrlGetHandle($gui_treeview_lootoptions), 0, True)
		Case $gui_reducelootoptionsbutton
			_GUICtrlTreeView_Expand(GUICtrlGetHandle($gui_treeview_lootoptions), 0, False)
		Case $gui_loadlootoptionsbutton
			Local $filePath = FileOpenDialog('Please select a valid loot options file', @ScriptDir & '\conf\loot', '(*.json)')
			If @error <> 0 Then
				Warn('Failed to read JSON loot options configuration.')
			Else
				LoadLootConfiguration($filePath)
				BuildTreeViewFromCache($gui_treeview_lootoptions)
				; The bot remembers which loot configuration it uses
				SaveCurrentBotOptions()
			EndIf
		Case $gui_savelootoptionsbutton
			Local $jsonObject = BuildJSONFromTreeView($gui_treeview_lootoptions)
			Local $jsonString = _JSON_Generate($jsonObject)
			Local $filePath = FileSaveDialog('', @ScriptDir & '\conf\loot', '(*.json)')
			If @error <> 0 Then
				Warn('Failed to write JSON loot options configuration.')
			Else
				Local $configFile = FileOpen($filePath, $FO_OVERWRITE + $FO_CREATEPATH + $FO_UTF8)
				FileWrite($configFile, $jsonString)
				FileClose($configFile)
				Info('Saved loot options configuration ' & $filePath)
			EndIf
		Case $gui_applylootoptionsbutton
			FillInventoryCacheFromTreeView($gui_treeview_lootoptions)
			BuildInventoryDerivedFlags()
			RefreshValuableListsFromCache()
			Info('Refreshed inventory management options')
		Case Else
			MsgBox(0, 'Error', 'This button is not coded yet.')
	EndSwitch
EndFunc


;~ Update the farm description written on the rightmost tab
Func UpdateFarmDescription($farm)
	GUICtrlSetData($gui_edit_characterbuilds, '')
	GUICtrlSetData($gui_edit_heroesbuilds, '')
	GUICtrlSetData($gui_label_farminformations, '')

	If MapExists($recorded_bot_files, $farm) Then Return UpdateRecordedBotDescription($recorded_bot_files[$farm])
	If MapExists($campaign_farms, $farm) Then
		GUICtrlSetData($gui_label_farminformations, $CAMPAIGN_INFORMATIONS)
		Return
	EndIf

	Local $generalCharacterSetup = 'Simple build to play from skill 1 to skill 8, such as:' & @CRLF & _
		'https://gwpvx.fandom.com/wiki/Build:N/A_Assassin%27s_Promise_Death_Magic' & @CRLF & _
		'https://gwpvx.fandom.com/wiki/Build:E/A_Assassin%27s_Promise' & @CRLF & _
		'https://gwpvx.fandom.com/wiki/Build:Me/A_Assassin%27s_Promise'
	Local $generalHeroesSetup = 'Solid heroes setup, such as:' & @CRLF & _
		'https://gwpvx.fandom.com/wiki/Build:Team_-_7_Hero_Mercenary_Mesmerway' & @CRLF & _
		'https://gwpvx.fandom.com/wiki/Build:Team_-_5_Hero_Mesmerway' & @CRLF & _
		'https://gwpvx.fandom.com/wiki/Build:Team_-_3_Hero_Dual_Mesmer' & @CRLF & _
		'https://gwpvx.fandom.com/wiki/Build:Team_-_3_Hero_Balanced'

	Switch $farm
		Case 'Asuran'
			GUICtrlSetData($gui_edit_characterbuilds, $generalCharacterSetup)
			GUICtrlSetData($gui_edit_heroesbuilds, $generalHeroesSetup)
			GUICtrlSetData($gui_label_farminformations, $ASURAN_FARM_INFORMATIONS)
		Case 'Boreal'
			GUICtrlSetData($gui_edit_characterbuilds, _
				'Ra:'	& @TAB & $BOREAL_RANGER_CHESTRUNNER_SKILLBAR & @CRLF & _
				'Mo:'	& @TAB & $BOREAL_MONK_CHESTRUNNER_SKILLBAR & @CRLF & _
				'N:'	& @TAB & $BOREAL_NECROMANCER_CHESTRUNNER_SKILLBAR & @CRLF & _
				'Me:'	& @TAB & $BOREAL_MESMER_CHESTRUNNER_SKILLBAR & @CRLF & _
				'E:'	& @TAB & $BOREAL_ELEMENTALIST_CHESTRUNNER_SKILLBAR & @CRLF & _
				'A:'	& @TAB & $BOREAL_ASSASSIN_CHESTRUNNER_SKILLBAR & @CRLF & _
				'Rt:'	& @TAB & $BOREAL_RITUALIST_CHESTRUNNER_SKILLBAR & @CRLF & _
				'D:'	& @TAB & $BOREAL_DERVISH_CHEST_RUNNER_SKILLBAR _
			)
			GUICtrlSetData($gui_label_farminformations, $BOREAL_CHESTRUN_INFORMATIONS)
		Case 'Bukdek Byway'
			GUICtrlSetData($gui_edit_characterbuilds, 'A:' & @TAB & $BUKDEK_CHESTRUNNER_SKILLBAR)
			GUICtrlSetData($gui_label_farminformations, $BUKDEK_FARM_INFORMATIONS)
		Case 'CoF'
			GUICtrlSetData($gui_edit_characterbuilds, $D_COF_SKILLBAR & @CRLF & $COF_SIN_PLAYER_SKILLBAR)
			GUICtrlSetData($gui_label_farminformations, $COF_FARM_INFORMATIONS)
		Case 'Corsairs'
			GUICtrlSetData($gui_edit_characterbuilds, $RA_CORSAIRS_FARMER_SKILLBAR)
			GUICtrlSetData($gui_edit_heroesbuilds, _
				$MOP_CORSAIRS_HERO_SKILLBAR & @CRLF & _
				$DR_CORSAIRS_HERO_SKILLBAR _
			)
			GUICtrlSetData($gui_label_farminformations, $CORSAIRS_FARM_INFORMATIONS)
		Case 'Deldrimor'
			GUICtrlSetData($gui_edit_characterbuilds, $generalCharacterSetup)
			GUICtrlSetData($gui_edit_heroesbuilds, $generalHeroesSetup)
			GUICtrlSetData($gui_label_farminformations, $DELDRIMOR_FARM_INFORMATIONS)
		Case 'Drake Flesh'
			GUICtrlSetData($gui_edit_characterbuilds, $DRAKE_FLESH_FARMER_SKILLBAR)
			GUICtrlSetData($gui_edit_heroesbuilds, $DRAKE_FLESH_KOSS_SKILLBAR)
			GUICtrlSetData($gui_label_farminformations, $DRAKE_FLESH_FARM_INFORMATIONS)
		Case 'Dragon Moss'
			GUICtrlSetData($gui_edit_characterbuilds, $RA_DRAGON_MOSS_FARMER_SKILLBAR)
			GUICtrlSetData($gui_edit_heroesbuilds, $DM_RANGER_HERO_SKILLBAR)
			GUICtrlSetData($gui_label_farminformations, $DRAGON_MOSS_FARM_INFORMATIONS)
		Case 'Eden Iris'
			GUICtrlSetData($gui_label_farminformations, $EDEN_IRIS_FARM_INFORMATIONS)
		Case 'Feathers'
			GUICtrlSetData($gui_edit_characterbuilds, $DA_FEATHERS_FARMER_SKILLBAR)
			GUICtrlSetData($gui_label_farminformations, $FEATHERS_FARM_INFORMATIONS)
		Case 'Follower'
			GUICtrlSetData($gui_label_farminformations, $FOLLOWER_INFORMATIONS)
		Case 'FoW'
			GUICtrlSetData($gui_edit_characterbuilds, $generalCharacterSetup)
			GUICtrlSetData($gui_edit_heroesbuilds, $generalHeroesSetup)
			GUICtrlSetData($gui_label_farminformations, $FOW_FARM_INFORMATIONS)
		Case 'FoW Tower of Courage'
			GUICtrlSetData($gui_edit_characterbuilds, $RA_FOW_TOC_FARMER_SKILLBAR)
			GUICtrlSetData($gui_label_farminformations, $FOW_TOC_FARM_INFORMATIONS)
		Case 'Froggy'
			GUICtrlSetData($gui_edit_characterbuilds, $generalCharacterSetup)
			GUICtrlSetData($gui_edit_heroesbuilds, $generalHeroesSetup)
			GUICtrlSetData($gui_label_farminformations, $FROGGY_FARM_INFORMATIONS)
		Case 'Froggy no builds'
			GUICtrlSetData($gui_edit_characterbuilds, $generalCharacterSetup)
			GUICtrlSetData($gui_edit_heroesbuilds, $generalHeroesSetup)
			GUICtrlSetData($gui_label_farminformations, $FROGGY_FARM_INFORMATIONS)
		Case 'Gemstones'
			GUICtrlSetData($gui_edit_characterbuilds, _ 
				'E:'	& @TAB & $GEMSTONES_PLAYER_SKILLBAR _
			)
			GUICtrlSetData($gui_edit_heroesbuilds, _
				$GEMSTONES_HERO_RAZAH_TEMPLATE & @CRLF & _
				$GEMSTONES_HERO_GWEN_TEMPLATE & @CRLF & _
				$GEMSTONES_HERO_XANDRA_TEMPLATE & @CRLF & _
				$GEMSTONES_HERO_MOW_TEMPLATE & @CRLF & _
				$GEMSTONES_HERO_DUNKORO_TEMPLATE & @CRLF & _
				$GEMSTONES_HERO_OLIAS_TEMPLATE & @CRLF & _
				$GEMSTONES_HERO_NORGU_TEMPLATE _
			)
			GUICtrlSetData($gui_label_farminformations, $GEMSTONES_FARM_INFORMATIONS)
		Case 'Gemstone Margonite'
			GUICtrlSetData($gui_edit_characterbuilds, _
				'A:'	& @TAB & $AME_MARGONITE_SKILLBAR & @CRLF & _
				'Me:'	& @TAB & $MEA_MARGONITE_SKILLBAR & @CRLF & _
				'E:'	& @TAB & $EME_MARGONITE_SKILLBAR & @CRLF & _
				'Ra:'	& @TAB & $RA_MARGONITE_SKILLBAR _
			)
			GUICtrlSetData($gui_edit_heroesbuilds, $MARGONITE_MONK_HERO_SKILLBAR)
			GUICtrlSetData($gui_label_farminformations, $GEMSTONE_MARGONITE_FARM_INFORMATIONS)
		Case 'Gemstone Stygian'
			GUICtrlSetData($gui_edit_characterbuilds, _
				'A:'	& @TAB & $AME_STYGIAN_SKILLBAR & @CRLF & _
				'Me:'	& @TAB & $MEA_STYGIAN_SKILLBAR & @CRLF & _
				'Ra:'	& @TAB & $RN_STYGIAN_SKILLBAR _
			)
			GUICtrlSetData($gui_edit_heroesbuilds, $STYGIAN_RANGER_HERO_SKILLBAR)
			GUICtrlSetData($gui_label_farminformations, $GEMSTONE_STYGIAN_FARM_INFORMATIONS)
		Case 'Gemstone Torment'
			GUICtrlSetData($gui_edit_characterbuilds, $EA_TORMENT_SKILLBAR)
			GUICtrlSetData($gui_label_farminformations, $GEMSTONE_TORMENT_FARM_INFORMATIONS)
		Case 'Glint Challenge'
			GUICtrlSetData($gui_edit_characterbuilds, $GLINT_MESMER_SKILLBAR_OPTIONAL)
			GUICtrlSetData($gui_edit_heroesbuilds, _
				$GLINT_RITU_SOUL_TWISTER_HERO_SKILLBAR & @CRLF & _
				$GLINT_NECRO_FLESH_GOLEM_HERO_SKILLBAR & @CRLF & _
				$GLINT_NECRO_HEXER_HERO_SKILLBAR & @CRLF & _
				$GLINT_NECRO_BIP_HERO_SKILLBAR & @CRLF & _
				$GLINT_MESMER_PANIC_HERO_SKILLBAR & @CRLF & _
				$GLINT_MESMER_INEPTITUDE_HERO_SKILLBAR _
			)
			GUICtrlSetData($gui_label_farminformations, $GLINT_CHALLENGE_INFORMATIONS)
		Case 'Jade Brotherhood'
			GUICtrlSetData($gui_edit_characterbuilds, $JB_SKILLBAR)
			GUICtrlSetData($gui_edit_heroesbuilds, $JB_HERO_SKILLBAR)
			GUICtrlSetData($gui_label_farminformations, $JB_FARM_INFORMATIONS)
		Case 'Kappa'
			GUICtrlSetData($gui_edit_characterbuilds, $RA_KAPPA_FARMER_SKILLBAR)
			GUICtrlSetData($gui_edit_heroesbuilds, $KAPPA_P1_HERO_SKILLBAR & @CRLF & $KAPPA_P2_HERO_SKILLBAR & @CRLF & $KAPPA_BIP_HERO_SKILLBAR)
			GUICtrlSetData($gui_label_farminformations, $KAPPA_FARM_INFORMATIONS)
		Case 'Kilroy'
			GUICtrlSetData($gui_label_farminformations, $KILROY_FARM_INFORMATIONS)
		Case 'Kournans'
			GUICtrlSetData($gui_edit_characterbuilds, $ELA_KOURNANS_FARMER_SKILLBAR)
			GUICtrlSetData($gui_edit_heroesbuilds, _
				$R_KOURNANS_HERO_SKILLBAR & @CRLF & _
				$RT_KOURNANS_HERO_SKILLBAR & @CRLF & _
				$P_KOURNANS_HERO_SKILLBAR _
			)
			GUICtrlSetData($gui_label_farminformations, $KOURNANS_FARM_INFORMATIONS)
		Case 'Kurzick Ferndale'
			GUICtrlSetData($gui_edit_characterbuilds, $generalCharacterSetup)
			GUICtrlSetData($gui_edit_heroesbuilds, $generalHeroesSetup)
			GUICtrlSetData($gui_label_farminformations, $KURZICK_FERNDALE_INFORMATIONS)
		Case 'Kurzick Drazach'
			GUICtrlSetData($gui_edit_characterbuilds, $generalCharacterSetup)
			GUICtrlSetData($gui_edit_heroesbuilds, $generalHeroesSetup)
			GUICtrlSetData($gui_label_farminformations, $KURZICK_DRAZACH_INFORMATIONS)
		Case 'LDOA'
			GUICtrlSetData($gui_label_farminformations, $LDOA_INFORMATIONS)
		Case 'Lightbringer & Sunspear'
			GUICtrlSetData($gui_edit_characterbuilds, $generalCharacterSetup)
			GUICtrlSetData($gui_edit_heroesbuilds, $generalHeroesSetup)
			GUICtrlSetData($gui_label_farminformations, $LIGHTBRINGER_SUNSPEAR_FARM_INFORMATIONS)
		Case 'Lightbringer'
			GUICtrlSetData($gui_edit_characterbuilds, $generalCharacterSetup)
			GUICtrlSetData($gui_edit_heroesbuilds, $generalHeroesSetup)
			GUICtrlSetData($gui_label_farminformations, $LIGHTBRINGER_FARM_INFORMATIONS)
		Case 'LuxonMQ'
			GUICtrlSetData($gui_edit_characterbuilds, $generalCharacterSetup)
			GUICtrlSetData($gui_edit_heroesbuilds, $generalHeroesSetup)
			GUICtrlSetData($gui_label_farminformations, $LUXON_MOUNT_QINKAI_INFORMATIONS)
		Case 'LuxonSS'
			GUICtrlSetData($gui_edit_characterbuilds, $generalCharacterSetup)
			GUICtrlSetData($gui_edit_heroesbuilds, $generalHeroesSetup)
			GUICtrlSetData($gui_label_farminformations, $LUXON_SILENT_SURF_INFORMATIONS)
		Case 'Mantids'
			GUICtrlSetData($gui_edit_characterbuilds, $RA_MANTIDS_FARMER_SKILLBAR)
			GUICtrlSetData($gui_edit_heroesbuilds, $MANTIDS_HERO_SKILLBAR)
			GUICtrlSetData($gui_label_farminformations, $MANTIDS_FARM_INFORMATIONS)
		Case 'Ministerial Commendations'
			GUICtrlSetData($gui_edit_characterbuilds, $DW_COMMENDATIONS_FARMER_SKILLBAR)
			GUICtrlSetData($gui_label_farminformations, $COMMENDATIONS_FARM_INFORMATIONS)
		Case 'Ministerial Com. Sin', 'Ministerial Com. Sin no builds'
			GUICtrlSetData($gui_edit_characterbuilds, $A_COMMENDATIONS_SIN_FARMER_SKILLBAR)
			GUICtrlSetData($gui_label_farminformations, $COMMENDATIONS_SIN_FARM_INFORMATIONS)
		Case 'Minotaurs'
			GUICtrlSetData($gui_edit_characterbuilds, $generalCharacterSetup)
			GUICtrlSetData($gui_edit_heroesbuilds, $generalHeroesSetup)
			GUICtrlSetData($gui_label_farminformations, $MINOTAURS_FARM_INFORMATIONS)
		Case 'Nexus Challenge'
			GUICtrlSetData($gui_edit_characterbuilds, $generalCharacterSetup)
			GUICtrlSetData($gui_edit_heroesbuilds, $generalHeroesSetup)
			GUICtrlSetData($gui_label_farminformations, $NEXUS_CHALLENGE_INFORMATIONS)
		Case 'Auto Vanquish'
			GUICtrlSetData($gui_edit_characterbuilds, $generalCharacterSetup)
			GUICtrlSetData($gui_edit_heroesbuilds, $generalHeroesSetup)
			GUICtrlSetData($gui_label_farminformations, $AUTO_VANQUISH_INFORMATIONS)
		Case 'Auto Explore'
			GUICtrlSetData($gui_edit_characterbuilds, $generalCharacterSetup)
			GUICtrlSetData($gui_edit_heroesbuilds, $generalHeroesSetup)
			GUICtrlSetData($gui_label_farminformations, $AUTO_EXPLORE_INFORMATIONS)
		Case 'Pathing Map Dump'
			GUICtrlSetData($gui_label_farminformations, 'Reads the walkable area of the current map from the game and writes it as a text picture' & @CRLF & _
				'to logs/pathing-<map ID>.txt (# walkable, @ you). Used by the Auto bots; run it to check the area is read right.')
		Case 'Norn'
			GUICtrlSetData($gui_edit_characterbuilds, $generalCharacterSetup)
			GUICtrlSetData($gui_edit_heroesbuilds, $generalHeroesSetup)
			GUICtrlSetData($gui_label_farminformations, $NORN_FARM_INFORMATIONS)
		Case 'Omni Farm'
			GUICtrlSetData($gui_label_farminformations, '')
		Case 'NF Q8 Chest Run'
			GUICtrlSetData($gui_edit_characterbuilds, $NFQ8_CHESTRUNNER_SKILLBAR)
			GUICtrlSetData($gui_label_farminformations, $NFQ8_CHESTRUN_INFORMATIONS)
		Case 'Pongmei'
			GUICtrlSetData($gui_edit_characterbuilds, $PONGMEI_CHESTRUNNER_SKILLBAR)
			GUICtrlSetData($gui_label_farminformations, $PONGMEI_CHESTRUN_INFORMATIONS)
		Case 'Raptors'
			GUICtrlSetData($gui_edit_characterbuilds, _
				'W:' & @TAB & $WN_RAPTORS_FARMER_SKILLBAR & @CRLF & _
				'D:' & @TAB & $DN_RAPTORS_FARMER_SKILLBAR _
			)
			GUICtrlSetData($gui_edit_heroesbuilds, $P_RUNNER_HERO_SKILLBAR)
			GUICtrlSetData($gui_label_farminformations, $RAPTORS_FARM_INFORMATIONS)
		Case 'Siege Golems'
			GUICtrlSetData($gui_edit_characterbuilds, $SIEGE_GOLEMS_PLAYER_SKILLBAR)
			GUICtrlSetData($gui_edit_heroesbuilds, _
				$SIEGE_GOLEMS_OGDEN_SKILLBAR & @CRLF & _
				$SIEGE_GOLEMS_MORGAHN_SKILLBAR _
			)
			GUICtrlSetData($gui_label_farminformations, $SIEGE_GOLEMS_FARM_INFORMATIONS)
		Case 'Skale Fins'
			GUICtrlSetData($gui_edit_characterbuilds, $SKALE_FINS_FARMER_SKILLBAR)
			GUICtrlSetData($gui_label_farminformations, $SKALE_FINS_FARM_INFORMATIONS)
		Case 'Skrees'
			GUICtrlSetData($gui_edit_characterbuilds, $SKREES_FARMER_SKILLBAR)
			GUICtrlSetData($gui_edit_heroesbuilds, _
				$SKREES_RANGER_HERO_SKILLBAR & @CRLF & _
				$SKREES_PARAGON_HERO_SKILLBAR _
			)
			GUICtrlSetData($gui_label_farminformations, $SKREES_FARM_INFORMATIONS)
		Case 'SoO', 'SoO Celerity', 'SoO Celerity + Armor', 'SoO Celerity + Armor no builds', 'SoO Celerity no builds', 'SoO no builds', 'SoO no builds Celerity last level'
			GUICtrlSetData($gui_edit_characterbuilds, $generalCharacterSetup)
			GUICtrlSetData($gui_edit_heroesbuilds, $generalHeroesSetup)
			GUICtrlSetData($gui_label_farminformations, $SOO_FARM_INFORMATIONS)
		Case 'Spirit Slaves'
			GUICtrlSetData($gui_edit_characterbuilds, $SPIRIT_SLAVES_RITUALIST_SKILLBAR)
			GUICtrlSetData($gui_label_farminformations, $SPIRIT_SLAVES_FARM_INFORMATIONS)
		Case 'Spirit Slaves Sin'
			GUICtrlSetData($gui_edit_characterbuilds, $SSS_SIN_SKILLBAR)
			GUICtrlSetData($gui_label_farminformations, $SSS_FARM_INFORMATIONS)
		Case 'Sunspear Armor'
			GUICtrlSetData($gui_edit_characterbuilds, $generalCharacterSetup)
			GUICtrlSetData($gui_edit_heroesbuilds, $generalHeroesSetup)
			GUICtrlSetData($gui_label_farminformations, $SUNSPEAR_ARMOR_FARM_INFORMATIONS)
		Case 'Tasca'
			GUICtrlSetData($gui_edit_characterbuilds, _
				'D:'	& @TAB & $TASCA_DERVISH_CHESTRUNNER_SKILLBAR & @CRLF & _
				'A:'	& @TAB & $TASCA_ASSASSIN_CHESTRUNNER_SKILLBAR & @CRLF & _
				'Me:'	& @TAB & $TASCA_MESMER_CHESTRUNNER_SKILLBAR & @CRLF & _
				'E:'	& @TAB & $TASCA_ELEMENTALIST_CHESTRUNNER_SKILLBAR & @CRLF & _
				'Mo:'	& @TAB & $TASCA_MONK_CHESTRUNNER_SKILLBAR & @CRLF & _
				'N:'	& @TAB & $TASCA_NECROMANCER_CHESTRUNNER_SKILLBAR & @CRLF & _
				'Rt:'	& @TAB & $TASCA_RITUALIST_CHESTRUNNER_SKILLBAR _
			)
			GUICtrlSetData($gui_label_farminformations, $TASCA_CHESTRUN_INFORMATIONS)
		Case 'Tunnels Forsaken'
		 	GUICtrlSetData($gui_edit_characterbuilds, $generalCharacterSetup)
		 	GUICtrlSetData($gui_edit_heroesbuilds, $generalHeroesSetup)
		 	GUICtrlSetData($gui_label_farminformations, $TUNNELS_OF_THE_FORSAKEN_FARM_INFORMATIONS)
		Case 'Underworld'
			GUICtrlSetData($gui_edit_characterbuilds, 'Specialized builds:' & @CRLF & _
				@TAB & $RTA_UNDERWORLD_FARMER_SKILLBAR & @CRLF & _
				@TAB & $ART_UNDERWORLD_FARMER_SKILLBAR & @CRLF & _
				'Or' & $generalCharacterSetup)
			GUICtrlSetData($gui_edit_heroesbuilds, $generalHeroesSetup)
			GUICtrlSetData($gui_label_farminformations, $UNDERWORLD_FARM_INFORMATIONS)
		Case 'UnderworldPantheon'
			GUICtrlSetData($gui_edit_characterbuilds, _
				'A:'	& @TAB & $UW_PANTHEON_A_SKILLBAR & @CRLF & _
				'E:'	& @TAB & $UW_PANTHEON_E_SKILLBAR & @CRLF & _
				'D:'	& @TAB & $UW_PANTHEON_D_SKILLBAR & @CRLF & _
				'Me:'	& @TAB & $UW_PANTHEON_ME_SKILLBAR & @CRLF & _
				'Mo:'	& @TAB & $UW_PANTHEON_MO_SKILLBAR & @CRLF & _
				'N:'	& @TAB & $UW_PANTHEON_N_SKILLBAR & @CRLF & _
				'P:'	& @TAB & $UW_PANTHEON_P_SKILLBAR & @CRLF & _
				'Ra:'	& @TAB & $UW_PANTHEON_RA_SKILLBAR & @CRLF & _
				'RT:'	& @TAB & $UW_PANTHEON_RT_SKILLBAR & @CRLF & _
				'W:'	& @TAB & $UW_PANTHEON_W_SKILLBAR _
			)
			GUICtrlSetData($gui_label_farminformations, $UNDERWORLD_FARM_PANTHEON_INFORMATIONS)
		Case 'UW Chamber Traps'
			GUICtrlSetData($gui_edit_characterbuilds, 'Ra:' & @TAB & $UWCT_SKILLBAR)
			GUICtrlSetData($gui_label_farminformations, $UWCT_FARM_INFORMATIONS)
		Case 'Vaettirs'
			GUICtrlSetData($gui_edit_characterbuilds, $AME_VAETTIRS_FARMER_SKILLBAR & @CRLF & _
				$MEA_VAETTIRS_FARMER_SKILLBAR & @CRLF & $MOA_VAETTIRS_FARMER_SKILLBAR & @CRLF & $EME_VAETTIRS_FARMER_SKILLBAR)
			GUICtrlSetData($gui_label_farminformations, $VAETTIRS_FARM_INFORMATIONS)
		Case 'Varajar Berserkers'
			GUICtrlSetData($gui_edit_characterbuilds, $VARAJAR_BERSERKERS_SKILLBAR)
			GUICtrlSetData($gui_edit_heroesbuilds, $VARAJAR_MARGRID_SKILLBAR & @CRLF & $VARAJAR_MORGAHN_SKILLBAR)
			GUICtrlSetData($gui_label_farminformations, $VARAJAR_BERSERKERS_FARM_INFORMATIONS)
		Case 'Zodiac'
			GUICtrlSetData($gui_edit_characterbuilds, $RA_ZODIAC_FARMER_SKILLBAR)
			GUICtrlSetData($gui_edit_heroesbuilds, $ZODIAC_HERO_SKILLBAR)
			GUICtrlSetData($gui_label_farminformations, $ZODIAC_FARM_INFORMATIONS)
		Case 'Vanguard'
			GUICtrlSetData($gui_edit_characterbuilds, $generalCharacterSetup)
			GUICtrlSetData($gui_edit_heroesbuilds, $generalHeroesSetup)
			GUICtrlSetData($gui_label_farminformations, $VANGUARD_TITLE_FARM_INFORMATIONS)
		Case 'Voltaic'
			GUICtrlSetData($gui_edit_characterbuilds, $generalCharacterSetup)
			GUICtrlSetData($gui_edit_heroesbuilds, $generalHeroesSetup)
			GUICtrlSetData($gui_label_farminformations, $VOLTAIC_FARM_INFORMATIONS)
		Case 'Voltaic no builds'
			GUICtrlSetData($gui_edit_characterbuilds, $generalCharacterSetup)
			GUICtrlSetData($gui_edit_heroesbuilds, $generalHeroesSetup)
			GUICtrlSetData($gui_label_farminformations, $VOLTAIC_FARM_INFORMATIONS)
		Case 'Voltaic no builds Celerity'
			GUICtrlSetData($gui_edit_characterbuilds, $generalCharacterSetup)
			GUICtrlSetData($gui_edit_heroesbuilds, $generalHeroesSetup)
			GUICtrlSetData($gui_label_farminformations, $VOLTAIC_FARM_INFORMATIONS & @CRLF & 'This variant always pops Essence of Celerity in the dungeon, ignoring the consumables checkbox.')
		Case 'Voltaic no builds Armor'
			GUICtrlSetData($gui_edit_characterbuilds, $generalCharacterSetup)
			GUICtrlSetData($gui_edit_heroesbuilds, $generalHeroesSetup)
			GUICtrlSetData($gui_label_farminformations, $VOLTAIC_FARM_INFORMATIONS & @CRLF & 'This variant always pops Armor of Salvation in the dungeon, ignoring the consumables checkbox.')
		Case 'Voltaic no builds Grail'
			GUICtrlSetData($gui_edit_characterbuilds, $generalCharacterSetup)
			GUICtrlSetData($gui_edit_heroesbuilds, $generalHeroesSetup)
			GUICtrlSetData($gui_label_farminformations, $VOLTAIC_FARM_INFORMATIONS & @CRLF & 'This variant always pops Grail of Might in the dungeon, ignoring the consumables checkbox.')
		Case 'War Supply Keiran'
			GUICtrlSetData($gui_label_farminformations, $WAR_SUPPLY_KEIRAN_INFORMATIONS)
		Case 'Manual Mode'
			GUICtrlSetData($gui_label_farminformations, _
				'This mode allows you to use BotsHub to:' & @CRLF & _
				'- open Xunlai Storage' & @CRLF & _
				'- run custom AutoIt instructions from Manual Mode input box in options tab' & @CRLF & _
				'- enable/disabled rendering without running anything special' & @CRLF & _
				'- share account informations (such as effects) with other BotsHub instances')
		Case 'Storage'
			GUICtrlSetData($gui_label_farminformations, 'This runs the inventory management without having to run any specific bot.')
		Case $GUI_FARM_ACTION_RECORDER
			GUICtrlSetData($gui_label_farminformations, $ACTION_RECORDER_INFORMATIONS)
		Case $GUI_FARM_ACTION_PLAYBACK
			GUICtrlSetData($gui_label_farminformations, $ACTION_PLAYBACK_INFORMATIONS)
		Case 'Tests'
			GUICtrlSetData($gui_label_farminformations, 'This runs the RunTests function at the top of the TestSuite.au3 file,' & _
				'allowing you to run anything you want to test.')
		Case 'Tonic Spammer'
			GUICtrlSetData($gui_label_farminformations, 'This consumes tonics from inventory automatically until none are left.')
		Case 'Test Suite'
			GUICtrlSetData($gui_label_farminformations, 'This runs a tests suite to verify some required behaviours from the Hub.')
		Case Else
			Return
	EndSwitch
EndFunc


;~ Bot info of a recorded bot: what the recording does, and the builds it was recorded with
Func UpdateRecordedBotDescription($filePath)
	Local $header = ActionRecordingReadHeader($filePath)
	If Not IsMap($header) Then
		GUICtrlSetData($gui_label_farminformations, $RECORDED_BOT_INFORMATIONS & @CRLF & @CRLF & $filePath & ': ' & $header)
		Return
	EndIf
	Local $party = ActionValue($header, 'party', Null)
	GUICtrlSetData($gui_edit_characterbuilds, ActionValue($party, 'player_build', ''))
	Local $heroes = ActionValue($party, 'heroes', Null)
	Local $heroBuilds = ''
	If IsArray($heroes) Then
		For $i = 0 To UBound($heroes) - 1
			Local $hero = $heroes[$i]
			$heroBuilds &= ActionValue($hero, 'name', '?') & ':' & @TAB & ActionValue($hero, 'build', '') & @CRLF
		Next
	EndIf
	GUICtrlSetData($gui_edit_heroesbuilds, $heroBuilds)
	GUICtrlSetData($gui_label_farminformations, $RECORDED_BOT_INFORMATIONS & @CRLF & @CRLF & RecordingDetails($header))
EndFunc


#Region Statistics management
;~ Fill statistics
Func UpdateStats($result, $elapsedTime = 0)
	; All static variables are initialized only once when UpdateStats() function is called first time
	Local Static $runs = 0
	Local Static $successes = 0
	Local Static $failures = 0
	Local Static $successRatio = 0
	Local Static $totalTime = 0
	Local Static $totalChests = 0
	Local Static $initialExperience = GetExperience()

	Local Static $asuraTitlePoints = GetAsuraTitle()
	Local Static $deldrimorTitlePoints = GetDeldrimorTitle()
	Local Static $nornTitlePoints = GetNornTitle()
	Local Static $vanguardTitlePoints = GetVanguardTitle()
	Local Static $lightbringerTitlePoints = GetLightbringerTitle()
	Local Static $sunspearTitlePoints = GetSunspearTitle()
	Local Static $kurzickTitlePoints = GetKurzickTitle()
	Local Static $luxonTitlePoints = GetLuxonTitle()

	; $NOT_STARTED = -1 : Before every farm loop
	If $result == $NOT_STARTED Then
		Info('Starting run ' & ($runs + 1))
	; $SUCCESS = 0 : Successful farm run
	ElseIf $result == $SUCCESS Then
		$successes += 1
		$runs += 1
		$successRatio = Round(($successes / $runs) * 100, 2)
		$totalTime += $elapsedTime
	; $FAIL = 1 : Failed farm run
	ElseIf $result == $FAIL Then
		$failures += 1
		$runs += 1
		$successRatio = Round(($successes / $runs) * 100, 2)
		$totalTime += $elapsedTime
	EndIf
	; $PAUSE = 2 : Paused run or will pause

	; Global stats
	GUICtrlSetData($gui_label_runs_value, $runs)
	GUICtrlSetData($gui_label_successes_value, $successes)
	GUICtrlSetData($gui_label_failures_value, $failures)
	GUICtrlSetData($gui_label_successratio_value, $successRatio & ' %')
	GUICtrlSetData($gui_label_time_value, ConvertTimeToHourString($totalTime))
	Local $timePerRun = $runs == 0 ? 0 : $totalTime / $runs
	GUICtrlSetData($gui_label_timeperrun_value, ConvertTimeToMinutesString($timePerRun))
	$totalChests += CountOpenedChests()
	ClearChestsMap()
	GUICtrlSetData($gui_label_chests_value, $totalChests)
	GUICtrlSetData($gui_label_experience_value, (GetExperience() - $initialExperience))

	; Title stats
	GUICtrlSetData($gui_label_asuratitle_value, GetAsuraTitle() - $asuraTitlePoints)
	GUICtrlSetData($gui_label_deldrimortitle_value, GetDeldrimorTitle() - $deldrimorTitlePoints)
	GUICtrlSetData($gui_label_norntitle_value, GetNornTitle() - $nornTitlePoints)
	GUICtrlSetData($gui_label_vanguardtitle_value, GetVanguardTitle() - $vanguardTitlePoints)
	GUICtrlSetData($gui_label_kurzicktitle_value, GetKurzickTitle() - $kurzickTitlePoints)
	GUICtrlSetData($gui_label_luxontitle_value, GetLuxonTitle() - $luxonTitlePoints)
	GUICtrlSetData($gui_label_lightbringertitle_value, GetLightbringerTitle() - $lightbringerTitlePoints)
	GUICtrlSetData($gui_label_sunspeartitle_value, GetSunspearTitle() - $sunspearTitlePoints)

	UpdateItemStats()
	Return $timePerRun
EndFunc


Func UpdateItemStats()
	; All static variables are initialized only once when UpdateItemStats() function is called first time
	Local Static $itemsToCount[] = [$ID_GLOB_OF_ECTOPLASM, $ID_OBSIDIAN_SHARD, $ID_LOCKPICK, _
		$ID_MARGONITE_GEMSTONE, $ID_STYGIAN_GEMSTONE, $ID_TITAN_GEMSTONE, $ID_TORMENT_GEMSTONE, _
		$ID_DIESSA_CHALICE, $ID_GOLDEN_RIN_RELIC, $ID_DESTROYER_CORE, $ID_GLACIAL_STONE, _
		$ID_WAR_SUPPLIES, $ID_MINISTERIAL_COMMENDATION, $ID_JADE_BRACELET, _
		$ID_CHUNK_OF_DRAKE_FLESH, $ID_SKALE_FIN, _
		$ID_WINTERSDAY_GIFT, $ID_TOT, $ID_BIRTHDAY_CUPCAKE, $ID_GOLDEN_EGG, $ID_SLICE_OF_PUMPKIN_PIE, _
		$ID_HONEYCOMB, $ID_FRUITCAKE, $ID_SUGARY_BLUE_DRINK, $ID_CHOCOLATE_BUNNY, $ID_DELICIOUS_CAKE, _
		$ID_AMBER_CHUNK, $ID_JADEITE_SHARD]
	Local $itemCounts = CountTheseItems($itemsToCount)
	Local $goldItemsCount = CountGoldItems()
	Local $greenItemsCount = CountGreenItems()

	Local Static $preRunGold = GetGoldCharacter()
	Local Static $preRunGoldItems = $goldItemsCount
	Local Static $preRunGreenItems = $greenItemsCount
	Local Static $totalGold = 0
	Local Static $totalGoldItems = 0
	Local Static $totalGreenItems = 0

	Local Static $preRunEctos = $itemCounts[0]
	Local Static $preRunObsidianShards = $itemCounts[1]
	Local Static $preRunLockpicks = $itemCounts[2]
	Local Static $preRunMargoniteGemstones = $itemCounts[3]
	Local Static $preRunStygianGemstones = $itemCounts[4]
	Local Static $preRunTitanGemstones = $itemCounts[5]
	Local Static $preRunTormentGemstones = $itemCounts[6]
	Local Static $preRunDiessaChalices = $itemCounts[7]
	Local Static $preRunRinRelics = $itemCounts[8]
	Local Static $preRunDestroyerCores = $itemCounts[9]
	Local Static $preRunGlacialStones = $itemCounts[10]
	Local Static $preRunWarSupplies = $itemCounts[11]
	Local Static $preRunMinisterialCommendations = $itemCounts[12]
	Local Static $preRunJadeBracelets = $itemCounts[13]
	Local Static $preRunChunksOfDrakeFlesh = $itemCounts[14]
	Local Static $preRunSkaleFins = $itemCounts[15]
	Local Static $preRunWintersdayGifts = $itemCounts[16]
	Local Static $preRunTrickOrTreats = $itemCounts[17]
	Local Static $preRunBirthdayCupcakes = $itemCounts[18]
	Local Static $preRunGoldenEggs = $itemCounts[19]
	Local Static $preRunPumpkinPieSlices = $itemCounts[20]
	Local Static $preRunHoneyCombs = $itemCounts[21]
	Local Static $preRunFruitCakes = $itemCounts[22]
	Local Static $preRunSugaryBlueDrinks = $itemCounts[23]
	Local Static $preRunChocolateBunnies = $itemCounts[24]
	Local Static $preRunDeliciousCakes = $itemCounts[25]
	Local Static $preRunAmberChunks = $itemCounts[26]
	Local Static $preRunJadeiteShards = $itemCounts[27]

	Local Static $totalEctos = 0
	Local Static $totalObsidianShards = 0
	Local Static $totalLockpicks = 0
	Local Static $totalLockpicksBroken = 0
	Local Static $totalMargoniteGemstones = 0
	Local Static $totalStygianGemstones = 0
	Local Static $totalTitanGemstones = 0
	Local Static $totalTormentGemstones = 0
	Local Static $totalDiessaChalices = 0
	Local Static $totalRinRelics = 0
	Local Static $totalDestroyerCores = 0
	Local Static $totalGlacialStones = 0
	Local Static $totalWarSupplies = 0
	Local Static $totalMinisterialCommendations = 0
	Local Static $totalJadeBracelets = 0
	Local Static $totalChunksOfDrakeFlesh = 0
	Local Static $totalSkaleFins = 0
	Local Static $totalWintersdayGifts = 0
	Local Static $totalTrickOrTreats = 0
	Local Static $totalBirthdayCupcakes = 0
	Local Static $totalGoldenEggs = 0
	Local Static $totalPumpkinPieSlices = 0
	Local Static $totalHoneyCombs = 0
	Local Static $totalFruitCakes = 0
	Local Static $totalSugaryBlueDrinks = 0
	Local Static $totalChocolateBunnies = 0
	Local Static $totalDeliciousCakes = 0
	Local Static $totalAmberChunks = 0
	Local Static $totalJadeiteShards = 0

	; Items stats, including inventory management situations when some items got sold or stored in chest, to update counters accordingly
	; Counting income surplus of every item group after each finished run
	Local $runIncomeGold = GetGoldCharacter() - $preRunGold
	Local $runIncomeGoldItems = $goldItemsCount - $preRunGoldItems
	Local $runIncomeGreenItems = $greenItemsCount - $preRunGreenItems
	Local $runIncomeEctos = $itemCounts[0] - $preRunEctos
	Local $runIncomeObsidianShards = $itemCounts[1] - $preRunObsidianShards
	Local $runIncomeLockpicks = $itemCounts[2] - $preRunLockpicks
	Local $runIncomeMargoniteGemstones = $itemCounts[3] - $preRunMargoniteGemstones
	Local $runIncomeStygianGemstones = $itemCounts[4] - $preRunStygianGemstones
	Local $runIncomeTitanGemstones = $itemCounts[5] - $preRunTitanGemstones
	Local $runIncomeTormentGemstones = $itemCounts[6] - $preRunTormentGemstones
	Local $runIncomeDiessaChalices = $itemCounts[7] - $preRunDiessaChalices
	Local $runIncomeRinRelics = $itemCounts[8] - $preRunRinRelics
	Local $runIncomeDestroyerCores = $itemCounts[9] - $preRunDestroyerCores
	Local $runIncomeGlacialStones = $itemCounts[10] - $preRunGlacialStones
	Local $runIncomeWarSupplies = $itemCounts[11] - $preRunWarSupplies
	Local $runIncomeMinisterialCommendations = $itemCounts[12] - $preRunMinisterialCommendations
	Local $runIncomeJadeBracelets = $itemCounts[13] - $preRunJadeBracelets
	Local $runIncomeChunksOfDrakeFlesh = $itemCounts[14] - $preRunChunksOfDrakeFlesh
	Local $runIncomeSkaleFins = $itemCounts[15] - $preRunSkaleFins
	Local $runIncomeWintersdayGifts = $itemCounts[16] - $preRunWintersdayGifts
	Local $runIncomeTrickOrTreats = $itemCounts[17] - $preRunTrickOrTreats
	Local $runIncomeBirthdayCupcakes = $itemCounts[18] - $preRunBirthdayCupcakes
	Local $runIncomeGoldenEggs = $itemCounts[19] - $preRunGoldenEggs
	Local $runIncomePumpkinPieSlices = $itemCounts[20] - $preRunPumpkinPieSlices
	Local $runIncomeHoneyCombs = $itemCounts[21] - $preRunHoneyCombs
	Local $runIncomeFruitCakes = $itemCounts[22] - $preRunFruitCakes
	Local $runIncomeSugaryBlueDrinks = $itemCounts[23] - $preRunSugaryBlueDrinks
	Local $runIncomeChocolateBunnies = $itemCounts[24] - $preRunChocolateBunnies
	Local $runIncomeDeliciousCakes = $itemCounts[25] - $preRunDeliciousCakes
	Local $runIncomeAmberChunks = $itemCounts[26] - $preRunAmberChunks
	Local $runIncomeJadeiteShards = $itemCounts[27] - $preRunJadeiteShards

	; If income is positive then updating cumulative item stats. Income is negative when selling or storing items in chest
	If $runIncomeGold > 0 Then $totalGold += $runIncomeGold
	If $runIncomeGoldItems > 0 Then $totalGoldItems += $runIncomeGoldItems
	If $runIncomeGreenItems > 0 Then $totalGreenItems += $runIncomeGreenItems
	If $runIncomeEctos > 0 Then $totalEctos += $runIncomeEctos
	If $runIncomeObsidianShards > 0 Then $totalObsidianShards += $runIncomeObsidianShards
	If $runIncomeLockpicks > 0 Then $totalLockpicks += $runIncomeLockpicks
	; Lockpicks broken = net decrease in lockpick inventory during the run
	If $runIncomeLockpicks < 0 Then $totalLockpicksBroken += (-$runIncomeLockpicks)
	If $runIncomeMargoniteGemstones > 0 Then $totalMargoniteGemstones += $runIncomeMargoniteGemstones
	If $runIncomeStygianGemstones > 0 Then $totalStygianGemstones += $runIncomeStygianGemstones
	If $runIncomeTitanGemstones > 0 Then $totalTitanGemstones += $runIncomeTitanGemstones
	If $runIncomeTormentGemstones > 0 Then $totalTormentGemstones += $runIncomeTormentGemstones
	If $runIncomeDiessaChalices > 0 Then $totalDiessaChalices += $runIncomeDiessaChalices
	If $runIncomeRinRelics > 0 Then $totalRinRelics += $runIncomeRinRelics
	If $runIncomeDestroyerCores > 0 Then $totalDestroyerCores += $runIncomeDestroyerCores
	If $runIncomeGlacialStones > 0 Then $totalGlacialStones += $runIncomeGlacialStones
	If $runIncomeWarSupplies > 0 Then $totalWarSupplies += $runIncomeWarSupplies
	If $runIncomeMinisterialCommendations > 0 Then $totalMinisterialCommendations += $runIncomeMinisterialCommendations
	If $runIncomeJadeBracelets > 0 Then $totalJadeBracelets += $runIncomeJadeBracelets
	If $runIncomeChunksOfDrakeFlesh > 0 Then $totalChunksOfDrakeFlesh += $runIncomeChunksOfDrakeFlesh
	If $runIncomeSkaleFins > 0 Then $totalSkaleFins += $runIncomeSkaleFins
	If $runIncomeWintersdayGifts > 0 Then $totalWintersdayGifts += $runIncomeWintersdayGifts
	If $runIncomeTrickOrTreats > 0 Then $totalTrickOrTreats += $runIncomeTrickOrTreats
	If $runIncomeBirthdayCupcakes > 0 Then $totalBirthdayCupcakes += $runIncomeBirthdayCupcakes
	If $runIncomeGoldenEggs > 0 Then $totalGoldenEggs += $runIncomeGoldenEggs
	If $runIncomePumpkinPieSlices > 0 Then $totalPumpkinPieSlices += $runIncomePumpkinPieSlices
	If $runIncomeHoneyCombs > 0 Then $totalHoneyCombs += $runIncomeHoneyCombs
	If $runIncomeFruitCakes > 0 Then $totalFruitCakes += $runIncomeFruitCakes
	If $runIncomeSugaryBlueDrinks > 0 Then $totalSugaryBlueDrinks += $runIncomeSugaryBlueDrinks
	If $runIncomeChocolateBunnies > 0 Then $totalChocolateBunnies += $runIncomeChocolateBunnies
	If $runIncomeDeliciousCakes > 0 Then $totalDeliciousCakes += $runIncomeDeliciousCakes
	If $runIncomeAmberChunks > 0 Then $totalAmberChunks += $runIncomeAmberChunks
	If $runIncomeJadeiteShards > 0 Then $totalJadeiteShards += $runIncomeJadeiteShards

	; updating GUI labels with cumulative items counters
	GUICtrlSetData($gui_label_gold_value, Floor($totalGold/1000) & 'k' & Mod($totalGold, 1000) & 'g')
	GUICtrlSetData($gui_label_golditems_value, $totalGoldItems)
	GUICtrlSetData($gui_label_greenitems_value, $totalGreenItems)
	GUICtrlSetData($gui_label_ectos_value, $totalEctos)
	GUICtrlSetData($gui_label_obsidianshards_value, $totalObsidianShards)
	GUICtrlSetData($gui_label_lockpicks_value, $totalLockpicks)
	GUICtrlSetData($gui_label_lockpicksbroken_value, $totalLockpicksBroken)
	GUICtrlSetData($gui_label_margonitegemstone_value, $totalMargoniteGemstones)
	GUICtrlSetData($gui_label_stygiangemstone_value, $totalStygianGemstones)
	GUICtrlSetData($gui_label_titangemstone_value, $totalTitanGemstones)
	GUICtrlSetData($gui_label_tormentgemstone_value, $totalTormentGemstones)
	GUICtrlSetData($gui_label_diessachalices_value, $totalDiessaChalices)
	GUICtrlSetData($gui_label_rinrelics_value, $totalRinRelics)
	GUICtrlSetData($gui_label_destroyercores_value, $totalDestroyerCores)
	GUICtrlSetData($gui_label_glacialstones_value, $totalGlacialStones)
	GUICtrlSetData($gui_label_warsupplies_value, $totalWarSupplies)
	GUICtrlSetData($gui_label_ministerialcommendations_value, $totalMinisterialCommendations)
	GUICtrlSetData($gui_label_jadebracelets_value, $totalJadeBracelets)
	GUICtrlSetData($gui_label_chunksofdrakeflesh_value, $totalChunksOfDrakeFlesh)
	GUICtrlSetData($gui_label_skalefins_value, $totalSkaleFins)
	GUICtrlSetData($gui_label_wintersdaygifts_value, $totalWintersdayGifts)
	GUICtrlSetData($gui_label_trickortreats_value, $totalTrickOrTreats)
	GUICtrlSetData($gui_label_birthdaycupcakes_value, $totalBirthdayCupcakes)
	GUICtrlSetData($gui_label_goldeneggs_value, $totalGoldenEggs)
	GUICtrlSetData($gui_label_pumpkinpieslices_value, $totalPumpkinPieSlices)
	GUICtrlSetData($gui_label_honeycombs_value, $totalHoneyCombs)
	GUICtrlSetData($gui_label_fruitcakes_value, $totalFruitCakes)
	GUICtrlSetData($gui_label_sugarybluedrinks_value, $totalSugaryBlueDrinks)
	GUICtrlSetData($gui_label_chocolatebunnies_value, $totalChocolateBunnies)
	GUICtrlSetData($gui_label_deliciouscakes_value, $totalDeliciousCakes)
	GUICtrlSetData($gui_label_amberchunks_value, $totalAmberChunks)
	GUICtrlSetData($gui_label_jadeiteshards_value, $totalJadeiteShards)

	; resetting items counters to count income surplus for the next run
	$preRunGold = GetGoldCharacter()
	$preRunGoldItems = $goldItemsCount
	$preRunGreenItems = $greenItemsCount
	$preRunEctos = $itemCounts[0]
	$preRunObsidianShards = $itemCounts[1]
	$preRunLockpicks = $itemCounts[2]
	$preRunMargoniteGemstones = $itemCounts[3]
	$preRunStygianGemstones = $itemCounts[4]
	$preRunTitanGemstones = $itemCounts[5]
	$preRunTormentGemstones = $itemCounts[6]
	$preRunDiessaChalices = $itemCounts[7]
	$preRunRinRelics = $itemCounts[8]
	$preRunDestroyerCores = $itemCounts[9]
	$preRunGlacialStones = $itemCounts[10]
	$preRunWarSupplies = $itemCounts[11]
	$preRunMinisterialCommendations = $itemCounts[12]
	$preRunJadeBracelets = $itemCounts[13]
	$preRunChunksOfDrakeFlesh = $itemCounts[14]
	$preRunSkaleFins = $itemCounts[15]
	$preRunWintersdayGifts = $itemCounts[16]
	$preRunTrickOrTreats = $itemCounts[17]
	$preRunBirthdayCupcakes = $itemCounts[18]
	$preRunGoldenEggs = $itemCounts[19]
	$preRunPumpkinPieSlices = $itemCounts[20]
	$preRunHoneyCombs = $itemCounts[21]
	$preRunFruitCakes = $itemCounts[22]
	$preRunSugaryBlueDrinks = $itemCounts[23]
	$preRunChocolateBunnies = $itemCounts[24]
	$preRunDeliciousCakes = $itemCounts[25]
	$preRunAmberChunks = $itemCounts[26]
	$preRunJadeiteShards = $itemCounts[27]
EndFunc
#EndRegion Statistics management


;~ Refresh rendering button according to current rendering status - should be split from real rendering logic
Func RefreshRenderingButton()
	If $rendering_enabled Then
		ThemeSetButtonColors($gui_renderbutton, $THEME_WARNING_BG, $THEME_WARNING_TEXT)
		GUICtrlSetData($gui_renderbutton, 'Rendering enabled')
	Else
		ThemeSetButtonColors($gui_renderbutton, $THEME_SUCCESS_BG, $THEME_SUCCESS_TEXT)
		GUICtrlSetData($gui_renderbutton, 'Rendering disabled')
	EndIf
EndFunc


;~ Fill characters combobox
Func RefreshCharactersComboBox()
	Local $comboList = ''
	For $i = 1 To $game_clients[0][0]
		If $game_clients[$i][0] <> -1 Then $comboList &= '|' & $game_clients[$i][3]
	Next
	GUICtrlSetData($gui_combo_characterchoice, $comboList, '')
	If ($game_clients[0][0] > 0) Then
		SelectClient(1)
		GUICtrlSetData($gui_combo_characterchoice, $comboList, $game_clients[1][3])
		$character_name = $game_clients[1][3]
	EndIf
EndFunc


;~ Update team comboboxes
Func UpdateTeamComboboxes($autoTeamSetup)
	If $autoTeamSetup Then
		EnableTeamComboboxes()
	Else
		DisableTeamComboboxes()
	EndIf
EndFunc


;~ Enable team comboboxes
Func EnableTeamComboboxes()
	SetTeamControlsEnabled(True)
EndFunc


;~ Disable team comboboxes
Func DisableTeamComboboxes()
	SetTeamControlsEnabled(False)
EndFunc


;~ Enable or disable the team tab controls. Build inputs are only enabled when their build is loaded.
Func SetTeamControlsEnabled($enabled)
	Local $heroCombos[] = [$gui_combo_hero_1, $gui_combo_hero_2, $gui_combo_hero_3, $gui_combo_hero_4, $gui_combo_hero_5, $gui_combo_hero_6, $gui_combo_hero_7]
	Local $buildCheckboxes[] = [$gui_checkbox_load_build_player, $gui_checkbox_load_build_hero_1, $gui_checkbox_load_build_hero_2, $gui_checkbox_load_build_hero_3, _
		$gui_checkbox_load_build_hero_4, $gui_checkbox_load_build_hero_5, $gui_checkbox_load_build_hero_6, $gui_checkbox_load_build_hero_7]
	Local $buildInputs[] = [$gui_input_build_player, $gui_input_build_hero_1, $gui_input_build_hero_2, $gui_input_build_hero_3, _
		$gui_input_build_hero_4, $gui_input_build_hero_5, $gui_input_build_hero_6, $gui_input_build_hero_7]

	ThemeSetEnabled($gui_label_player, $enabled)
	ThemeSetEnabled($gui_checkbox_load_build_all, $enabled)
	For $i = 0 To UBound($heroCombos) - 1
		ThemeSetEnabled($heroCombos[$i], $enabled)
	Next
	For $i = 0 To UBound($buildCheckboxes) - 1
		ThemeSetEnabled($buildCheckboxes[$i], $enabled)
		ThemeSetEnabled($buildInputs[$i], $enabled And GUICtrlRead($buildCheckboxes[$i]) == $GUI_CHECKED)
	Next
EndFunc


;~ Enable most comboboxes
Func EnableGUIComboboxes()
	; Enabling changing account is non trivial
	;GUICtrlSetState($gui_combo_characterchoice, $GUI_ENABLE)
	SetBotSelectionEnabled(True)
	UpdateTeamComboboxes($run_options_cache['team.automatic_team_setup'])
EndFunc


;~ Disable most comboboxes
Func DisableGUIComboboxes()
	GUICtrlSetState($gui_combo_characterchoice, $GUI_DISABLE)
	SetBotSelectionEnabled(False)
	DisableTeamComboboxes()
EndFunc


;~ The bot and its options cannot be changed while it runs
Func SetBotSelectionEnabled($enabled)
	ThemeSetEnabled($gui_tree_nav, $enabled)
	ThemeSetEnabled($gui_input_search, $enabled)
	ThemeSetEnabled($gui_combo_presets, $enabled)
	ThemeSetEnabled($gui_button_resetoptions, $enabled)
	For $i = 0 To $GUI_VARIANT_PILL_COUNT - 1
		ThemeSetEnabled($gui_variant_pills[$i], $enabled)
	Next
EndFunc


;~ Update the progress bar
Func UpdateProgressBar($totalDuration = 0)
	Local Static $duration
	If IsDeclared('totalDuration') And $totalDuration <> 0 Then
		$duration = $totalDuration
	EndIf
	Local $progress = Floor((TimerDiff($run_timer) / $duration) * 100)
	; capping run progress at 98%
	If $progress > 98 Then $progress = 98
	ThemeProgressSet($progress)
EndFunc


;~ Update the progress bar to 100%
Func CompleteGUIFarmProgress()
	ThemeProgressSet(100)
EndFunc


;~ Show kept items whose merchant value is a multiple of 100 (100, 200, 300, 400 GV)
Func UpdateSharedLootAlert()
	Local Static $blinkOn = False
	If $gui_label_sharedlootalert == Null Then Return
	If $shared_loot_gold_value_alert == '' Then Return
	If GUICtrlRead($gui_label_sharedlootalert) <> $shared_loot_gold_value_alert Then
		GUICtrlSetData($gui_label_sharedlootalert, $shared_loot_gold_value_alert)
		GUICtrlSetState($gui_label_sharedlootalert, $GUI_SHOW)
	EndIf
	$blinkOn = Not $blinkOn
	ThemeSetTextColor($gui_label_sharedlootalert, $blinkOn ? $THEME_DANGER_TEXT : $THEME_TEXT_MUTED)
EndFunc
#EndRegion Handlers
#EndRegion GUI


#Region Configuration
;~ Fill the presets combo box: saved presets (conf/farm/*.json) plus an entry to save the current options as a preset
Func FillConfigurationCombo($configuration = 'Default Farm Configuration')
	#forceref $configuration
	Local $files = _FileListToArray(@ScriptDir & '/conf/farm/', '*.json', $FLTA_FILES)
	Local $comboList = '|' & $GUI_PRESETS_PLACEHOLDER
	If @error == 0 Then
		For $i = 1 To $files[0]
			Local $fileNameTrimmed = StringTrimRight($files[$i], 5)
			If $fileNameTrimmed <> '' Then $comboList &= '|' & $fileNameTrimmed
		Next
	EndIf
	$comboList &= '|' & $GUI_PRESETS_SAVE
	GUICtrlSetData($gui_combo_presets, $comboList, $GUI_PRESETS_PLACEHOLDER)
EndFunc


;~ Read given config from JSON
Func ApplyConfigToGUI()
	GUICtrlSetData($gui_combo_characterchoice, $character_name)
	UpdateBotHeader()
	UpdateFarmDescription($farm_name)
	UpdateActionRecordingPanels()

	GUICtrlSetData($gui_combo_weaponslot, $run_options_cache['run.weapon_slot'])
	GUICtrlSetData($gui_combo_bagscount, $bags_count)
	GUICtrlSetData($gui_combo_districtchoice, $district_name)
	RefreshRenderingButton()
	GUICtrlSetState($gui_checkbox_loopruns, $run_options_cache['run.loop_mode'] ? $GUI_CHECKED : $GUI_UNCHECKED)
	GUICtrlSetState($gui_checkbox_hardmode, $run_options_cache['run.hard_mode'] ? $GUI_CHECKED : $GUI_UNCHECKED)
	GUICtrlSetState($gui_checkbox_farmmaterialsmidrun, $run_options_cache['run.farm_materials_mid_run'] ? $GUI_CHECKED : $GUI_UNCHECKED)
	GUICtrlSetState($gui_checkbox_useconsumables, $run_options_cache['run.consume_consumables'] ? $GUI_CHECKED : $GUI_UNCHECKED)
	GUICtrlSetState($gui_checkbox_useconsets, $run_options_cache['run.use_consets'] ? $GUI_CHECKED : $GUI_UNCHECKED)
	GUICtrlSetState($gui_checkbox_usescrolls, $run_options_cache['run.use_scrolls'] ? $GUI_CHECKED : $GUI_UNCHECKED)
	GUICtrlSetState($gui_checkbox_uselegionnaire, $run_options_cache['run.use_legionnaire'] ? $GUI_CHECKED : $GUI_UNCHECKED)
	GUICtrlSetState($gui_checkbox_usescoutingitems, $run_options_cache['run.use_scouting_items'] ? $GUI_CHECKED : $GUI_UNCHECKED)
	GUICtrlSetState($gui_checkbox_usetrifecta, $run_options_cache['run.use_trifecta'] ? $GUI_CHECKED : $GUI_UNCHECKED)
	GUICtrlSetState($gui_checkbox_usefeast, $run_options_cache['run.use_feast'] ? $GUI_CHECKED : $GUI_UNCHECKED)
	GUICtrlSetState($gui_checkbox_gooffline, $run_options_cache['run.go_offline'] ? $GUI_CHECKED : $GUI_UNCHECKED)
	GUICtrlSetState($gui_checkbox_flashwhisper, $run_options_cache['run.flash_whisper'] ? $GUI_CHECKED : $GUI_UNCHECKED)
	GUICtrlSetState($gui_checkbox_sortitems, $run_options_cache['run.sort_items'] ? $GUI_CHECKED : $GUI_UNCHECKED)
	GUICtrlSetState($gui_checkbox_collectdata, $run_options_cache['run.collect_data'] ? $GUI_CHECKED : $GUI_UNCHECKED)
	GUICtrlSetState($gui_radiobutton_donatepoints, $run_options_cache['run.donate_faction_points'] ? $GUI_CHECKED : $GUI_UNCHECKED)
	GUICtrlSetState($gui_radiobutton_buyfactionresources, $run_options_cache['run.buy_faction_resources'] ? $GUI_CHECKED : $GUI_UNCHECKED)
	GUICtrlSetState($gui_radiobutton_buyfactionscrolls, $run_options_cache['run.buy_faction_scrolls'] ? $GUI_CHECKED : $GUI_UNCHECKED)

	GUICtrlSetState($gui_checkbox_automaticteamsetup, $run_options_cache['team.automatic_team_setup'] ? $GUI_CHECKED : $GUI_UNCHECKED)
	GUICtrlSetData($gui_combo_hero_1, $run_options_cache['team.hero_1'])
	GUICtrlSetData($gui_combo_hero_2, $run_options_cache['team.hero_2'])
	GUICtrlSetData($gui_combo_hero_3, $run_options_cache['team.hero_3'])
	GUICtrlSetData($gui_combo_hero_4, $run_options_cache['team.hero_4'])
	GUICtrlSetData($gui_combo_hero_5, $run_options_cache['team.hero_5'])
	GUICtrlSetData($gui_combo_hero_6, $run_options_cache['team.hero_6'])
	GUICtrlSetData($gui_combo_hero_7, $run_options_cache['team.hero_7'])
	GUICtrlSetState($gui_checkbox_load_build_all, $run_options_cache['team.load_all_builds'] ? $GUI_CHECKED : $GUI_UNCHECKED)
	GUICtrlSetState($gui_checkbox_load_build_player, $run_options_cache['team.load_player_build'] ? $GUI_CHECKED : $GUI_UNCHECKED)
	GUICtrlSetState($gui_checkbox_load_build_hero_1, $run_options_cache['team.load_hero_1_build'] ? $GUI_CHECKED : $GUI_UNCHECKED)
	GUICtrlSetState($gui_checkbox_load_build_hero_2, $run_options_cache['team.load_hero_2_build'] ? $GUI_CHECKED : $GUI_UNCHECKED)
	GUICtrlSetState($gui_checkbox_load_build_hero_3, $run_options_cache['team.load_hero_3_build'] ? $GUI_CHECKED : $GUI_UNCHECKED)
	GUICtrlSetState($gui_checkbox_load_build_hero_4, $run_options_cache['team.load_hero_4_build'] ? $GUI_CHECKED : $GUI_UNCHECKED)
	GUICtrlSetState($gui_checkbox_load_build_hero_5, $run_options_cache['team.load_hero_5_build'] ? $GUI_CHECKED : $GUI_UNCHECKED)
	GUICtrlSetState($gui_checkbox_load_build_hero_6, $run_options_cache['team.load_hero_6_build'] ? $GUI_CHECKED : $GUI_UNCHECKED)
	GUICtrlSetState($gui_checkbox_load_build_hero_7, $run_options_cache['team.load_hero_7_build'] ? $GUI_CHECKED : $GUI_UNCHECKED)
	GUICtrlSetData($gui_input_build_player, $run_options_cache['team.player_build'])
	GUICtrlSetData($gui_input_build_hero_1, $run_options_cache['team.hero_1_build'])
	GUICtrlSetData($gui_input_build_hero_2, $run_options_cache['team.hero_2_build'])
	GUICtrlSetData($gui_input_build_hero_3, $run_options_cache['team.hero_3_build'])
	GUICtrlSetData($gui_input_build_hero_4, $run_options_cache['team.hero_4_build'])
	GUICtrlSetData($gui_input_build_hero_5, $run_options_cache['team.hero_5_build'])
	GUICtrlSetData($gui_input_build_hero_6, $run_options_cache['team.hero_6_build'])
	GUICtrlSetData($gui_input_build_hero_7, $run_options_cache['team.hero_7_build'])
	UpdateTeamComboboxes($run_options_cache['team.automatic_team_setup'])
EndFunc


;~ Push the team stored in the settings into the team tab without touching the rest of the GUI
Func RefreshTeamTabFromSettings()
	If $gui_combo_hero_1 == 0 Or $gui_combo_hero_1 == Null Then Return
	GUICtrlSetData($gui_combo_hero_1, $run_options_cache['team.hero_1'])
	GUICtrlSetData($gui_combo_hero_2, $run_options_cache['team.hero_2'])
	GUICtrlSetData($gui_combo_hero_3, $run_options_cache['team.hero_3'])
	GUICtrlSetData($gui_combo_hero_4, $run_options_cache['team.hero_4'])
	GUICtrlSetData($gui_combo_hero_5, $run_options_cache['team.hero_5'])
	GUICtrlSetData($gui_combo_hero_6, $run_options_cache['team.hero_6'])
	GUICtrlSetData($gui_combo_hero_7, $run_options_cache['team.hero_7'])
	GUICtrlSetData($gui_input_build_player, $run_options_cache['team.player_build'])
	GUICtrlSetData($gui_input_build_hero_1, $run_options_cache['team.hero_1_build'])
	GUICtrlSetData($gui_input_build_hero_2, $run_options_cache['team.hero_2_build'])
	GUICtrlSetData($gui_input_build_hero_3, $run_options_cache['team.hero_3_build'])
	GUICtrlSetData($gui_input_build_hero_4, $run_options_cache['team.hero_4_build'])
	GUICtrlSetData($gui_input_build_hero_5, $run_options_cache['team.hero_5_build'])
	GUICtrlSetData($gui_input_build_hero_6, $run_options_cache['team.hero_6_build'])
	GUICtrlSetData($gui_input_build_hero_7, $run_options_cache['team.hero_7_build'])
EndFunc
#EndRegion Configuration


#Region Loot Tree View Management
;~ Fill inventory cache from JSON
Func FillInventoryCacheFromJSON($jsonNode, $currentPath)
	If IsMap($jsonNode) Then
		Local $checked = True
		For $key In MapKeys($jsonNode)
			If Not FillInventoryCacheFromJSON($jsonNode[$key], ($currentPath == '') ? $key : ($currentPath & '.' & $key)) Then $checked = False
		Next
		$inventory_management_cache[$currentPath] = $checked
		Return $checked
	Else
		$inventory_management_cache[$currentPath] = $jsonNode
		Return $jsonNode
	EndIf
EndFunc


;~ Build TreeView from flat map
Func BuildTreeViewFromCache($guiTreeviewHandle)
	; Tree items must be created in the window holding the tree (the inventory tab)
	Local $previousWindow = GUISwitch($gui_pages[$GUI_PAGE_INVENTORY])
	BuildTreeViewFromCacheInCurrentWindow($guiTreeviewHandle)
	GUISwitch($previousWindow)
EndFunc


;~ Build TreeView from flat map, in the current window
Func BuildTreeViewFromCacheInCurrentWindow($guiTreeviewHandle)
	_GUICtrlTreeView_DeleteAll($guiTreeviewHandle)
	Local $mapTreeViewIDs[]
	For $key In MapKeys($inventory_management_cache)
		; Parent item, no need to draw it
		If $key == '' Then ContinueLoop
		; Derived value, does not show in interface
		If StringLeft($key, 1) == '@' Then ContinueLoop

		Local $bananaSplit = StringSplit($key, '.')
		Local $current = Null
		Local $currentPath = ''
		For $i = 1 To $bananaSplit[0]
			Local $part = $bananaSplit[$i]
			$currentPath &= ($currentPath == '') ? $part : ('.' & $part)
			If $mapTreeViewIDs[$currentPath] <> Null Then
				; Already exists in map
				$current = $mapTreeViewIDs[$currentPath]
			Else
				; Does not exist yet, create and add to map
				$current = GUICtrlCreateTreeViewItem($part, $current <> Null ? $current : $guiTreeviewHandle)
				$mapTreeViewIDs[$currentPath] = $current
			EndIf
		Next
		_GUICtrlTreeView_SetChecked($guiTreeviewHandle, $current, $inventory_management_cache[$key])
	Next
EndFunc


;~ Fill the inventory cache with the treeview data
Func FillInventoryCacheFromTreeView($treeViewHandle)
	IterateOverTreeView(Null, $treeViewHandle, Null, '', AddToInventoryCache)
EndFunc


;~ Utility function to add treeview elements to the inventory cache
Func AddToInventoryCache(ByRef $context, $treeViewHandle, $treeViewItem, $currentPath)
	$inventory_management_cache[$currentPath] = _GUICtrlTreeView_GetChecked($treeViewHandle, $treeViewItem)
EndFunc


;~ Creating a JSON node from a treeview
Func BuildJSONFromTreeView($treeViewHandle, $treeViewItem = Null, $currentPath = '')
	Local $jsonObject
	IterateOverTreeView($jsonObject, $treeViewHandle, $treeViewItem, $currentPath, AddLeavesToJSONObject)
	Return $jsonObject
EndFunc


;~ Utility function to add treeview elements to a JSON object
Func AddLeavesToJSONObject(ByRef $context, $treeViewHandle, $treeViewItem, $currentPath)
	; We are on a leaf
	If _GUICtrlTreeView_GetChildCount($treeViewHandle, $treeViewItem) <= 0 Then
		_JSON_addChangeDelete($context, $currentPath, _GUICtrlTreeView_GetChecked($treeViewHandle, $treeViewItem))
	EndIf
EndFunc


;~ Creating an array from a treeview
Func BuildArrayFromTreeView($treeViewHandle, $treeViewItem = Null, $currentPath = '', $recursive = True)
	Local $array[0]
	IterateOverTreeView($array, $treeViewHandle, $treeViewItem, $currentPath, AddLeafToArray, $recursive ? -1 : 2)
	Return $array
EndFunc


;~ Utility function to add treeview elements to an array
Func AddLeafToArray(ByRef $context, $treeViewHandle, $treeViewItem, $currentPath)
	; We are on a leaf
	If _GUICtrlTreeView_GetChildCount($treeViewHandle, $treeViewItem) <= 0 Then
		If _GUICtrlTreeView_GetChecked($treeViewHandle, $treeViewItem) Then _ArrayAdd($context, $currentPath)
	EndIf
EndFunc


;~ Iterate over a treeview and make an operation on every node - can be called on root node (Null) or any other node
Func IterateOverTreeView(ByRef $context, $treeViewHandle, $treeViewItem = Null, $currentPath = '', $functionToApply = Null, $maxDepth = -1)
	If $treeViewItem == Null Then
		$treeViewItem = _GUICtrlTreeView_GetFirstItem($treeViewHandle)
		While $treeViewItem <> 0
			IterateOverTreeItem($context, $treeViewHandle, $treeViewItem, $currentPath, $functionToApply, 1, $maxDepth)
			$treeViewItem = _GUICtrlTreeView_GetNextSibling($treeViewHandle, $treeViewItem)
		WEnd
		Return
	EndIf
	IterateOverTreeItem($context, $treeViewHandle, $treeViewItem, $currentPath, $functionToApply, 1, $maxDepth)
EndFunc


;~ Iterate over a treeview item and make an operation on every node - cannot be called on root node (Null)
Func IterateOverTreeItem(ByRef $context, $treeViewHandle, $treeViewItem, $currentPath, $functionToApply, $currentDepth, $maxDepth)
	If $maxDepth <> -1 And $currentDepth > $maxDepth Then Return
	Local $treeViewItemName = _GUICtrlTreeView_GetText($treeViewHandle, $treeViewItem)
	Local $newPath = ($currentPath == '') ? $treeViewItemName : $currentPath & '.' & $treeViewItemName
	If $functionToApply <> Null Then $functionToApply($context, $treeViewHandle, $treeViewItem, $newPath)

	Local $child = _GUICtrlTreeView_GetFirstChild($treeViewHandle, $treeViewItem)
	While $child <> 0
		IterateOverTreeItem($context, $treeViewHandle, $child, $newPath, $functionToApply, $currentDepth + 1, $maxDepth)
		$child = _GUICtrlTreeView_GetNextSibling($treeViewHandle, $child)
	WEnd
EndFunc
#EndRegion Loot Tree View Management


Func RenameGUI($gui_title)
	WinSetTitle($gui_botshub, '', $gui_title)
EndFunc


Func EnableStartButton()
	GUICtrlSetData($gui_startbutton, 'Start')
	ThemeSetEnabled($gui_startbutton, True)
	ThemeSetButtonColors($gui_startbutton, $THEME_ACCENT, $THEME_ON_ACCENT)
EndFunc


#Region Dead GUI code but keep because it could come handy
;~ Create and destroy a temporary GUI hosting a list of things to pick from
Func OpenPickWindow()
	Local $windowWidth = 200
	Local $windowHeight = 500
	Local $mainPos = WinGetPos($gui_botshub)
	Local $windowXPos = $mainPos[0] + $mainPos[2] - $windowWidth - 75
	Local $windowYPos = $mainPos[1] + 25

	; need to be global
	$temporary_gui = GUICreate('List of stuff', $windowWidth, $windowHeight, $windowXPos, $windowYPos, BitOR($WS_POPUP, $WS_BORDER), $WS_EX_TOOLWINDOW)
	Local $list = GUICtrlCreateList('', 8, 8, $windowWidth - 16, $windowHeight - 16, BitOR($LBS_EXTENDEDSEL, $WS_VSCROLL, $LBS_NOINTEGRALHEIGHT))

	; Fill list
	Local $alreadyPickedStuff = $map['pickedStuff']
	If $alreadyPickedStuff == Null Then
		Local $alreadyPickedStuff[]
		$map['pickedStuff'] = $alreadyPickedStuff
	EndIf
	For $i = 0 To UBound($ARRAY_STUFF) - 1
		GUICtrlSetData($list, $ARRAY_STUFF[$i])
		If $alreadyPickedStuff[$ARRAY_STUFF[$i]] <> Null Then _GUICtrlListBox_SetSel($list, $i, 1)
	Next

	; need to be global
	$temporary_gui_opened = True
	GUIRegisterMsg($GUI_WM_ACTIVATE, 'TemporaryGUIWMActivateHandler')
	GUISetState(@SW_SHOW, $temporary_gui)

	While $temporary_gui_opened
		Switch GUIGetMsg()
			Case $GUI_EVENT_CLOSE
				$temporary_gui_opened = False
		EndSwitch
	WEnd

	; harvest while GUI still exists
	Local $selectedStuff[]
	Local $selectedIndices = _GUICtrlListBox_GetSelItems($list)
	For $i = 1 To $selectedIndices[0]
		$selectedStuff[_GUICtrlListBox_GetText($list, $selectedIndices[$i])] = 1
	Next
	$map['pickedStuff'] = $selectedStuff
	GUIDelete($temporary_gui)
EndFunc


;~ Handler to catch clicks outside of temporary GUI
Func TemporaryGUIWMActivateHandler($handle, $message, $param)
	If $handle = $temporary_gui Then
		If BitAND($param, 0xFFFF) = $GUI_WA_INACTIVE Then
			$temporary_gui_opened = False
		EndIf
	EndIf
	Return $GUI_RUNDEFMSG
EndFunc


;~ Getting ticked loot options from checkboxes as array
Func GetLootOptionsTickedCheckboxes($startingPoint, $treeViewHandle = $gui_treeview_lootoptions, $pathDelimiter = '.', $recursive = True)
	Local $treeViewItem = FindNodeInTreeView($treeViewHandle, Null, $startingPoint, $pathDelimiter)
	Return $treeViewItem == Null ? Null : BuildArrayFromTreeView($treeViewHandle, $treeViewItem, '', $recursive)
EndFunc


;~ Find a node in a treeview by its path as string
Func FindNodeInTreeView($treeViewHandle, $treeViewItem = Null, $path = '', $pathDelimiter = '.')
	Local $pathArray = StringSplit($path, $pathDelimiter)
	; Caution in AutoIT, StringSplit function returns array in which first element is count of items
	Local $pathArraySize = $pathArray[0]
	If $pathArraySize == 0 Or $path == '' Then Return Null
	If $treeViewItem == Null Then $treeViewItem = _GUICtrlTreeView_GetFirstItem($treeViewHandle)
	Return FindNodeInTreeViewHelper($treeViewHandle, $treeViewItem, $pathArray, 1)
EndFunc


;~ Find a node in a treeview by its path as string
Func FindNodeInTreeViewHelper($treeViewHandle, $treeViewItem, $pathArray, $pathArrayIndex)
	Local $treeViewItemName, $treeViewItemChildCount, $treeViewItemFirstChild
	While $treeViewItem <> 0
		$treeViewItemName = _GUICtrlTreeView_GetText($treeViewHandle, $treeViewItem)
		$treeViewItemChildCount = _GUICtrlTreeView_GetChildCount($treeViewHandle, $treeViewItem)
		If $treeViewItemName == $pathArray[$pathArrayIndex] Then
			If $pathArrayIndex == UBound($pathArray) - 1 Then
				Return $treeViewItem
			Else
				Return FindNodeInTreeViewHelper($treeViewHandle, _GUICtrlTreeView_GetFirstChild($treeViewHandle, $treeViewItem), $pathArray, $pathArrayIndex + 1)
			EndIf
		EndIf
		$treeViewItem = _GUICtrlTreeView_GetNextSibling($treeViewHandle, $treeViewItem)
	WEnd
	Return Null
EndFunc


;~ Find the child from the given treeview by its name
Func FindDirectChildTreeViewItem($treeViewHandle, $treeViewItem, $name)
	If $treeViewItem == Null Then
		$treeViewItem = _GUICtrlTreeView_GetFirstItem($treeViewHandle)
	EndIf
	Return FindDirectChildTreeViewItemHelper($treeViewHandle, $treeViewItem, $name)
EndFunc


;~ Find a node in a treeview by its path as string
Func FindDirectChildTreeViewItemHelper($treeViewHandle, $treeViewItem, $name)
	Local $treeViewItemName
	While $treeViewItem <> 0
		$treeViewItemName = _GUICtrlTreeView_GetText($treeViewHandle, $treeViewItem)
		If $treeViewItemName == $name Then
			Return $treeViewItem
		EndIf
		$treeViewItem = _GUICtrlTreeView_GetNextSibling($treeViewHandle, $treeViewItem)
	WEnd
	Return Null
EndFunc


;~ Creating a treeview from a JSON node
Func BuildTreeViewFromJSON($parentItem, $jsonNode)
	If IsMap($jsonNode) Then
		Local $isChecked = True
		For $key In MapKeys($jsonNode)
			Local $keyHandle = GUICtrlCreateTreeViewItem($key, $parentItem)
			If Not BuildTreeViewFromJSON($keyHandle, $jsonNode[$key]) Then $isChecked = False
		Next
		_GUICtrlTreeView_SetChecked($gui_treeview_lootoptions, $parentItem, $isChecked)
		Return $isChecked
	EndIf
	; Leaf node: this node is true or false
	_GUICtrlTreeView_SetChecked($gui_treeview_lootoptions, $parentItem, $jsonNode)
	Return $jsonNode == True
EndFunc


;~ Function to recursively traverse a branch in a tree view to check if any child in that branch is checked
Func IsAnyChildInBranchChecked($treeViewHandle, $treeViewItem)
	; Check if current tree node item is checked
	If _GUICtrlTreeView_GetChecked($treeViewHandle, $treeViewItem) Then Return True

	; Recursively check all child items of provided $treeViewItem
	If _GUICtrlTreeView_GetChildren($treeViewHandle, $treeViewItem) Then
		Local $childHandle = _GUICtrlTreeView_GetFirstChild($treeViewHandle, $treeViewItem)
		While $childHandle <> 0
			If IsAnyChildInBranchChecked($treeViewHandle, $childHandle) Then Return True
			$childHandle = _GUICtrlTreeView_GetNextChild($treeViewHandle, $childHandle)
		WEnd
	EndIf

	Return False
EndFunc


;~ Function to check if any checkbox is checked in a branch starting in node provided as path string
Func IsAnyLootOptionInBranchChecked($startNodePath, $treeViewHandle = $gui_treeview_lootoptions, $pathDelimiter = '.')
	Local $treeViewItem = FindNodeInTreeView($treeViewHandle, Null, $startNodePath, $pathDelimiter)
	Return $treeViewItem == Null ? False : IsAnyChildInBranchChecked($treeViewHandle, $treeViewItem)
EndFunc


#EndRegion Dead GUI code but keep because it could come handy


#Region Bot list
;~ (Re)build the bot list: recent farms, then each category with its bots, filtered by the search box
Func BuildNavigationTree()
	Local $treeHandle = GUICtrlGetHandle($gui_tree_nav)
	Local $search = StringStripWS(GUICtrlRead($gui_input_search), $STR_STRIPLEADING + $STR_STRIPTRAILING)
	; Tree items must be created in the window holding the tree
	Local $previousWindow = GUISwitch($gui_panel_nav)
	$nav_rebuilding = True
	_GUICtrlTreeView_BeginUpdate($treeHandle)

	; Bots were created after their category: deleting in reverse order removes them first
	For $i = UBound($nav_item_ids) - 1 To 0 Step -1
		GUICtrlDelete($nav_item_ids[$i])
	Next
	ReDim $nav_item_ids[0]
	Local $emptyItems[], $emptyBots[]
	$nav_items = $emptyItems
	$nav_bot_items = $emptyBots

	If $search == '' Then
		Local $recent = LoadRecentFarms()
		Local $recentFarms[0]
		For $i = 0 To UBound($recent) - 1
			If MapExists($farm_map, $recent[$i]) Then _ArrayAdd($recentFarms, $recent[$i])
		Next
		If UBound($recentFarms) > 0 Then
			Local $recentItem = AddNavigationCategory($RECENT_FARMS_CATEGORY, $THEME_TEXT_MUTED, UBound($recentFarms))
			For $i = 0 To UBound($recentFarms) - 1
				AddNavigationItem(CatalogDisplayName($recentFarms[$i]), $recentItem, 'F:' & $recentFarms[$i])
			Next
			ExpandNavigationCategory($recentItem, $RECENT_FARMS_CATEGORY, $search)
		EndIf
	EndIf

	For $categoryIndex = 0 To UBound($BOT_CATEGORIES) - 1
		Local $category = $BOT_CATEGORIES[$categoryIndex][0]
		Local $bots[0]
		For $botIndex = 0 To UBound($catalog_bot_name) - 1
			If $catalog_bot_category[$botIndex] == $category And CatalogBotMatches($botIndex, $search) Then _ArrayAdd($bots, $botIndex)
		Next
		If UBound($bots) == 0 Then ContinueLoop

		Local $categoryItem = AddNavigationCategory($category, $BOT_CATEGORIES[$categoryIndex][1], UBound($bots))
		For $i = 0 To UBound($bots) - 1
			Local $bot = $bots[$i]
			Local $label = $catalog_bot_name[$bot]
			If $catalog_bot_count[$bot] > 1 Then $label &= '  (' & $catalog_bot_count[$bot] & ')'
			Local $botItem = AddNavigationItem($label, $categoryItem, 'B:' & $bot)
			$nav_bot_items[$bot] = GUICtrlGetHandle($botItem)
		Next
		ExpandNavigationCategory($categoryItem, $category, $search)
	Next

	; Keep the selected bot highlighted
	If $gui_selected_bot >= 0 And MapExists($nav_bot_items, $gui_selected_bot) Then _GUICtrlTreeView_SelectItem($treeHandle, $nav_bot_items[$gui_selected_bot])
	_GUICtrlTreeView_EndUpdate($treeHandle)
	$nav_rebuilding = False
	GUISwitch($previousWindow)
EndFunc


;~ Add a category to the bot list
Func AddNavigationCategory($name, $color, $count)
	Local $item = GUICtrlCreateTreeViewItem($name & '  (' & $count & ')', $gui_tree_nav)
	GUICtrlSetColor($item, $color)
	_GUICtrlTreeView_SetBold(GUICtrlGetHandle($gui_tree_nav), GUICtrlGetHandle($item), True)
	_ArrayAdd($nav_item_ids, $item)
	$nav_items[String(GUICtrlGetHandle($item))] = 'C:' & $name
	Return $item
EndFunc


;~ Add a bot (or a recent farm) under a category
Func AddNavigationItem($text, $parentItem, $target)
	Local $item = GUICtrlCreateTreeViewItem($text, $parentItem)
	_ArrayAdd($nav_item_ids, $item)
	$nav_items[String(GUICtrlGetHandle($item))] = $target
	Return $item
EndFunc


;~ Open a category when searching or when the user left it open
Func ExpandNavigationCategory($item, $category, $search)
	If $search <> '' Or (MapExists($nav_expanded, $category) And $nav_expanded[$category]) Then GUICtrlSetState($item, $GUI_EXPAND)
EndFunc


;~ Bot list events, received through dummy controls
Func GuiNavigationHandler()
	Switch @GUI_CtrlId
		Case $gui_button_reload_recordings
			ReloadRecordedBots()
		Case $gui_dummy_search
			BuildNavigationTree()
		Case $gui_dummy_navselect
			Local $key = String($nav_pending_item)
			If Not MapExists($nav_items, $key) Then Return
			Local $target = $nav_items[$key]
			Switch StringLeft($target, 2)
				Case 'B:'
					SelectBot(Number(StringTrimLeft($target, 2)))
				Case 'F:'
					SelectFarm(StringTrimLeft($target, 2))
				Case 'C:'
					; Clicking a category opens or closes it (moving through the list with the keyboard does not)
					If Not $nav_pending_by_mouse Then Return
					Local $treeHandle = GUICtrlGetHandle($gui_tree_nav)
					Local $expand = Not _GUICtrlTreeView_GetExpanded($treeHandle, $nav_pending_item)
					_GUICtrlTreeView_Expand($treeHandle, $nav_pending_item, $expand)
					If GUICtrlRead($gui_input_search) == '' Then $nav_expanded[StringTrimLeft($target, 2)] = $expand
			EndSwitch
	EndSwitch
EndFunc


;~ Select a bot: keep the current variant if it belongs to the bot, else the last variant picked, else its first variant
Func SelectBot($bot)
	If $bot < 0 Or $bot >= UBound($catalog_bot_name) Then Return
	Local $farm = $catalog_rows[$catalog_bot_first[$bot]][3]
	If MapExists($nav_last_variant, $bot) Then $farm = $nav_last_variant[$bot]
	If CatalogBotIndexOfFarm($farm_name) == $bot Then $farm = $farm_name
	SelectFarm($farm)
EndFunc


;~ Select a farm (one variant of a bot) and load its options
Func SelectFarm($farm)
	If Not MapExists($farm_map, $farm) Then Return
	Local $bot = CatalogBotIndexOfFarm($farm)
	If $farm == $farm_name And $bot == $gui_selected_bot Then Return
	$farm_name = $farm
	$gui_selected_bot = $bot
	If $bot >= 0 Then $nav_last_variant[$bot] = $farm
	LoadBotOptions($farm)
	ApplyConfigToGUI()
	HighlightBotInNavigation()
	WriteLastFarm($farm)
EndFunc


;~ Variant buttons below the bot name
Func GuiVariantHandler()
	If $gui_selected_bot < 0 Or Not ThemeIsEnabled(@GUI_CtrlId) Then Return
	For $i = 0 To $GUI_VARIANT_PILL_COUNT - 1
		If @GUI_CtrlId == $gui_variant_pills[$i] Then Return SelectFarm($catalog_rows[$catalog_bot_first[$gui_selected_bot] + $i][3])
	Next
EndFunc


;~ Highlight the selected bot in the list, unless the highlighted entry already points to it
Func HighlightBotInNavigation()
	If $gui_selected_bot < 0 Or Not MapExists($nav_bot_items, $gui_selected_bot) Then Return
	Local $treeHandle = GUICtrlGetHandle($gui_tree_nav)
	Local $currentKey = String(_GUICtrlTreeView_GetSelection($treeHandle))
	If MapExists($nav_items, $currentKey) Then
		Local $target = $nav_items[$currentKey]
		If $target == 'B:' & $gui_selected_bot Or $target == 'F:' & $farm_name Then Return
	EndIf
	$nav_rebuilding = True
	_GUICtrlTreeView_SelectItem($treeHandle, $nav_bot_items[$gui_selected_bot])
	$nav_rebuilding = False
EndFunc


;~ Name, details and variants of the selected bot
Func UpdateBotHeader()
	If $farm_name == '' Or Not MapExists($farm_map, $farm_name) Then
		GUICtrlSetData($gui_label_botname, 'Choose a bot')
		GUICtrlSetData($gui_label_botmeta, 'Pick a bot from the list on the left')
		LayoutVariantPills(-1)
		Return
	EndIf
	Local $bot = CatalogBotIndexOfFarm($farm_name)
	GUICtrlSetData($gui_label_botname, $bot >= 0 ? $catalog_bot_name[$bot] : $farm_name)
	UpdateBotMeta()
	LayoutVariantPills($bot)
EndFunc


;~ Details line below the bot name: category, variants, inventory space, where its options come from
Func UpdateBotMeta()
	If $farm_name == '' Or Not MapExists($farm_map, $farm_name) Then Return
	Local $bot = CatalogBotIndexOfFarm($farm_name)
	Local $farm = $farm_map[$farm_name]
	Local $meta = $bot >= 0 ? $catalog_bot_category[$bot] : $BOT_CATEGORY_OTHER
	If $bot >= 0 And $catalog_bot_count[$bot] > 1 Then $meta &= $GUI_SEPARATOR & $catalog_bot_count[$bot] & ' variants'
	If $farm[2] > 0 Then $meta &= $GUI_SEPARATOR & 'needs ' & $farm[2] & ' free slots'
	$meta &= $GUI_SEPARATOR & (FileExists(BotOptionsPath($farm_name)) ? 'own options' : 'default options')
	GUICtrlSetData($gui_label_botmeta, $meta)
EndFunc


;~ Place the variant buttons on up to two rows, the selected variant highlighted
Func LayoutVariantPills($bot)
	Local $count = $bot >= 0 ? $catalog_bot_count[$bot] : 0
	Local $x = $GUI_CONTENT_X, $y = 104
	; Hide every button first: a moved label leaves its old place unpainted (the main window clips its children)
	For $i = 0 To $GUI_VARIANT_PILL_COUNT - 1
		GUICtrlSetState($gui_variant_pills[$i], $GUI_HIDE)
	Next
	If $count >= 2 Then
		For $i = 0 To _Min($count, $GUI_VARIANT_PILL_COUNT) - 1
			Local $row = $catalog_bot_first[$bot] + $i
			Local $text = $catalog_rows[$row][2]
			Local $width = ThemeMeasureText($text) + 26
			If $x + $width > $GUI_CONTENT_RIGHT Then
				$x = $GUI_CONTENT_X
				$y += 24
			EndIf
			Local $selected = $catalog_rows[$row][3] == $farm_name
			GUICtrlSetPos($gui_variant_pills[$i], $x, $y, $width, 20)
			GUICtrlSetData($gui_variant_pills[$i], $text)
			ThemeSetButtonColors($gui_variant_pills[$i], $selected ? $THEME_ACCENT_BG : $THEME_BG_FIELD, $selected ? $THEME_ACCENT_TEXT : $THEME_TEXT_MUTED)
			$x += $width + 6
		Next
	EndIf
	; Repaint the two rows of buttons, then show the buttons in use
	Local $area = DllStructCreate($tagRECT)
	DllStructSetData($area, 'Left', $GUI_CONTENT_X)
	DllStructSetData($area, 'Top', 104)
	DllStructSetData($area, 'Right', $GUI_CONTENT_RIGHT)
	DllStructSetData($area, 'Bottom', 152)
	; RDW_INVALIDATE + RDW_ERASE + RDW_UPDATENOW
	_WinAPI_RedrawWindow($gui_botshub, $area, 0, BitOR(0x1, 0x4, 0x100))
	For $i = 0 To _Min($count, $GUI_VARIANT_PILL_COUNT) - 1
		If $count >= 2 Then GUICtrlSetState($gui_variant_pills[$i], $GUI_SHOW)
	Next
EndFunc
#EndRegion Bot list


#Region Per-bot options
;~ File holding the options of one farm
Func BotOptionsPath($farm)
	Return $BOT_OPTIONS_FOLDER & StringRegExpReplace($farm, '[\\/:*?"<>|]', '_') & '.json'
EndFunc


;~ Load the options of a farm, or the default configuration when it has none yet
Func LoadBotOptions($farm)
	Local $filePath = BotOptionsPath($farm)
	If Not FileExists($filePath) Then $filePath = @ScriptDir & '/conf/farm/' & $run_configuration & '.json'
	LoadOptionsFile($filePath)
EndFunc


;~ Read run, team and loot options from a file, keeping the selected farm and character
Func LoadOptionsFile($filePath)
	If Not FileExists($filePath) Then Return False
	Local $previousLootConfiguration = $loot_configuration
	Local $renderingEnabled = $rendering_enabled
	Local $configFile = FileOpen($filePath, $FO_READ + $FO_UTF8)
	Local $jsonString = FileRead($configFile)
	FileClose($configFile)
	ReadConfigFromJson($jsonString, False)
	; Rendering is switched live from the options tab, it is not a bot option
	$rendering_enabled = $renderingEnabled
	If $loot_configuration <> $previousLootConfiguration Then
		LoadDefaultLootConfiguration()
		BuildTreeViewFromCache($gui_treeview_lootoptions)
	EndIf
	Return True
EndFunc


;~ Save the current options for the selected farm
Func SaveCurrentBotOptions()
	If Not $gui_enabled Then Return
	If $farm_name == '' Or Not MapExists($farm_map, $farm_name) Then Return
	Local $configFile = FileOpen(BotOptionsPath($farm_name), $FO_OVERWRITE + $FO_CREATEPATH + $FO_UTF8)
	If $configFile == -1 Then
		Warn('Could not save the options of ' & CatalogDisplayName($farm_name))
		Return
	EndIf
	FileWrite($configFile, WriteConfigToJson())
	FileClose($configFile)
	UpdateBotMeta()
EndFunc


;~ Presets combo box: copy a preset into the bot's options, or save the bot's options as a preset
Func GuiPresetsHandler()
	Local $choice = GUICtrlRead($gui_combo_presets)
	If $choice == '' Or $choice == $GUI_PRESETS_PLACEHOLDER Then Return
	If $choice == $GUI_PRESETS_SAVE Then
		Local $defaultName = $farm_name == '' ? 'My preset' : StringRegExpReplace($farm_name, '[\\/:*?"<>|]', '_')
		Local $filePath = FileSaveDialog('Save options as a preset', @ScriptDir & '\conf\farm', 'Presets (*.json)', $FD_PROMPTOVERWRITE, $defaultName & '.json', $gui_botshub)
		If @error == 0 Then
			If StringRight($filePath, 5) <> '.json' Then $filePath &= '.json'
			SaveRunConfiguration($filePath)
		EndIf
	ElseIf LoadOptionsFile(@ScriptDir & '/conf/farm/' & $choice & '.json') Then
		ApplyConfigToGUI()
		SaveCurrentBotOptions()
		Info('Applied preset ' & $choice & ($farm_name == '' ? '' : ' to ' & CatalogDisplayName($farm_name)))
	Else
		Warn('Preset not found: ' & $choice)
	EndIf
	FillConfigurationCombo()
EndFunc


;~ Reset: forget the bot's own options, it goes back to the default configuration
Func GuiResetOptionsHandler()
	If Not ThemeIsEnabled($gui_button_resetoptions) Then Return
	If $farm_name == '' Or Not MapExists($farm_map, $farm_name) Then Return
	Local $answer = MsgBox(BitOR($MB_YESNO, $MB_ICONQUESTION), 'Reset options', _
		'Replace the options of ' & CatalogDisplayName($farm_name) & ' with the Default Farm Configuration?', 0, $gui_botshub)
	If $answer <> $IDYES Then Return
	FileDelete(BotOptionsPath($farm_name))
	LoadBotOptions($farm_name)
	ApplyConfigToGUI()
	Info('Options of ' & CatalogDisplayName($farm_name) & ' reset to the Default Farm Configuration')
EndFunc
#EndRegion Per-bot options


#Region Recent farms
;~ Save the farm being started so it is restored next session, and record it in the recent farms
Func SaveLastFarmSelection()
	WriteLastFarm($farm_name)
	Local $recentBefore = _ArrayToString(LoadRecentFarms())
	AddFarmToRecentHistory($farm_name)
	; Refresh the Recent category when it changed
	If _ArrayToString(LoadRecentFarms()) <> $recentBefore Then BuildNavigationTree()
EndFunc


;~ Remember the selected farm for next session
Func WriteLastFarm($farm)
	Local $handle = FileOpen(@ScriptDir & '/conf/last_farm.txt', $FO_OVERWRITE + $FO_CREATEPATH)
	If $handle == -1 Then Return
	FileWrite($handle, $farm)
	FileClose($handle)
EndFunc


;~ Load the recent-farms history, most recent first
Func LoadRecentFarms()
	Local $recent[0]
	Local $content = FileRead($RECENT_FARMS_PATH)
	If @error Or $content == '' Then Return $recent
	Local $lines = StringSplit($content, @CRLF, $STR_ENTIRESPLIT)
	If @error Or Not IsArray($lines) Then Return $recent
	For $i = 1 To $lines[0]
		Local $line = StringStripWS($lines[$i], $STR_STRIPLEADING + $STR_STRIPTRAILING)
		If $line <> '' Then _ArrayAdd($recent, $line)
	Next
	Return $recent
EndFunc


;~ Record a farm into the recent-farms history (dedupe, most recent first, capped)
Func AddFarmToRecentHistory($farm)
	If $farm == Null Or $farm == '' Then Return
	Local $recent[0]
	_ArrayAdd($recent, $farm)
	Local $existing = LoadRecentFarms()
	For $i = 0 To UBound($existing) - 1
		If UBound($recent) >= $RECENT_FARMS_LIMIT Then ExitLoop
		If $existing[$i] == $farm Then ContinueLoop
		_ArrayAdd($recent, $existing[$i])
	Next
	Local $handle = FileOpen($RECENT_FARMS_PATH, $FO_OVERWRITE + $FO_CREATEPATH)
	If $handle == -1 Then Return
	For $i = 0 To UBound($recent) - 1
		FileWrite($handle, $recent[$i] & @CRLF)
	Next
	FileClose($handle)
EndFunc


;~ Restore the last selected bot (called after GUI setup)
Func RestoreLastFarmSelection()
	Local $lastFarm = StringStripWS(FileRead(@ScriptDir & '/conf/last_farm.txt'), $STR_STRIPLEADING + $STR_STRIPTRAILING)
	If Not MapExists($farm_map, $lastFarm) Then $lastFarm = $farm_name
	If MapExists($farm_map, $lastFarm) Then
		SelectFarm($lastFarm)
	Else
		$farm_name = ''
		ApplyConfigToGUI()
	EndIf
EndFunc
#EndRegion Recent farms

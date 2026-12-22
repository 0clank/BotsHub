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
; Dark theme for the BotsHub GUI.
; Windows has no global dark mode switch for classic controls, so each control type is handled here:
; - windows, labels, inputs, edits and tree views take colours directly
; - checkboxes and radios are split into an unlabelled box and a separate label, because themed buttons ignore text colours
; - push buttons are flat labels, the native ones cannot be coloured without losing their style
; - combo boxes are painted dark through WM_CTLCOLOR* messages
; - group boxes are drawn with thin lines
; All colours live at the top of this file.
#CE ===========================================================================

#include-once
#include <GUIConstantsEx.au3>
#include <WindowsConstants.au3>
#include <StaticConstants.au3>
#include <ButtonConstants.au3>
#include <ComboConstants.au3>
#include <EditConstants.au3>
#include <FontConstants.au3>
#include <Math.au3>
#include <GuiComboBox.au3>
#include <GuiListView.au3>
#include <ListViewConstants.au3>
#include <WinAPIGdi.au3>
#include <WinAPISysWin.au3>
#include <WinAPITheme.au3>

#Region Colours
; All colours are RGB (0xRRGGBB)
Global Const $THEME_BG = 0x1B1D21				; header and tab pages
Global Const $THEME_BG_PANEL = 0x202227			; bot list on the left
Global Const $THEME_BG_BAR = 0x141518			; top bar and start bar
Global Const $THEME_BG_FIELD = 0x2A2D33			; inputs, combo boxes, buttons
Global Const $THEME_BG_CONSOLE = 0x111214
Global Const $THEME_BORDER = 0x33363D
Global Const $THEME_TEXT = 0xD9DCE1
Global Const $THEME_TEXT_STRONG = 0xF0F2F5
Global Const $THEME_TEXT_MUTED = 0x8A909A
Global Const $THEME_ACCENT = 0x4C8DF6
Global Const $THEME_ON_ACCENT = 0x0B1220
Global Const $THEME_ACCENT_BG = 0x24364F
Global Const $THEME_ACCENT_TEXT = 0x8FBAF5
Global Const $THEME_SUCCESS_BG = 0x22392B
Global Const $THEME_SUCCESS_TEXT = 0x8FD4A6
Global Const $THEME_WARNING_BG = 0x3D3720
Global Const $THEME_WARNING_TEXT = 0xE8D27A
Global Const $THEME_DANGER_BG = 0x42252A
Global Const $THEME_DANGER_TEXT = 0xF09AA3

Global Const $THEME_FONT = 'Segoe UI'
Global Const $THEME_FONT_SIZE = 8.5
#EndRegion Colours

Global $theme_field_brush = 0
; Checkbox/radio ID -> its text label, and the reverse
Global $theme_box_labels[]
Global $theme_label_boxes[]
; Labels (plain or flat buttons) switched off by ThemeSetEnabled: Windows draws disabled text embossed, so they are greyed instead
Global $theme_disabled[]
; Flat button ID -> its text colour, restored when it is switched back on
Global $theme_button_text[]


#Region Setup
;~ Prepare dark mode: call once before creating any window
Func ThemeInit()
	; uxtheme ordinal 135 is SetPreferredAppMode (Windows 10 1903+): 2 = always dark.
	; It makes scrollbars and combo box drop-downs follow the dark control themes. Older Windows simply ignore it.
	DllCall('uxtheme.dll', 'int', 135, 'int', 2)
	; uxtheme ordinal 136 is FlushMenuThemes
	DllCall('uxtheme.dll', 'none', 136)
	$theme_field_brush = _WinAPI_CreateSolidBrush(ThemeBGR($THEME_BG_FIELD))
	GUIRegisterMsg($WM_CTLCOLOREDIT, 'ThemeComboColorHandler')
	GUIRegisterMsg($WM_CTLCOLORLISTBOX, 'ThemeComboColorHandler')
	GUIRegisterMsg($WM_CTLCOLORSTATIC, 'ThemeComboColorHandler')
EndFunc


;~ Apply background, font and default control colours to a window, so every control created in it afterwards is dark
Func ThemeApplyWindow($window, $backgroundColor)
	GUISetBkColor($backgroundColor, $window)
	GUISetFont($THEME_FONT_SIZE, $FW_NORMAL, $GUI_FONTNORMAL, $THEME_FONT, $window)
	GUICtrlSetDefColor($THEME_TEXT, $window)
	GUICtrlSetDefBkColor($backgroundColor, $window)
EndFunc


;~ Ask Windows 10 20H1+ / 11 for a dark title bar
Func ThemeDarkTitleBar($window)
	Local $result = DllCall('dwmapi.dll', 'long', 'DwmSetWindowAttribute', 'hwnd', $window, 'dword', 20, 'int*', 1, 'dword', 4)
	; Builds before 20H1 used attribute 19
	If @error Or $result[0] <> 0 Then DllCall('dwmapi.dll', 'long', 'DwmSetWindowAttribute', 'hwnd', $window, 'dword', 19, 'int*', 1, 'dword', 4)
EndFunc


;~ Create a borderless child window used as a coloured area (top bar, bot list, tab page...). It is created hidden.
Func ThemedPanel($x, $y, $width, $height, $backgroundColor, $parent)
	Local $panel = GUICreate('', $width, $height, $x, $y, BitOR($WS_CHILD, $WS_CLIPCHILDREN, $WS_CLIPSIBLINGS), $WS_EX_CONTROLPARENT, $parent)
	ThemeApplyWindow($panel, $backgroundColor)
	Return $panel
EndFunc


;~ Convert an RGB colour to the BGR order (COLORREF) used by the Windows API
Func ThemeBGR($rgbColor)
	Return BitOR(BitShift(BitAND($rgbColor, 0xFF), -16), BitAND($rgbColor, 0xFF00), BitShift(BitAND($rgbColor, 0xFF0000), 16))
EndFunc


;~ Give a control a Windows dark theme: 'DarkMode_Explorer' (scrollbars, trees, checkboxes) or 'DarkMode_CFD' (inputs, combo boxes)
Func ThemeDarkControl($controlID, $themeName = 'DarkMode_Explorer')
	Local $handle = IsHWnd($controlID) ? $controlID : GUICtrlGetHandle($controlID)
	_WinAPI_SetWindowTheme($handle, $themeName)
EndFunc


;~ Paints combo boxes dark: their edit part and their drop-down list
Func ThemeComboColorHandler($windowHandle, $messageCode, $deviceContext, $controlHandle)
	Local $comboHandle = 0
	Switch $messageCode
		Case $WM_CTLCOLORLISTBOX
			; Only combo boxes drop-down lists exist in the GUI
			$comboHandle = $controlHandle
		Case Else
			; Edit part of a combo box (WM_CTLCOLORSTATIC is sent when the combo box is disabled)
			Local $parent = _WinAPI_GetParent($controlHandle)
			If _WinAPI_GetClassName($parent) <> 'ComboBox' Then Return $GUI_RUNDEFMSG
			$comboHandle = $parent
	EndSwitch
	If $comboHandle == 0 Then Return $GUI_RUNDEFMSG
	_WinAPI_SetTextColor($deviceContext, ThemeBGR($messageCode == $WM_CTLCOLORSTATIC ? $THEME_TEXT_MUTED : $THEME_TEXT))
	_WinAPI_SetBkColor($deviceContext, ThemeBGR($THEME_BG_FIELD))
	Return $theme_field_brush
EndFunc
#EndRegion Setup


#Region Controls
;~ Width in pixels of a text written with the GUI font
Func ThemeMeasureText($text, $fontSize = $THEME_FONT_SIZE, $fontWeight = $FW_NORMAL)
	If $text == '' Then Return 0
	Local $deviceContext = _WinAPI_GetDC(0)
	Local $font = _WinAPI_CreateFont(-Round($fontSize * 96 / 72), 0, 0, 0, $fontWeight, False, False, False, _
		$__WINAPICONSTANT_DEFAULT_CHARSET, $__WINAPICONSTANT_OUT_DEFAULT_PRECIS, $__WINAPICONSTANT_CLIP_DEFAULT_PRECIS, _
		$__WINAPICONSTANT_DEFAULT_QUALITY, 0, $THEME_FONT)
	Local $previousFont = _WinAPI_SelectObject($deviceContext, $font)
	Local $size = _WinAPI_GetTextExtentPoint32($deviceContext, $text)
	Local $width = IsDllStruct($size) ? DllStructGetData($size, 'X') : StringLen($text) * 7
	_WinAPI_SelectObject($deviceContext, $previousFont)
	_WinAPI_DeleteObject($font)
	_WinAPI_ReleaseDC(0, $deviceContext)
	Return $width
EndFunc


;~ A 1 pixel line (or any rectangle) in the border colour
Func ThemeLine($x, $y, $width, $height, $color = $THEME_BORDER)
	Local $line = GUICtrlCreateLabel('', $x, $y, $width, $height)
	GUICtrlSetBkColor($line, $color)
	GUICtrlSetState($line, $GUI_DISABLE)
	Return $line
EndFunc


;~ Group box drawn with thin lines, returns the title label
Func ThemedGroup($title, $x, $y, $width, $height)
	Local $titleWidth = ThemeMeasureText($title, $THEME_FONT_SIZE, $FW_SEMIBOLD) + 6
	Local $lineY = $y + 7
	ThemeLine($x, $lineY, 8, 1)
	Local $titleLabel = GUICtrlCreateLabel($title, $x + 10, $y, $titleWidth, 15)
	GUICtrlSetFont($titleLabel, $THEME_FONT_SIZE, $FW_SEMIBOLD, $GUI_FONTNORMAL, $THEME_FONT)
	GUICtrlSetColor($titleLabel, $THEME_TEXT_MUTED)
	ThemeLine($x + 12 + $titleWidth, $lineY, $width - 12 - $titleWidth, 1)
	ThemeLine($x, $lineY, 1, $height - 7)
	ThemeLine($x + $width - 1, $lineY, 1, $height - 7)
	ThemeLine($x, $y + $height - 1, $width, 1)
	Return $titleLabel
EndFunc


;~ Checkbox: a themed box without text and a coloured label next to it. Returns the checkbox ID.
Func ThemedCheckbox($text, $x, $y, $width = -1, $height = -1)
	#forceref $height
	Return ThemedBoxWithLabel(GUICtrlCreateCheckbox('', $x, $y, 16, 20), $text, $x, $y, $width)
EndFunc


;~ Radio button: same as checkboxes. Returns the radio ID.
Func ThemedRadio($text, $x, $y, $width = -1, $height = -1)
	#forceref $height
	Return ThemedBoxWithLabel(GUICtrlCreateRadio('', $x, $y, 16, 20), $text, $x, $y, $width)
EndFunc


;~ Attach a clickable label to a checkbox or radio
Func ThemedBoxWithLabel($box, $text, $x, $y, $width)
	ThemeDarkControl($box)
	Local $labelWidth = $width > 0 ? $width - 18 : ThemeMeasureText($text) + 8
	Local $label = GUICtrlCreateLabel($text, $x + 18, $y + 3, $labelWidth, 16)
	GUICtrlSetOnEvent($label, 'ThemeBoxLabelClicked')
	$theme_box_labels[$box] = $label
	$theme_label_boxes[$label] = $box
	Return $box
EndFunc


;~ Clicking the text of a checkbox/radio clicks the box itself, which triggers its usual event
Func ThemeBoxLabelClicked()
	If Not MapExists($theme_label_boxes, @GUI_CtrlId) Then Return
	Local $box = $theme_label_boxes[@GUI_CtrlId]
	If Not ThemeIsEnabled($box) Then Return
	GUICtrlSendMsg($box, $BM_CLICK, 0, 0)
EndFunc


;~ Combo box painted dark
Func ThemedCombo($text, $x, $y, $width = -1, $height = -1, $style = -1, $exStyle = -1)
	Local $combo = GUICtrlCreateCombo($text, $x, $y, $width, $height, $style, $exStyle)
	ThemeDarkControl($combo, 'DarkMode_CFD')
	Local $info
	If _GUICtrlComboBox_GetComboBoxInfo($combo, $info) Then _WinAPI_SetWindowTheme(DllStructGetData($info, 'hList'), 'DarkMode_Explorer')
	Return $combo
EndFunc


;~ Single line input
Func ThemedInput($text, $x, $y, $width = -1, $height = -1, $style = -1, $exStyle = -1)
	Local $input = GUICtrlCreateInput($text, $x, $y, $width, $height, $style, $exStyle)
	GUICtrlSetBkColor($input, $THEME_BG_FIELD)
	GUICtrlSetColor($input, $THEME_TEXT)
	ThemeDarkControl($input, 'DarkMode_CFD')
	Return $input
EndFunc


;~ Multi-line edit
Func ThemedEdit($text, $x, $y, $width = -1, $height = -1, $style = -1, $exStyle = -1)
	Local $edit = GUICtrlCreateEdit($text, $x, $y, $width, $height, $style, $exStyle)
	GUICtrlSetBkColor($edit, $THEME_BG_FIELD)
	GUICtrlSetColor($edit, $THEME_TEXT)
	ThemeDarkControl($edit)
	Return $edit
EndFunc


;~ Tree view
Func ThemedTreeView($x, $y, $width, $height, $style = -1, $exStyle = -1, $backgroundColor = $THEME_BG_FIELD)
	Local $tree = GUICtrlCreateTreeView($x, $y, $width, $height, $style, $exStyle)
	GUICtrlSetBkColor($tree, $backgroundColor)
	GUICtrlSetColor($tree, $THEME_TEXT)
	ThemeDarkControl($tree)
	Return $tree
EndFunc


;~ List with columns, without header
Func ThemedListView($columns, $x, $y, $width, $height)
	Local $list = GUICtrlCreateListView($columns, $x, $y, $width, $height, _
		BitOR($LVS_REPORT, $LVS_SINGLESEL, $LVS_NOCOLUMNHEADER, $LVS_NOSORTHEADER), 0)
	_GUICtrlListView_SetExtendedListViewStyle($list, $LVS_EX_FULLROWSELECT)
	GUICtrlSetBkColor($list, $THEME_BG_FIELD)
	GUICtrlSetColor($list, $THEME_TEXT)
	ThemeDarkControl($list)
	Return $list
EndFunc


;~ Flat button made of a clickable label. $style can be used to drop vertical centering for multi-line text.
Func FlatButton($text, $x, $y, $width, $height, $style = -1)
	If $style == -1 Then $style = BitOR($SS_CENTER, $SS_CENTERIMAGE)
	Local $button = GUICtrlCreateLabel($text, $x, $y, $width, $height, $style)
	ThemeSetButtonColors($button, $THEME_BG_FIELD, $THEME_TEXT)
	; 0 is the hand cursor
	GUICtrlSetCursor($button, 0)
	Return $button
EndFunc


;~ Change flat button colours
Func ThemeSetButtonColors($button, $backgroundColor, $textColor)
	$theme_button_text[$button] = $textColor
	GUICtrlSetBkColor($button, $backgroundColor)
	ThemeSetTextColor($button, MapExists($theme_disabled, $button) ? $THEME_TEXT_MUTED : $textColor)
EndFunc


;~ Change a control's text colour and repaint it: labels in the child windows are not repainted on their own after a colour change
Func ThemeSetTextColor($controlID, $color)
	GUICtrlSetColor($controlID, $color)
	; RDW_INVALIDATE + RDW_ERASE + RDW_UPDATENOW
	_WinAPI_RedrawWindow(GUICtrlGetHandle($controlID), 0, 0, BitOR(0x1, 0x4, 0x100))
EndFunc


;~ Enable or disable a control, together with the label of a checkbox/radio
Func ThemeSetEnabled($controlID, $enabled)
	ThemeSetControlEnabled($controlID, $enabled)
	If MapExists($theme_box_labels, $controlID) Then ThemeSetControlEnabled($theme_box_labels[$controlID], $enabled)
EndFunc


;~ Labels stay enabled for Windows and are only greyed: click handlers check ThemeIsEnabled
Func ThemeSetControlEnabled($controlID, $enabled)
	If _WinAPI_GetClassName(GUICtrlGetHandle($controlID)) <> 'Static' Then
		GUICtrlSetState($controlID, $enabled ? $GUI_ENABLE : $GUI_DISABLE)
		Return
	EndIf
	If $enabled Then
		MapRemove($theme_disabled, $controlID)
		ThemeSetTextColor($controlID, MapExists($theme_button_text, $controlID) ? $theme_button_text[$controlID] : $THEME_TEXT)
	Else
		$theme_disabled[$controlID] = True
		ThemeSetTextColor($controlID, $THEME_TEXT_MUTED)
	EndIf
EndFunc


;~ False for a control switched off with ThemeSetEnabled (or disabled natively)
Func ThemeIsEnabled($controlID)
	If MapExists($theme_disabled, $controlID) Then Return False
	Return BitAND(GUICtrlGetState($controlID), $GUI_DISABLE) == 0
EndFunc


;~ Tooltip on a control, and on the label of a checkbox/radio
Func ThemedTip($controlID, $tip)
	GUICtrlSetTip($controlID, $tip)
	If MapExists($theme_box_labels, $controlID) Then GUICtrlSetTip($theme_box_labels[$controlID], $tip)
EndFunc
#EndRegion Controls


#Region Progress bar
; Filled part and remaining part sit side by side (overlapping controls repaint badly), [x, y, width, height]
Global $theme_progress_fill = 0, $theme_progress_rest = 0, $theme_progress_geometry[4]

;~ Create the flat progress bar
Func ThemeProgressCreate($x, $y, $width, $height)
	$theme_progress_geometry[0] = $x
	$theme_progress_geometry[1] = $y
	$theme_progress_geometry[2] = $width
	$theme_progress_geometry[3] = $height
	$theme_progress_fill = ThemeLine($x, $y, 1, $height, $THEME_ACCENT)
	$theme_progress_rest = ThemeLine($x, $y, $width, $height, $THEME_BG_FIELD)
	ThemeProgressSet(0)
EndFunc


;~ Set the progress bar to a percentage
Func ThemeProgressSet($percent)
	If $theme_progress_fill == 0 Then Return
	$percent = _Max(0, _Min(100, $percent))
	Local $x = $theme_progress_geometry[0], $y = $theme_progress_geometry[1]
	Local $width = $theme_progress_geometry[2], $height = $theme_progress_geometry[3]
	Local $filled = Round($width * $percent / 100)
	If $filled <= 0 Then
		GUICtrlSetState($theme_progress_fill, $GUI_HIDE)
	Else
		GUICtrlSetPos($theme_progress_fill, $x, $y, $filled, $height)
		GUICtrlSetState($theme_progress_fill, $GUI_SHOW)
	EndIf
	If $filled >= $width Then
		GUICtrlSetState($theme_progress_rest, $GUI_HIDE)
	Else
		GUICtrlSetPos($theme_progress_rest, $x + $filled, $y, $width - $filled, $height)
		GUICtrlSetState($theme_progress_rest, $GUI_SHOW)
	EndIf
EndFunc
#EndRegion Progress bar

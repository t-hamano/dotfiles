::ddde::
{
    A_Clipboard := "
(
Lorem ipsum dolor sit amet, consectetur adipiscing elit, sed do eiusmod tempor incididunt ut labore et dolore magna aliqua. Ut enim ad minim veniam, quis nostrud exercitation ullamco laboris nisi ut aliquip ex ea commodo consequat. Duis aute irure dolor in reprehenderit in voluptate velit esse cillum dolore eu fugiat nulla pariatur. Excepteur sint occaecat cupidatat non proident, sunt in culpa qui officia deserunt mollit anim id est laborum.
)"
    Send "^v"
}

::dddj::
{
    A_Clipboard := "
(
これはダミーテキストです。これはダミーテキストです。これはダミーテキストです。レイアウトやフォント、段落のバランスを確認するために使用します。実際の文章の代わりとして配置し、見た目の検証を行う用途に適しています。
)"
    Send "^v"
}

; ============================================================
; IME入力モード表示（キャレット付近）
; ============================================================
#Requires AutoHotkey v2.0
#SingleInstance Force

CoordMode("Caret", "Screen")

IME_OFFSET_X := 2
IME_OFFSET_Y := 2
IME_COLORS := Map("あ", "808080", "カ", "C07000", "Ａ", "2060C0", "A", "202020")

imeGui := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x20")  ; E0x20 = クリック透過
imeGui.MarginX := 0, imeGui.MarginY := 0
imeGui.SetFont("s9 bold cWhite", "Yu Gothic UI")
imeLabel := imeGui.AddText("w18 h18 Center 0x200", "A")

SetTimer(ImeUpdate, 100)

ImeUpdate() {
    static lastMode := "", lastX := "", lastY := ""
    hwnd := ImeGetFocusHwnd()
    if !hwnd {
        imeGui.Hide(), lastX := ""
        return
    }
    mode := ImeGetMode(hwnd)
    if (mode != lastMode) {
        imeLabel.Value := mode
        imeGui.BackColor := IME_COLORS[mode]
        lastMode := mode
    }
    if !ImeGetCaret(hwnd, &x, &y, &h) {  ; キャレットが取れないときは非表示
        imeGui.Hide(), lastX := ""
        return
    }
    x += IME_OFFSET_X, y += h + IME_OFFSET_Y
    if (x != lastX || y != lastY) {
        imeGui.Show("x" x " y" y " NoActivate AutoSize")
        lastX := x, lastY := y
        ImeRoundCorners()
    }
}

; 角丸（Windows 11 のDWMで描画。アンチエイリアスあり）
ImeRoundCorners() {
    static done := false
    if done
        return
    pref := 3  ; DWMWCP_ROUNDSMALL（大きく丸めるなら 2 = DWMWCP_ROUND）
    DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", imeGui.Hwnd, "UInt", 33  ; DWMWA_WINDOW_CORNER_PREFERENCE
        , "Int*", pref, "UInt", 4)
    done := true
}

ImeGetFocusHwnd() {
    size := 8 + 6 * A_PtrSize + 16
    gti := Buffer(size, 0)
    NumPut("UInt", size, gti, 0)
    if !DllCall("GetGUIThreadInfo", "UInt", 0, "Ptr", gti)
        return 0
    focus := NumGet(gti, 8 + A_PtrSize, "Ptr")
    return focus ? focus : NumGet(gti, 8, "Ptr")
}

; "あ"=ひらがな "カ"=カタカナ "Ａ"=全角英数 "A"=IMEオフ/半角英数
ImeGetMode(hwnd) {
    imeWnd := DllCall("imm32\ImmGetDefaultIMEWnd", "Ptr", hwnd, "Ptr")
    if !imeWnd
        return "A"
    prev := DetectHiddenWindows(true)
    try {
        open := SendMessage(0x283, 0x5, 0, , "ahk_id " imeWnd)
        conv := SendMessage(0x283, 0x1, 0, , "ahk_id " imeWnd)
    } catch {
        DetectHiddenWindows(prev)
        return "A"
    }
    DetectHiddenWindows(prev)
    if !open
        return "A"
    if (conv & 0x1)
        return (conv & 0x2) ? "カ" : "あ"
    return (conv & 0x8) ? "Ａ" : "A"
}

; キャレット位置取得: 1)システムキャレット 2)UI Automation
ImeGetCaret(hwnd, &x, &y, &h) {
    h := 20
    if CaretGetPos(&x, &y)
        return true
    return ImeUiaCaret(&x, &y, &h)  ; MSAAはクラッシュするため不使用
}

ImeGuid(str) {
    buf := Buffer(16)
    DllCall("ole32\CLSIDFromString", "WStr", str, "Ptr", buf)
    return buf
}

ImeUiaCaret(&x, &y, &h) {
    static uia := 0
    static IID_TP2 := ImeGuid("{506A921A-FCC9-409F-B23B-37EB74106872}")
    static IID_TP := ImeGuid("{32EBA289-3583-42C9-9C59-3B6D9A1E9B6A}")
    if !uia {
        try uia := ComObject("{FF48DBA4-60EF-4201-AA87-54103EEF594E}", "{30CBE57D-D9D0-452A-AB13-7AC5AC4825EE}")
        catch
            return false
    }
    el := tp := range := arr := 0, ok := false
    try {
        ComCall(8, uia, "Ptr*", &el)  ; GetFocusedElement
        if el && ImeUiaEditable(el) {  ; 入力欄以外(本文の選択など)は除外
            try ComCall(14, el, "Int", 10024, "Ptr", IID_TP2, "Ptr*", &tp)  ; TextPattern2
            if tp {
                active := 0
                ComCall(10, tp, "Int*", &active, "Ptr*", &range)  ; GetCaretRange
                if !active && range  ; キャレット非アクティブ
                    ObjRelease(range), range := 0
            } else {
                try ComCall(14, el, "Int", 10014, "Ptr", IID_TP, "Ptr*", &tp)  ; TextPattern
                if tp {
                    ComCall(5, tp, "Ptr*", &arr)  ; GetSelection
                    len := 0
                    if arr
                        ComCall(3, arr, "Int*", &len)
                    if len
                        ComCall(4, arr, "Int", 0, "Ptr*", &range)
                }
            }
            if range
                ok := ImeRangeRect(range, &x, &y, &h)
        }
    }
    for p in [range, arr, tp, el]
        if p
            ObjRelease(p)
    return ok
}

ImeRangeRect(range, &x, &y, &h) {
    psa := 0
    ComCall(10, range, "Ptr*", &psa)  ; GetBoundingRectangles
    r := ComValue(0x2005, psa, 1)     ; VT_ARRAY|VT_R8
    if (r.MaxIndex() < 3) {           ; 空範囲は矩形が返らないので1文字に広げる
        ComCall(6, range, "Int", 0)   ; ExpandToEnclosingUnit(TextUnit_Character)
        ComCall(10, range, "Ptr*", &psa)
        r := ComValue(0x2005, psa, 1)
        if (r.MaxIndex() < 3)
            return false
    }
    x := Round(r[0]), y := Round(r[1]), h := Round(r[3])
    return true
}

; 編集可能か: ValueIsReadOnly が取れればそれで判定、取れなければ ControlType=Edit
ImeUiaEditable(el) {
    ro := ImeUiaProp(el, 30046)  ; UIA_ValueIsReadOnlyPropertyId
    if (ro != "")
        return !ro
    return ImeUiaProp(el, 30003) = 50004  ; UIA_ControlTypePropertyId = Edit
}

ImeUiaProp(el, id) {
    v := Buffer(24, 0)
    try ComCall(10, el, "Int", id, "Ptr", v)  ; GetCurrentPropertyValue
    catch
        return ""
    switch NumGet(v, 0, "UShort") {
        case 11: return NumGet(v, 8, "Short") != 0  ; VT_BOOL
        case 3:  return NumGet(v, 8, "Int")         ; VT_I4
    }
    return ""
}
import AppKit

var failures = 0
func check(_ condition: Bool, _ message: String) {
    if !condition { print("FAIL:", message); failures += 1 }
}

func rect(_ x: Double, _ y: Double, w: Double = 1920, h: Double = 1080) -> NSRect {
    NSRect(x: x, y: y, width: w, height: h)
}

// layoutPositions
check(layoutPositions([rect(0, 0)]) == [""], "lone screen keeps no name")
check(layoutPositions([rect(0, 0), rect(1920, 0)]) == ["Left", "Right"], "two side-by-side: Left/Right")
check(layoutPositions([rect(0, 0), rect(0, 1080)]) == ["Bottom", "Top"], "two stacked: Bottom/Top")
check(layoutPositions([rect(0, 0), rect(1920, 0), rect(3840, 0)]) == ["Left", "Center", "Right"], "three side-by-side: Left/Center/Right")

// DeskMode
check(DeskMode.miniLeft.isSplit && DeskMode.miniRight.isSplit, "split modes are split")
check(!DeskMode.soloMini.isSplit && !DeskMode.soloWork.isSplit, "solo modes are not split")
check(DeskMode.miniLeft.inputs == [DisplayInput.macMini, DisplayInput.workMac], "miniLeft assigns mini left, work right")
check(DeskMode.miniRight.inputs == [DisplayInput.workMac, DisplayInput.macMini], "miniRight assigns work left, mini right")
check(DeskMode.soloMini.inputs == [DisplayInput.macMini, DisplayInput.macMini], "soloMini assigns mini to both")

// parseList
let list = """
[0]:
 - Product name: DELL P3225QE
 - Serial: 12345 ABCDEF
 - AN Serial: AN-1
[1]:
 - Product name: DELL P3225QE
 - Serial: 67890 123ABC
 - AN Serial: AN-2
[2]:
 - Product name: Dell U2720Q
 - Serial: 11111 FFFFFF
 - AN Serial: AN-3
"""
let parsed = DisplayInput.parseList(list)
check(parsed[12345] == ["AN-1"], "parsed first Dell serial")
check(parsed[67890] == ["AN-2"], "parsed second Dell serial")
check(parsed[11111] == nil, "non-Dell screens are skipped")

// Empty/garbage input
check(DisplayInput.parseList("").isEmpty, "empty list parses to empty")

if failures > 0 {
    print("\(failures) check(s) failed")
    exit(1)
}
print("All checks passed")

import Foundation

@main
struct TimeTest {
    static func main() {
        precondition(parseTimes("15m, 1h, 1h 30m") == [900, 3600, 5400])
        precondition(parseTimes("45, 1.5h,2H") == [2700, 5400, 7200])
        precondition(parseTimes("1h, 60m, soon, , 0m, 999h") == [3600])
        precondition(shortTime(8100) == "2h 15m" && shortTime(7200) == "2h" && shortTime(2700) == "45m" && shortTime(30) == "30s")
        precondition(shortTime(3599) == "1h" && exactTime(8049) == "2:14:09" && exactTime(849) == "14:09")
        let times = parseTimes("15m, 30m, 1h, 2h, 3h, 4h, 8h")
        for time in times + [300, 2700, 8100, 18000, .infinity] { precondition(Pour.time(Pour.level(time, times: times), times: times) == time) }
        precondition(Pour.level(7200, times: times) == 0.5 && Pour.level(90000, times: times) == 0.875 && Pour.level(0, times: times) == 0)
        precondition(Pour.time(-1, times: times) == 300 && Pour.time(0.88, times: times) == 28800 && Pour.time(2, times: times) == .infinity)
        precondition(Pour.time(0, times: [60]) == 60 && Pour.time(0.5, times: [60]) == 60)
        precondition(Command("") == .status && Command("on") == .start(nil) && Command("OFF") == .off)
        precondition(Command("2h") == .start(7200) && Command("1h 30m") == .start(5400) && Command("45") == .start(2700))
        precondition(Command("1h, 2h") == nil && Command("soon") == nil && Command("999h") == nil && Command("0") == nil)
        print("Reading, writing and pouring times passed.")
    }
}

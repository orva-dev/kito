import Foundation
@main enum KitoVoiceCheck {
    static func main() {
        for phrase in ["открой Safari","Где Кито, открой","Китов много","Китобой","Hey Kitten"] {
            precondition(KitoUtterance.addressed(phrase) == nil)
        }
        for phrase in ["Эй, Кито! Open Finder","Кита, Open Finder","Hey Kito, Open Finder","Кито Open Finder"] {
            precondition(KitoUtterance.addressed(phrase) == "Open Finder")
        }
        precondition(KitoUtterance.addressed("Кито!") == "")
        print("Wake word checks PASS")
        let stop = ["Стой, не туда", "Кито, стоп.", "Нет, не туда", "Отмена", "Подожди", "Нет, стой, я имел в виду другое окно", "STOP!", "Hey Kito, cancel", "No, wrong window", "Кито, пожалуйста, остановись"]
        let ordinary = ["Поставь слово стоп в кавычки", "Открой калькулятор и посчитай 157 умножить на 38", "Продолжай", "Вернись назад", "Открой Safari", "", "Stopwatch", "Say cancel"]
        for word in stop { precondition(KitoUtterance.interrupts(word), word) }
        for word in ordinary { precondition(!KitoUtterance.interrupts(word), word) }
        print("Passed", stop.count + ordinary.count, "utterance classification cases.")
    }
}

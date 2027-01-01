import SwiftUI
import Darwin

struct Diagnostics:View {
    @ObservedObject var s:Session
    @ObservedObject var voice:Voice
    @Stored var sample = ""
    @Stored var error = ""
    func reading()->String {
        var info = mach_task_basic_info()
        var size = mach_msg_type_number_t(MemoryLayout.size(ofValue:info)/4)
        let result = withUnsafeMutablePointer(to:&info){ptr in ptr.withMemoryRebound(to:integer_t.self,capacity:Int(size)){task_info(mach_task_self_,task_flavor_t(MACH_TASK_BASIC_INFO),$0,&size)} }
        var usage = rusage()
        getrusage(RUSAGE_SELF,&usage)
        func seconds(_ t:timeval)->Double {Double(t.tv_sec)+Double(t.tv_usec)/1e6}
        func ms(_ n:Double?)->String {n.map{String(format:"%.0f ms",$0)} ?? "—"}
        let ram = result == KERN_SUCCESS ? "\(info.resident_size/1048576) MiB" : "—"
        return """
        RAM   \(ram)
        CPU   \(String(format:"%.2f s",seconds(usage.ru_utime)+seconds(usage.ru_stime)))
        Thermal   \(ProcessInfo.processInfo.thermalState.rawValue)
        API   \(ms(s.latency))
        STT   \(ms(voice.latencyMS))
        AX   \(ms(s.engine.actionMS))
        Capture   \(s.engine.captureCount) · \(s.engine.captureHz) Hz
        Duplicates   \(s.engine.duplicateFrames)
        \(tr("Задача","Task"))   \(ms(s.elapsed))
        """
    }
    var body:some View {
        Text(sample).font(.system(.body,design:.monospaced)).onAppear{sample = reading()}
        HStack {
            Button(tr("Обновить","Refresh")){sample = reading()}
            Button(tr("Экспорт…","Export…")){
                let panel = NSSavePanel()
                panel.nameFieldStringValue = "Kito-diagnostics.txt"
                if panel.runModal() == .OK, let url = panel.url {
                    do {try reading().write(to:url,atomically:true,encoding:.utf8)} catch {self.error = error.localizedDescription}
                }
            }
        }
        if !error.isEmpty {Text(error)}
    }
}

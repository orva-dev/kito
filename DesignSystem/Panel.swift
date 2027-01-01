import SwiftUI
struct TapStyle:ButtonStyle {
    @Environment(\.accessibilityReduceMotion) var still
    func makeBody(configuration:Configuration)->some View {
        configuration.label.frame(width:40,height:40).contentShape(Rectangle())
            .scaleEffect(configuration.isPressed && !still ? 0.96 : 1)
            .opacity(configuration.isPressed ? 0.6:1)
            .animation(still ? nil : MotionTokens.press,value:configuration.isPressed)
    }
}
struct Bar:View {
    @ObservedObject var s:Session
    @ObservedObject var voice:Voice
    @Stored var hover = false
    @FocusState var focused:Bool
    @AppStorage("noMotion") var noMotion = false
    @AppStorage("noMascot") var noMascot = false
    @AppStorage("opacity") var opacity = 0.94
    @AppStorage("english") var english = false
    @Environment(\.accessibilityReduceMotion) var reduced
    @Environment(\.accessibilityReduceTransparency) var solid
    @Environment(\.colorScheme) var scheme
    var motion:Bool { !reduced && !noMotion }
    var busy:Bool { [.thinking,.executing,.planning,.observing,.transcribing].contains(s.phase) }
    func control(_ name:String,_ title:String,_ action:@escaping ()->Void)->some View {
        Button(action:action){Image(systemName:name).font(.system(size:15,weight:.medium))}
            .buttonStyle(TapStyle()).help(title).accessibilityLabel(title)
    }
    var body:some View {
        let shape = RoundedRectangle(cornerRadius: MotionTokens.radius,style:.continuous)
        VStack(spacing:0) {
            HStack(spacing:0) {
                Button(action:s.openSettings) {
                    if noMascot || hover && !s.expanded { Image(systemName:"gearshape") }
                    else { Manta(phase:voice.speaking ? .speaking:s.phase,energy:voice.level,ink:scheme == .dark ? .white:.primary,animated:motion).frame(width:31,height:31) }
                }.buttonStyle(TapStyle()).help(tr("Настройки","Settings")).accessibilityLabel(tr("Настройки","Settings"))
                if s.expanded {
                    if s.phase == .confirming {
                        Text(tr("Подтвердить действие?","Allow this action?")).font(.system(size:15,weight:.medium)).padding(.leading,8).frame(maxWidth:.infinity,alignment:.leading)
                    } else {
                    TextField(voice.partial.isEmpty ? tr("Что сделать?","What should I do?") : voice.partial,text:$s.draft)
                        .textFieldStyle(.plain).font(.system(size:15)).padding(.horizontal,8)
                        .focused($focused).onSubmit {focused = false; s.submit(s.draft)}
                        .onExitCommand {s.cancel(all:true)}
                        .transition(.opacity)
                    }
                } else {
                    control("keyboard",tr("Ввести текст","Type")){s.setExpanded(true,focus:true)}
                }
                if voice.active {
                    HStack(spacing:2) {
                        ForEach(0..<5) { i in
                            Capsule().fill(Color.accentColor).frame(width:2,height:3+min(1,voice.level)*Double(18-abs(2-i)*5))
                        }
                    }.frame(width:18).animation(motion ? MotionTokens.press:nil,value:voice.level)
                } else { Spacer(minLength:0) }
                if busy || voice.speaking || s.phase == .confirming {
                    control("stop.fill",tr("Остановить","Stop")){s.cancel(all:true)}.foregroundStyle(Color.red)
                } else if !s.draft.isEmpty && s.expanded {
                    control("arrow.up.circle.fill",tr("Отправить","Submit")){focused = false; s.submit(s.draft)}.foregroundStyle(Color.accentColor)
                }
                control(voice.starting ? "stop.circle":voice.active ? "mic.fill":"mic",voice.active || voice.starting ? tr("Выключить микрофон","Mute"):tr("Слушать","Listen")){s.microphone()}
                    .foregroundStyle(voice.active ? Color.accentColor : Color.primary)
                if s.phase != .confirming && (s.expanded || !(busy || voice.speaking || s.phase == .confirming)) {
                    control(!s.expanded ? "xmark":"chevron.up",!s.expanded ? tr("Скрыть","Hide"):tr("Свернуть","Collapse")){
                        if !s.expanded {s.minimize()} else {s.setExpanded(false)}
                    }.foregroundStyle(.secondary)
                }
            }.padding(.horizontal,s.expanded ? 8:2)
                .frame(height:s.expanded ? MotionTokens.expanded:MotionTokens.height)
            if s.expanded && (!s.message.isEmpty || busy) {
                Divider().padding(.horizontal,18)
                HStack(alignment:.top,spacing:10) {
                    Image(systemName:busy ? "ellipsis":s.phase == .completed ? "checkmark.circle":s.phase == .confirming ? "hand.raised":"info.circle")
                        .symbolEffect(.pulse,isActive:busy && motion).foregroundStyle(Color.accentColor)
                    ScrollView {
                        Text(s.message.isEmpty ? tr("Думаю…","Thinking…"):s.message)
                            .frame(maxWidth:.infinity,alignment:.leading).textSelection(.enabled)
                    }.frame(height:s.phase == .confirming || s.message.count > 100 ? 96:38)
                    if !busy && s.phase != .confirming {
                        Button {s.report("",voice.active ? .listening:.idle)} label:{Image(systemName:"xmark.circle.fill")}.buttonStyle(.plain).foregroundStyle(.secondary)
                    }
                }.font(.system(size:13)).padding(.horizontal,19).padding(.vertical,12)
                if s.phase == .confirming {
                    HStack {
                        Button(tr("Отмена","Cancel")){s.answer(false)}
                        Button(tr("Разрешить один раз","Allow once")){s.answer(true)}.buttonStyle(.borderedProminent)
                    }.padding(.bottom,14)
                }
            }
        }
        .frame(width:s.expanded ? MotionTokens.wide:MotionTokens.compact)
        .background {shape.fill(.regularMaterial); shape.fill(Color(nsColor:.windowBackgroundColor).opacity(solid ? 1 : opacity))}
        .overlay(shape.stroke(.primary.opacity(hover ? 0.19:0.09),lineWidth:1))
        .clipShape(shape).shadow(color:.black.opacity(0.11),radius:7,y:3)
        .onHover { value in withAnimation(motion ? MotionTokens.hover:nil){hover = value} }
        .onChange(of:s.focusRequest){focused = true}
        .onChange(of:s.expanded){if !s.expanded {focused = false}}
        .animation(motion ? (s.expanded ? MotionTokens.expand:MotionTokens.shrink):nil,value:s.expanded)
        .scaleEffect(s.visible || !motion ? 1:0.92,anchor:.top)
        .offset(y:s.visible || !motion ? 0:-8)
        .opacity(s.visible ? 1:0)
        .animation(motion ? (s.visible ? MotionTokens.appear:MotionTokens.dismiss):nil,value:s.visible)
        .padding(14).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.top)
    }
}

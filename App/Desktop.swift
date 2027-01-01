import SwiftUI
import Carbon
import Combine
final class Floating: NSPanel {
    override var canBecomeKey:Bool {true}
    override var canBecomeMain:Bool {false}
    override func performKeyEquivalent(with event:NSEvent) -> Bool {
        if event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command,
           let editor = firstResponder as? NSTextView {
            switch event.charactersIgnoringModifiers {
            case "v": editor.pasteAsPlainText(nil); return true
            case "a": editor.selectAll(nil); return true
            case "c": editor.copy(nil); return true
            case "x": editor.cut(nil); return true
            case "z": editor.undoManager?.undo(); return true
            default: break
            }
        }
        return super.performKeyEquivalent(with:event)
    }
}
@MainActor final class Desktop:NSObject,NSApplicationDelegate,NSWindowDelegate {
    let s = Session()
    var panel:Floating!
    var settings:NSWindow?
    var item:NSStatusItem!
    var key:EventHotKeyRef?
    var monitors:[Any] = []
    var escape: TimeInterval = -2
    var hiding:Task<Void,Never>?
    var resizing:Task<Void,Never>?
    var moving = false
    var micState:AnyCancellable?
    func applicationDidFinishLaunching(_ notification:Notification) {
        prefs.register(defaults:["opacity":0.94,"continuous":true,"actionSpeed":1.0,"sensitivity":0.5,"rate":0.5])
        let menu = NSMenu()
        let application = NSMenu()
        application.addItem(withTitle:tr("Выйти из Kito","Quit Kito"), action:#selector(quit),keyEquivalent:"q").target = self
        menu.addItem(withTitle:"",action:nil,keyEquivalent:"").submenu = application
        let edit = NSMenu(title:tr("Правка","Edit"))
        for (label,selector,key) in [(tr("Вырезать","Cut"),#selector(NSText.cut(_:)),"x"),(tr("Копировать","Copy"),#selector(NSText.copy(_:)),"c"),(tr("Вставить","Paste"),#selector(NSText.paste(_:)),"v"),(tr("Выделить всё","Select All"),#selector(NSText.selectAll(_:)),"a")] {
            edit.addItem(withTitle:label,action:selector,keyEquivalent:key)
        }
        menu.addItem(withTitle:"",action:nil,keyEquivalent:"").submenu = edit
        NSApp.mainMenu = menu
        panel = Floating(contentRect:.zero,styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces,.fullScreenAuxiliary,.ignoresCycle]
        panel.isMovableByWindowBackground = true
        panel.delegate = self
        let root = NSHostingView(rootView:Bar(s:s,voice:s.voice))
        root.sizingOptions = []
        panel.contentView = root
        s.reveal = { [weak self] in self?.show() }
        s.sleepPanel = { [weak self] in self?.hide() }
        s.minimize = { [weak self] in self?.hide() }
        s.openSettings = { [weak self] in self?.configure() }
        s.resize = { [weak self] in self?.updateFrame() }
        s.shortcutChanged = { [weak self] in self?.bind() }
        item = NSStatusBar.system.statusItem(withLength:NSStatusItem.squareLength)
        let icon = Bundle.main.image(forResource:"Menu") ?? NSImage(systemSymbolName:"paperplane",accessibilityDescription:"Kito")
        icon?.isTemplate = true
        icon?.size = NSSize(width:22,height:22)
        item.button?.image = icon
        micState = s.voice.$active.combineLatest(s.voice.$starting).sink { [weak self] on, starting in
            guard let self else {return}
            item.button?.image = on || starting ? NSImage(systemSymbolName:"mic.fill",accessibilityDescription:tr("Микрофон включён","Microphone on")) : icon
            item.button?.title = on || starting ? " Kito" : ""
            item.button?.toolTip = on || starting ? tr("Кито слушает · нажми для остановки","Listening · click to stop") : "Kito"
            item.length = on || starting ? NSStatusItem.variableLength : NSStatusItem.squareLength
            DispatchQueue.main.async {self.rebuildMenu()}
        }
        NSWorkspace.shared.notificationCenter.addObserver(self,selector:#selector(emergency),name:NSWorkspace.sessionDidResignActiveNotification,object:nil)
        NSWorkspace.shared.notificationCenter.addObserver(self,selector:#selector(emergency),name:NSWorkspace.screensDidSleepNotification,object:nil)
        rebuildMenu()
        setUpInput()
        if prefs.bool(forKey:"ready") {show()} else {configure()}
    }
    func rebuildMenu() {
        let m = NSMenu()
        if prefs.bool(forKey:"wakeOnly") {
            let title = s.voice.active || s.voice.starting ? tr("Выключить микрофон","Mute microphone") : tr("Слушать «Кито»","Listen for Kito")
            m.addItem(withTitle:title,action:#selector(listen),keyEquivalent:"").target = self
        }
        for (name,act) in [(tr("Показать или скрыть","Toggle Kito"),#selector(toggle)),(tr("Остановить всё","Stop everything"),#selector(emergency)),(tr("Настройки…","Settings…"),#selector(configure)),(tr("Выйти","Quit"),#selector(quit))] {
            m.addItem(withTitle:name,action:act,keyEquivalent:"").target = self
        }
        item.menu = m
    }
    func applicationDidChangeScreenParameters(_ notification: Notification) {updateFrame()}
    func updateFrame(at screen:NSScreen? = nil) {
        guard let panel, let display = screen ?? panel.screen ?? NSScreen.main else {return}
        let bounds = display.visibleFrame
        let extra:CGFloat = s.expanded && (!s.message.isEmpty || [.thinking,.planning,.executing,.confirming].contains(s.phase)) ? (s.phase == .confirming ? 170 : s.message.count > 100 ? 122:64) : 0
        let w = (s.expanded ? MotionTokens.wide : MotionTokens.compact)+28
        let h = (s.expanded ? MotionTokens.expanded:MotionTokens.height)+28+extra
        let pos = prefs.integer(forKey:"position")
        let x = pos == 1 ? bounds.minX : pos == 2 ? bounds.maxX-w : bounds.midX-w/2
        let top = min(bounds.maxY,display.frame.maxY-display.safeAreaInsets.top)
        let frame = CGRect(x:x,y:top-h,width:w,height:h).integral
        resizing?.cancel()
        if panel.isVisible && frame.width < panel.frame.width && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion && !prefs.bool(forKey:"noMotion") {
            resizing = Task {
                try? await Task.sleep(for:.milliseconds(275))
                if !Task.isCancelled {panel.setFrame(frame,display:true)}
            }
        } else {panel.setFrame(frame,display:true)}
    }
    func windowWillMove(_ notification: Notification) {moving = true}
    func windowDidMove(_ notification:Notification) {
        guard moving, NSEvent.pressedMouseButtons == 0 else {return}
        snap()
    }
    func snap(){
        guard moving,let d = panel.screen else {return}
        moving = false
        let k = (panel.frame.midX-d.frame.minX)/d.frame.width
        prefs.set(k < 0.3 ? 1:k > 0.7 ? 2:0,forKey:"position")
        updateFrame(at:d)
    }
    @objc func toggle(){if panel.isVisible && s.visible {hide()} else {show()}}
    func show(){
        if settings?.isVisible == true {settings?.makeKeyAndOrderFront(nil);return}
        hiding?.cancel()
        updateFrame(at:NSScreen.screens.first{$0.frame.contains(NSEvent.mouseLocation)})
        s.visible = false
        panel.orderFrontRegardless()
        DispatchQueue.main.async {self.s.visible = true}
    }
    @objc func listen(){
        if settings?.isVisible == true {settings?.close()}
        s.microphone()
    }
    func hide(){
        s.cancel(all:!prefs.bool(forKey:"wakeOnly"))
        s.visible = false
        hiding = Task {
            try? await Task.sleep(for:.milliseconds(215))
            if !Task.isCancelled {panel.orderOut(nil)}
        }
    }
    @objc func emergency(){s.cancel(all:true)}
    @objc func quit(){emergency(); NSApp.terminate(nil)}
    @objc func configure(){
        emergency()
        hiding?.cancel()
        panel.orderOut(nil)
        if settings == nil {
            let window = NSWindow(contentRect:NSRect(x:0,y:0,width:680,height:500),styleMask:[.titled,.closable,.miniaturizable],backing:.buffered,defer:false)
            window.title = "Kito"
            window.isReleasedWhenClosed = false
            window.contentView = NSHostingView(rootView:Preferences(s:s,voice:s.voice){ [weak self] in
                self?.settings?.close()
            })
            window.center()
            settings = window
            NotificationCenter.default.addObserver(self,selector:#selector(closed),name:NSWindow.willCloseNotification,object:window)
        }
        NSApp.activate(ignoringOtherApps:true)
        settings?.makeKeyAndOrderFront(nil)
    }
    @objc func closed(){rebuildMenu();DispatchQueue.main.async {self.show()}}
    func bind(){
        if let key {UnregisterEventHotKey(key);self.key = nil}
        let flags = [controlKey,controlKey|optionKey,cmdKey|shiftKey][min(2,max(0,prefs.integer(forKey:"shortcut")))]
        let code = RegisterEventHotKey(UInt32(kVK_Space),UInt32(flags),EventHotKeyID(signature:0x4b49544f,id:1),GetApplicationEventTarget(),0,&key)
        s.shortcutIssue = code == noErr ? "" : tr("Сочетание занято. Выбери другое","Shortcut unavailable. Choose another")
    }
    func setUpInput(){
        var spec = EventTypeSpec(eventClass:OSType(kEventClassKeyboard),eventKind:UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _,_,ctx in
            guard let ctx else { return OSStatus(eventNotHandledErr) }
            let owner = Unmanaged<Desktop>.fromOpaque(ctx).takeUnretainedValue()
            DispatchQueue.main.async {owner.toggle()}
            return noErr
        },1,&spec,Unmanaged.passUnretained(self).toOpaque(),nil)
        bind()
        let mask:NSEvent.EventTypeMask = [.keyDown,.mouseMoved,.leftMouseDown,.rightMouseDown,.leftMouseDragged,.leftMouseUp,.scrollWheel]
        if let global = NSEvent.addGlobalMonitorForEvents(matching:mask,handler:{[weak self] e in _ = self?.input(e,local:false)}) {monitors.append(global)}
        if let local = NSEvent.addLocalMonitorForEvents(matching:mask,handler:{[weak self] e in self?.input(e,local:true) == true ? nil:e}) {monitors.append(local)}
    }
    func input(_ e:NSEvent,local:Bool)->Bool {
        if e.cgEvent?.getIntegerValueField(.eventSourceUserData) == 52751 {return false}
        if e.type == .leftMouseUp {snap();return false}
        if e.type == .keyDown {
            if e.keyCode == 53 && !e.isARepeat {
                if e.timestamp-escape <= 1 {emergency();escape = -2;return true}
                escape = e.timestamp
            }
            if e.keyCode == 2 && e.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command && panel.isVisible {
                s.switchMode()
                if s.expanded {panel.makeKey()}
                return true
            }
        }
        if s.job != nil && s.decision == nil {
            if e.type == .mouseMoved || e.type == .leftMouseDragged || e.type == .keyDown || !local {s.cancel()}
        }
        return false
    }
}

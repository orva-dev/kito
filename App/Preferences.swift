import SwiftUI
import ServiceManagement
import Carbon

struct Preferences: View {
    @ObservedObject var s:Session
    @ObservedObject var voice:Voice
    var close:()->Void
    @AppStorage("ready") var ready = false
    @AppStorage("english") var english = false
    @AppStorage("position") var position = 0
    @AppStorage("profile") var profile = 0
    @AppStorage("shortcut") var shortcut = 0
    @AppStorage("noMotion") var noMotion = false
    @AppStorage("noMascot") var noMascot = false
    @AppStorage("hidePointer") var hidePointer = false
    @AppStorage("speak") var speak = false
    @AppStorage("wakeOnly") var wakeOnly = false
    @AppStorage("continuous") var continuous = true
    @AppStorage("vision") var vision = false
    @AppStorage("excluded") var excluded = ""
    @AppStorage("instructions") var instructions = ""
    @AppStorage("opacity") var opacity = 0.94
    @AppStorage("actionSpeed") var speed = 1.0
    @Stored var launch = SMAppService.mainApp.status == .enabled
    @Stored var section:Int? = 0
    @Stored var issue = ""
    @Stored var step = 0
    @Stored var verified = false
    @Stored var checking = false
    var titles:[String] {english ? ["General","Models","Voice","Control","Shortcuts","Privacy","Advanced","About"] : ["Основные","Модели","Голос","Управление","Горячие клавиши","Конфиденциальность","Дополнительно","О приложении"]}
    var symbols:[String] {["gearshape","cpu","mic","cursorarrow","keyboard","hand.raised","slider.horizontal.3","info.circle"]}
    var body:some View {
        Group {
            if ready {
                HStack(spacing:0){
                    List(0..<8,id:\.self,selection:$section){ i in Label(titles[i],systemImage:symbols[i]).tag(i).padding(.vertical,4) }
                        .listStyle(.sidebar).frame(width:206)
                    Form {
                        Section(titles[section ?? 0]) {content}
                        if !issue.isEmpty {Text(issue).foregroundStyle(.secondary)}
                    }.formStyle(.grouped)
                }
            } else {
                VStack(alignment:.leading,spacing:16) {
                    HStack(spacing:14) {
                        Manta(ink:.accentColor,animated:!noMotion).frame(width:58,height:58)
                        VStack(alignment:.leading,spacing:4) {
                            Text([tr("Привет, я Кито","Hi, I’m Kito"),titles[1],titles[5],titles[4],tr("Проверим запуск","Try a command")][step]).font(.title2.weight(.medium))
                            Text(tr("Я могу видеть экран, объяснять и выполнять задачи на твоём Mac","I can see your screen, explain things and work on your Mac")).foregroundStyle(.secondary)
                        }
                    }
                    Form {
                        switch step {
                        case 0:
                            language
                            Text(tr("Начни с текста. Микрофон понадобится, только если захочешь говорить.","Start with text. Enable the microphone only when you want to speak."))
                        case 1: Models()
                        case 2: permissions
                        case 3: hotkeys
                        default:
                            Button(tr("Открой калькулятор","Open Calculator")) {
                                checking = true
                                Task {
                                    defer {checking = false}
                                    do {
                                        _ = try await s.engine.run("open calculator",plan:nil,confirm:{_ in false},status:{_ in})
                                        verified = true
                                        issue = tr("Калькулятор открыт","Calculator opened")
                                    } catch {issue = error.localizedDescription}
                                    NSApp.activate(ignoringOtherApps:true)
                                }
                            }.disabled(checking)
                            Text(issue)
                        }
                    }.formStyle(.grouped)
                    HStack {
                        if step > 0 {Button(tr("Назад","Back")){step -= 1}}
                        Spacer()
                        Text("\(step+1) / 5").foregroundStyle(.secondary)
                        Spacer()
                        Button(step == 4 ? (verified ? tr("Готово","Done"):tr("Пропустить тест","Skip test")) : tr("Далее","Continue")){
                            if step < 4 {step += 1} else {ready = true;issue = "";close()}
                        }.buttonStyle(.borderedProminent)
                    }.disabled(checking)
                }.padding(24)
            }
        }.frame(width:680,height:500)
        .environment(\.locale,Locale(identifier:english ? "en":"ru"))
        .onChange(of:shortcut){s.shortcutChanged()}
        .onChange(of:section){issue = ""}
    }
    var language:some View {
        Picker(tr("Язык","Language"),selection:$english){Text("Русский").tag(false);Text("English").tag(true)}
    }
    @ViewBuilder var hotkeys:some View {
        Picker(tr("Показать или скрыть","Show or hide"),selection:$shortcut){
            Text("⌃ Space").tag(0);Text("⌃ ⌥ Space").tag(1);Text("⇧ ⌘ Space").tag(2)
        }
        if !s.shortcutIssue.isEmpty {Text(s.shortcutIssue).foregroundStyle(.red)}
        Text(tr("Если ⌃ Space меняет раскладку, выбери другое сочетание.","If ⌃ Space switches input sources, choose another shortcut."))
        LabeledContent(tr("Голос или текст","Voice or typing"),value:"⌘ D")
        LabeledContent(tr("Остановить всё","Stop everything"),value:"Esc × 2")
    }
    @ViewBuilder var permissions:some View {
        Text(tr("Для нажатий и чтения элементов нужен универсальный доступ. Для снимков нужна запись экрана.","Accessibility allows clicks and reading controls. Screen Recording allows snapshots."))
        Button(tr("Запросить универсальный доступ","Request Accessibility")) {
            _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt":true] as CFDictionary)
        }
        Toggle(tr("Разрешить показ окна и интерфейса модели","Allow window and UI context for the model"),isOn:$vision)
        if vision {Button(tr("Запросить запись экрана","Request Screen Recording")){_ = CGRequestScreenCaptureAccess()}}
        Text(tr("Микрофон и распознавание речи запрашиваются при первом нажатии на микрофон. Речь распознаётся на Mac.","Microphone and speech access are requested when you start listening. Speech is recognized on this Mac.")).foregroundStyle(.secondary)
    }
    @ViewBuilder var content:some View {
        switch section ?? 0 {
        case 0:
            language
            Toggle(tr("Открывать при входе","Launch at login"),isOn:Binding(get:{launch},set:{on in
                do { if on {try SMAppService.mainApp.register()} else {try SMAppService.mainApp.unregister()};launch = SMAppService.mainApp.status == .enabled }
                catch {issue = error.localizedDescription}
            }))
            Picker(tr("Положение","Position"),selection:$position){Text(tr("По центру","Center")).tag(0);Text(tr("Слева","Left")).tag(1);Text(tr("Справа","Right")).tag(2)}
            Slider(value:$opacity,in:0.15...1){Text(tr("Непрозрачность","Opacity"))}
            Toggle(tr("Скрыть Кито","Hide mascot"),isOn:$noMascot)
            Toggle(tr("Отключить анимацию","Disable motion"),isOn:$noMotion)
        case 1: Models()
        case 2:
            Toggle(tr("Слушать в фоне по имени «Кито»","Listen for “Kito” in the background"),isOn:$wakeOnly)
            if wakeOnly {
                Text(tr("Включи микрофон один раз. Говори «Кито, открой Finder» одной фразой. При скрытой панели микрофон остаётся включённым. Остановить можно в строке меню.","Start the mic once. Say “Kito, open Finder” in one phrase. Hiding the panel keeps the mic on. Stop it in the menu bar.")).foregroundStyle(.secondary)
            } else {Toggle(tr("Продолжать слушать","Keep listening"),isOn:$continuous)}
            Toggle(tr("Читать ответы вслух","Read replies aloud"),isOn:$speak)
            VoiceOptions()
        case 3:
            Slider(value:$speed,in:0.5...2){Text(tr("Скорость действий","Action speed"))}
            Toggle(tr("Скрыть указатель","Hide pointer"),isOn:$hidePointer)
            TextField(tr("Инструкции для модели","Model instructions"),text:$instructions,axis:.vertical).lineLimit(2...5)
        case 4: hotkeys
        case 5:
            permissions
            TextField(tr("Исключения через запятую","Excluded IDs, comma separated"),text:$excluded,prompt:Text("com.apple.Mail"))
            Button(tr("Очистить текущий диалог","Clear current session")){s.cancel(all:true);s.lastIntent = "";s.draft = "";s.message = "";issue = tr("Очищено","Cleared")}
        case 6:
            Picker(tr("Профиль","Profile"),selection:$profile){Text("Balanced").tag(0);Text("Eco").tag(1);Text("Performance").tag(2)}
            Diagnostics(s:s,voice:voice)
        default:
            Manta(ink:.accentColor,animated:!noMotion).frame(width:86,height:86)
            Text("Kito 3.0.0 · ORVA Dev").font(.title2)
            Text("Your Mac, hands-free.")
            Text("MIT · 2027")
            Button(tr("Повторить настройку","Run setup again")){step = 0;verified = false; ready = false}
        }
    }
}

struct Models:View {
    @AppStorage("provider") var provider = Provider.local
    @AppStorage("model") var model = ""
    @AppStorage("endpoint") var endpoint = ""
    @Stored var address = ""
    @Stored var secret = ""
    @Stored var feedback = ""
    @Stored var models:[String] = []
    @Stored var testing = false
    @Stored var connection:Task<Void,Never>?
    var client:ModelClient {ModelClient(provider:provider,endpoint:endpoint,model:model)}
    var body:some View {
        Picker(tr("Обработка","Processing"),selection:$provider) {
            ForEach(Provider.allCases,id:\.self){Text($0.title).tag($0)}
        }.onChange(of:provider){old,new in
            connection?.cancel()
            testing = false
            models = [];feedback = "";secret = ""
            prefs.set(model,forKey:"id."+old.rawValue)
            prefs.set(endpoint,forKey:"url."+old.rawValue)
            model = prefs.string(forKey:"id."+new.rawValue) ?? ""
            endpoint = prefs.string(forKey:"url."+new.rawValue) ?? new.defaultURL
            address = endpoint
        }.onAppear{address = endpoint}.onDisappear{connection?.cancel();secret = "";testing = false}
        if provider == .chatGPT {
            SubscriptionPane()
        } else if provider == .local {
            Text(tr("Работает без сети и ключей. Попробуй «Открой калькулятор» или «Открой Finder».","Works offline without keys. Try “Open Calculator” or “Open Finder”."))
        } else {
            if !provider.pinned {
                TextField("URL",text:$address,prompt:Text(provider.defaultURL))
                    .onChange(of:address){
                        if address.isEmpty {endpoint = "";feedback = "";return}
                        if let u = URL(string:address),u.host != nil,u.user == nil,u.password == nil,u.query == nil,u.fragment == nil {endpoint = address;feedback = ""}
                        else {feedback = tr("Нужен URL без ключей","Enter a URL without credentials")}
                    }
            }
            if provider.pinned || provider == .compatible || provider == .studio {
                Text(tr("Запрос и разрешённый контекст окна могут уйти внешнему сервису. API может оплачиваться отдельно.","Requests and approved window context may leave your Mac. API charges may apply.")).foregroundStyle(.secondary)
                SecureField("API key",text:$secret)
                HStack {
                    Button(tr("Сохранить в Связке ключей","Save to Keychain")){save(secret)}.disabled(secret.isEmpty || address != endpoint)
                    Button(tr("Удалить ключ","Remove key")){save("")}.disabled(address != endpoint)
                }
            }
            TextField(tr("ID модели","Model ID"),text:$model)
            if !models.isEmpty {
                Menu(tr("Модели сервера","Server models")) {ForEach(models,id:\.self){id in Button(id){model = id}}}
            }
            Button(testing ? tr("Проверяю…","Testing…"):tr("Проверить подключение","Test connection")){
                let c = client
                testing = true
                feedback = ""
                connection = Task {
                    defer {if !Task.isCancelled {testing = false}}
                    do {
                        let ids = try await c.test()
                        guard !Task.isCancelled,c.endpoint == client.endpoint else {return}
                        models = ids
                        let info = c.model.isEmpty ? "" : try await c.capabilities()
                        guard !Task.isCancelled,c.endpoint == client.endpoint else {return}
                        models = ids
                        feedback = tr("Доступно моделей","Available models")+" · \(ids.count) "+info
                    } catch { if !Task.isCancelled {feedback = error.localizedDescription} }
                }
            }.disabled(testing || address != endpoint)
            Text(feedback).textSelection(.enabled)
        }
    }
    func save(_ value:String){
        do {try client.saveKey(value);secret = "";feedback = value.isEmpty ? tr("Удалено","Deleted"):tr("Сохранено","Saved")}
        catch {feedback = error.localizedDescription}
    }
}

struct SubscriptionPane:View {
    @AppStorage("chatRoute") var route = "auto"
    @Stored private var state:ChatGPT.Login?
    @Stored private var message = ""
    @Stored private var running = false
    @Stored private var job:Task<Void,Never>?
    var body:some View {
        Group {
            Label(state == .connected ? tr("Вход через ChatGPT подтверждён","Signed in with ChatGPT") : tr("ChatGPT через Codex","ChatGPT via Codex"),systemImage:state == .connected ? "checkmark.circle":"person.crop.circle")
            Text(tr("Команды и разрешённый контекст окна отправляются в OpenAI. Действуют лимиты Codex. Ключ API не нужен.","OpenAI receives requests and approved window context. Codex limits apply. No API key required.")).foregroundStyle(.secondary)
            Picker(tr("Модель","Model"), selection:$route) {
                Text(tr("Авто · Luna / Terra","Auto · Luna / Terra")).tag("auto")
                Text("GPT-6 Luna").tag("gpt-6-luna")
                Text("GPT-6.1 Terra").tag("gpt-6.1-terra")
                Text(tr("По умолчанию в Codex","Codex default")).tag("default")
            }
            if route == "auto" {
                Text(tr("Luna отвечает на вопросы. Terra получает команды управления и задачи с контекстом окна.","Luna answers questions. Terra handles controls and tasks with window context.")).foregroundStyle(.secondary)
            }
            if ChatGPT.binary == nil {
                Link(tr("Установить Codex","Install Codex"),destination:URL(string:"https://developers.openai.com/codex/cli/")!)
            } else {
                HStack {
                    if state == .signedOut {
                        Button(tr("Войти через ChatGPT","Sign in with ChatGPT")){check(login:true)}.buttonStyle(.borderedProminent).disabled(running)
                    }
                    if running {
                        Button(tr("Отмена","Cancel")){job?.cancel();running = false;message = ""}
                    } else {
                        Button(tr("Проверить вход","Check sign-in")){check()}
                    }
                }
            }
            if !message.isEmpty {Text(message).foregroundStyle(.secondary)}
            if state == .connected {
                Button(tr("Вернуться к встроенным командам","Use built-in commands")) {
                    prefs.set(Provider.local.rawValue,forKey:"provider")
                }
            }
        }.onAppear{check()}.onDisappear{job?.cancel()}
    }
    func check(login:Bool = false) {
        job?.cancel()
        running = true
        state = nil
        message = login ? tr("Заверши вход в браузере","Complete sign-in in your browser") : tr("Проверяю вход…","Checking sign-in…")
        job = Task {
            defer {if !Task.isCancelled {running = false}}
            do {
                if login {try await ChatGPT.login()}
                let status = try await ChatGPT.status()
                try Task.checkCancellation()
                state = status
                message = status == .other ? ChatGPT.conflict.localizedDescription : ""
            } catch {if !Task.isCancelled {message = error.localizedDescription}}
        }
    }
}

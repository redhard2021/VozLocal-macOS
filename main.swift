import SwiftUI
import AppKit

@MainActor final class App:NSObject,NSApplicationDelegate,NSWindowDelegate,NSMenuDelegate {
    let m=Model()
    let panel=NSPanel(contentRect:NSMakeRect(0,0,224,48),styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
    let options=NSWindow(contentRect:NSMakeRect(0,0,470,520),styleMask:[.titled,.closable],backing:.buffered,defer:false)
    let bar=NSStatusBar.system.statusItem(withLength:NSStatusItem.squareLength)
    var timer:Timer?,exitRequested=false,wasHidden=false
    func applicationDidFinishLaunching(_ notification:Notification){
        m.delegate=self
        panel.delegate=self;panel.title="VozLocal";panel.isReleasedWhenClosed=false
        panel.isOpaque=false;panel.backgroundColor = .clear;panel.hidesOnDeactivate=false
        panel.isMovableByWindowBackground=true;panel.collectionBehavior=[.canJoinAllSpaces,.fullScreenAuxiliary]
        panel.contentView=NSHostingView(rootView:Widget(m:m))
        options.delegate=self;options.title="VozLocal · Preferencias";options.isReleasedWhenClosed=false
        options.contentView=NSHostingView(rootView:Options(m:m))
        options.center();panel.center()
        if let str=m.prefs.string(forKey:"position"){panel.setFrameOrigin(NSPointFromString(str))}
        layout()
        let menu=NSMenu();menu.delegate=self;bar.menu=menu
        updateIcon()
        if !m.hiddenStart{show()}
        timer=Timer.scheduledTimer(withTimeInterval:0.2,repeats:true){[weak self] _ in Task{@MainActor in self?.m.tick()}}
        if !m.prefs.bool(forKey:"intro"){
            m.prefs.set(true,forKey:"intro")
            preferences()
        }
    }
    func layout(){
        let top=NSPoint(x:panel.frame.minX,y:panel.frame.maxY)
        panel.styleMask=m.integrated ? [.borderless,.nonactivatingPanel]:[.titled,.closable,.miniaturizable]
        panel.setContentSize(NSMakeSize(224,m.expanded ? 174:48))
        panel.setFrameTopLeftPoint(top)
        panel.level=m.pinned ? .floating:.normal
        panel.alphaValue=m.opacity
        if let area=(panel.screen ?? NSScreen.main)?.visibleFrame{
            panel.setFrameOrigin(NSPoint(x:max(area.minX,min(panel.frame.minX,area.maxX-panel.frame.width)),y:max(area.minY,min(panel.frame.minY,area.maxY-panel.frame.height))))
        }
    }
    func windowDidMove(_ notification:Notification){
        if (notification.object as? NSWindow) === panel && panel.isVisible{
            m.prefs.set(NSStringFromPoint(panel.frame.origin),forKey:"position")
        }
    }
    func expand(){m.expanded.toggle();layout()}
    func updateIcon(){
        let icon=NSImage(systemSymbolName:m.phase==1 ? "record.circle.fill":m.phase==2 ? "ellipsis.circle":"waveform",accessibilityDescription:"VozLocal")
        bar.button?.image=icon;bar.button?.contentTintColor=m.phase==1 ? .systemRed:nil
        bar.button?.toolTip="VozLocal · "+m.detail
    }
    func menuNeedsUpdate(_ menu:NSMenu){
        menu.removeAllItems()
        func add(_ label:String,_ sel:Selector,_ enabled:Bool=true){
            let item=menu.addItem(withTitle:label,action:sel,keyEquivalent:"");item.target=self
            item.isEnabled=enabled
        }
        menu.autoenablesItems=false
        add(panel.isVisible ? "Ocultar barra":"Mostrar barra",#selector(toggle))
        add(m.phase==1 ? "Detener y transcribir":"Grabar",#selector(press),m.phase<2)
        add("Abrir último TXT",#selector(last),m.last != nil)
        add("Abrir transcripciones",#selector(folder))
        menu.addItem(.separator())
        add("Opciones",#selector(preferences))
        add("Vincular con Chrome",#selector(link))
        add("Desvincular Chrome",#selector(unlink))
        add("Guía de instalación",#selector(guide))
        menu.addItem(.separator())
        add("Salir de VozLocal",#selector(quit))
    }
    @objc func link(){do{try linkChrome();NSWorkspace.shared.open(support.appendingPathComponent("Chrome"))}catch{m.alert(error.localizedDescription)}}
    @objc func unlink(){try? fm.removeItem(at:chromeHost);m.releaseCall()}
    @objc func guide(){NSWorkspace.shared.open(resources.appendingPathComponent("README.txt"))}
    @objc func press(){m.press()}
    @objc func last(){if let url=m.last{NSWorkspace.shared.open(url)}}
    @objc func folder(){m.openFolder()}
    @objc func toggle(){if panel.isVisible{panel.orderOut(nil)}else{show()}}
    func show(){layout();panel.deminiaturize(nil);panel.orderFrontRegardless()}
    @objc func preferences(){wasHidden=m.hiddenStart;m.refresh();options.makeKeyAndOrderFront(nil);NSApp.activate(ignoringOtherApps:true)}
    func finishOptions(){m.save();options.orderOut(nil);if !wasHidden && m.hiddenStart{panel.orderOut(nil)}}
    func windowShouldClose(_ sender:NSWindow)->Bool{
        if sender===options{finishOptions()}
        panel.orderOut(nil);return false
    }
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows flag:Bool)->Bool{show();return true}
    func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication)->Bool{false}
    @objc func quit(){
        guard m.phase==0 else{m.alert("Detené la grabación y esperá que termine la transcripción.");return}
        exitRequested=true;NSApp.terminate(nil)
    }
    func applicationShouldTerminate(_ sender:NSApplication)->NSApplication.TerminateReply{
        if m.phase != 0{return .terminateCancel}
        m.save();return .terminateNow
    }
}
if CommandLine.arguments.contains("--smoke"){
    let dir=URL(fileURLWithPath:CommandLine.arguments.last!)
    let url=try Engine(language:"en",high:false,terms:"",keep:true).run(dir){print($0)}
    let text=try String(contentsOf:url,encoding:.utf8)
    guard text.contains("Yo:"),text.contains("Reunión:"),text.lowercased().contains("country") else{exit(2)}
    exit(0)
}
let application=NSApplication.shared
let delegate=MainActor.assumeIsolated { App() }
application.delegate=delegate
application.setActivationPolicy(.accessory)
application.run()


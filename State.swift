import SwiftUI
import ServiceManagement
import UniformTypeIdentifiers

@MainActor final class Model:ObservableObject {
    let prefs=UserDefaults.standard
    @Published var phase=0;
    @Published var seconds=0;
    @Published var levels=[0.0,0.0];
    @Published var detail="Listo para grabar";
    @Published var expanded=false
    @Published var mic="";
    @Published var output="";
    @Published var language="es";
    @Published var high=false;
    @Published var keep=false;
    @Published var terms="";
    @Published var pinned=false;
    @Published var hiddenStart=false;
    @Published var opacity=1.0;
    @Published var integrated=true
    @Published var inputs=[String:String]();
    @Published var outputs=[String]()
    @Published var login=SMAppService.mainApp.status == .enabled
    var recorder:Recorder?,folder:URL?,last:URL?,owner:String?,automatic=false,endAfterStart=false
    var since=Date(),beat=Date(),lastMeter=Date(),lastPoll=Date.distantPast
    let ipc=support.appendingPathComponent("IPC")
    weak var delegate:App?
    init(){
        for (key,path) in [("mic",\Model.mic),("output",\Model.output),("language",\Model.language),("terms",\Model.terms)]{if let s=prefs.string(forKey:key){self[keyPath:path]=s}}
        high=prefs.bool(forKey:"high");keep=prefs.bool(forKey:"keep");pinned=prefs.bool(forKey:"pin")
        hiddenStart=prefs.bool(forKey:"hide");integrated = !prefs.bool(forKey:"native")
        opacity=max(0.25,prefs.object(forKey:"opacity") as? Double ?? 1)
        refresh()
        try? fm.createDirectory(at:ipc,withIntermediateDirectories:true,attributes:[.posixPermissions:0o700])
        if fm.fileExists(atPath:chromeHost.path){try? linkChrome()}
    }
    func refresh(){
        inputs=Dictionary(uniqueKeysWithValues:Devices.inputs().map{($0.uniqueID,$0.localizedName)})
        outputs=Array(Set(Devices.outputs().values)).sorted()
    }
    func save(){
        let dict:[String:Any]=["mic":mic,"output":output,"language":language,"high":high,"keep":keep,"terms":terms,"pin":pinned,"hide":hiddenStart,"native":!integrated,"opacity":opacity]
        for (key,v) in dict{prefs.set(v,forKey:key)}
        delegate?.layout()
    }
    func setLogin(_ yes:Bool){
        do{if yes{try SMAppService.mainApp.register()}else{try SMAppService.mainApp.unregister()}
            login=SMAppService.mainApp.status == .enabled
            if yes && !login{SMAppService.openSystemSettingsLoginItems()}
        }catch{alert(error.localizedDescription)}
    }
    func alert(_ text:String){
        let a=NSAlert();a.messageText="VozLocal";a.informativeText=text;NSApp.activate(ignoringOtherApps:true);a.runModal()
    }
    func openFolder(){
        do{try fm.createDirectory(at:root,withIntermediateDirectories:true);NSWorkspace.shared.open(root)}catch{alert(error.localizedDescription)}
    }
    func press(){
        if phase==0{begin()}else if phase==1{stop()}
    }
    func begin(){
        guard phase==0 else{return}
        phase=3;detail="Conectando…";endAfterStart=false;seconds=0
        let f=DateFormatter();f.dateFormat="yyyy-MM-dd HH-mm-ss"
        let dir=root.appendingPathComponent("Reunion "+f.string(from:Date())+"-"+String(UUID().uuidString.prefix(4)))
        folder=dir
        let r=Recorder();recorder=r
        r.meter={ [weak self] v in DispatchQueue.main.async{self?.levels=v;self?.lastMeter=Date()} }
        r.interrupted={ [weak self] msg in DispatchQueue.main.async{
            if self?.phase==1{self?.stop(preserve:true);self?.alert("Captura interrumpida. "+msg)}
        }}
        Task{
            do{
                try await r.begin(dir,mic:mic,output:output)
                since=Date();phase=1;detail=automatic ? "Chrome · Grabando":"Grabando"
                delegate?.updateIcon()
                if endAfterStart{stop()}
            }catch{
                await r.end();recorder=nil;phase=0;automatic=false;detail="Revisá el audio";delegate?.updateIcon()
                alert(error.localizedDescription+" Revisá los permisos de micrófono y grabación de pantalla y audio del sistema.")
            }
        }
    }
    func stop(preserve:Bool=false){
        guard phase==1,let r=recorder,let dir=folder else{return}
        phase=2;automatic=false;detail="Procesando";delegate?.updateIcon()
        Task{await r.end();recorder=nil;levels=[0,0];process(dir,preserve:preserve)}
    }
    func process(_ dir:URL,preserve:Bool){
        phase=2;detail="Procesando";delegate?.updateIcon()
        let engine=Engine(language:language,high:high,terms:terms,keep:keep || preserve)
        Task{
            do{
                let url=try await Task.detached(priority:.utility){[weak self] in
                    try engine.run(dir){msg in DispatchQueue.main.async{self?.detail=msg}}
                }.value
                last=url;detail="TXT listo"
                if delegate?.panel.isVisible==true{NSWorkspace.shared.open(url)}
            }catch{detail="Error al transcribir";alert(error.localizedDescription)}
            phase=0;seconds=0;delegate?.updateIcon()
        }
    }
    func recover(){
        let p=NSOpenPanel();p.directoryURL=root;p.allowedContentTypes=[.wav]
        guard p.runModal() == .OK,let url=p.url else{return}
        guard ["0.wav","1.wav"].contains(url.lastPathComponent) else{alert("Elegí 0.wav o 1.wav.");return}
        save();delegate?.options.close();process(url.deletingLastPathComponent(),preserve:true)
    }
    func releaseCall(){
        owner=nil
        if automatic{if phase==3{endAfterStart=true}else if phase==1{stop()}}
    }
    func signal(_ msg:String)->String{
        if msg=="check"{return phase==0 ? "ready":phase==1 ? (automatic ? "recording":"manual"):"busy"}
        let parts=msg.split(separator:" ")
        guard parts.count==2,parts[1].count==32 else{return "error"}
        let key=String(parts[1])
        if parts[0]=="off"{if owner==key{releaseCall()};return "idle"}
        guard parts[0]=="on" else{return "error"}
        if let owner,owner != key{return "other"}
        beat=Date()
        if owner != nil{return automatic ? (phase==1 ? "recording":"busy"):"paused"}
        if phase==1{owner=key;return "manual"}
        if phase != 0 || delegate?.options.isVisible==true{return "busy"}
        owner=key;automatic=true;begin();return "busy"
    }
    func tick(){
        let now=Date()
        if phase==1{
            let n=Int(now.timeIntervalSince(since))
            if n != seconds{seconds=n}
            if now.timeIntervalSince(lastMeter)>0.6 && levels != [0,0]{levels=[0,0]}
        }
        if owner != nil && now.timeIntervalSince(beat)>11{releaseCall()}
        guard now.timeIntervalSince(lastPoll)>0.35 else{return};lastPoll=now
        guard let files=try? fm.contentsOfDirectory(at:ipc,includingPropertiesForKeys:[.contentModificationDateKey]) else{return}
        for file in files{
            let age=now.timeIntervalSince((try? file.resourceValues(forKeys:[.contentModificationDateKey]).contentModificationDate) ?? Date.distantPast)
            if age>2{try? fm.removeItem(at:file);continue}
            guard file.pathExtension=="req",let data=try? Data(contentsOf:file),let msg=try? JSONDecoder().decode(String.self,from:data) else{continue}
            let answer=signal(msg)
            try? fm.removeItem(at:file)
            try? answer.write(to:file.deletingPathExtension().appendingPathExtension("reply"),atomically:true,encoding:.utf8)
        }
    }
}



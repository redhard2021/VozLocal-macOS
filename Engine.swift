import Foundation
import AVFoundation

let fm=FileManager.default
let resources=Bundle.main.resourceURL!
let root=fm.urls(for:.documentDirectory,in:.userDomainMask)[0].appendingPathComponent("VozLocal")
let support=fm.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0].appendingPathComponent("VozLocal")
let chromeHost=fm.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/Google/Chrome/NativeMessagingHosts/ar.vozlocal.bridge.json")
func stamp(_ t:Int)->String{String(format:"%02d:%02d:%02d",t/3600,(t/60)%60,t%60)}
func linkChrome()throws{
    let dir=support.appendingPathComponent("Chrome")
    try fm.createDirectory(at:dir,withIntermediateDirectories:true)
    let src=resources.appendingPathComponent("Chrome")
    for file in try fm.contentsOfDirectory(at:src,includingPropertiesForKeys:nil){
        try Data(contentsOf:file).write(to:dir.appendingPathComponent(file.lastPathComponent),options:.atomic)
    }
    let data:[String:Any]=["name":"ar.vozlocal.bridge","description":"VozLocal","type":"stdio","path":Bundle.main.bundleURL.appendingPathComponent("Contents/MacOS/Bridge").path,"allowed_origins":["chrome-extension://aeflbljibolhaaklpplmbeekjcoegobl/"]]
    try fm.createDirectory(at:chromeHost.deletingLastPathComponent(),withIntermediateDirectories:true)
    try JSONSerialization.data(withJSONObject:data).write(to:chromeHost,options:.atomic)
}
struct Engine {
    let language:String, high:Bool, terms:String, keep:Bool
    var groups:[String]{
        var g=[""],seen=Set<String>()
        for term in terms.components(separatedBy:CharacterSet(charactersIn:",;\r\n")){
            let word=term.trimmingCharacters(in:.whitespacesAndNewlines)
            if word.isEmpty || !seen.insert(word.lowercased()).inserted{continue}
            if g.last!.utf8.count+word.utf8.count>390{g.append("")}
            g[g.count-1]+=(g.last!.isEmpty ? "":", ")+word
        }
        return g
    }
    func run(_ folder:URL,progress:(String)->Void)throws->URL{
        let prompts=groups
        var lines=[(Int,String)](),missing=[String](),sources=[URL]()
        for (i,title) in ["Yo","Reunión"].enumerated(){
            let url=folder.appendingPathComponent("\(i).wav")
            let before=lines.count
            if fm.fileExists(atPath:url.path){
                sources.append(url)
                let file=try AVAudioFile(forReading:url)
                let format=file.processingFormat
                guard format.sampleRate==16000,format.channelCount==1 else{throw Problem("Elegí una pista de VozLocal de 16 kHz.")}
                let buffer=AVAudioPCMBuffer(pcmFormat:format,frameCapacity:16000)!
                var part=0
                while file.framePosition<file.length {
                    progress("\(title) · Bloque \(part+1)")
                    let tmp=fm.temporaryDirectory.appendingPathComponent(UUID().uuidString+".wav")
                    let srt=tmp.appendingPathExtension("srt")
                    defer{try? fm.removeItem(at:tmp);try? fm.removeItem(at:srt)}
                    do{
                        let out=try AVAudioFile(forWriting:tmp,settings:AVAudioFormat(commonFormat:.pcmFormatInt16,sampleRate:16000,channels:1,interleaved:true)!.settings)
                        for _ in 0..<600 where file.framePosition<file.length {
                            try file.read(into:buffer)
                            if buffer.frameLength==0{throw Problem("Pista incompleta.")}
                            try out.write(from:buffer)
                        }
                    }
                    let p=Process()
                    p.executableURL=Bundle.main.bundleURL.appendingPathComponent("Contents/MacOS/whisper-cli")
                    var args=["-m",resources.appendingPathComponent(high ? "turbo.bin":"base.bin").path,"-l",language,"-t",high ? "3":"2","-osrt","--vad","-vm",resources.appendingPathComponent("vad.bin").path,"-vp","300","-vsd","600"]
                    if !high{args+=["-ng","-bs","1","-bo","1"]}
                    let prompt=prompts[part%prompts.count]
                    if !prompt.isEmpty{args+=["--prompt",prompt,"--carry-initial-prompt"]}
                    p.arguments=args+["-f",tmp.path];p.qualityOfService = .utility
                    p.standardOutput=FileHandle.nullDevice
                    p.standardError=FileHandle.nullDevice
                    try p.run();p.waitUntilExit()
                    guard p.terminationStatus==0,fm.fileExists(atPath:srt.path) else{throw Problem("Falló Whisper. Conservamos el audio para reintentar con Base.")}
                    for block in try String(contentsOf:srt,encoding:.utf8).replacingOccurrences(of:"\r",with:"").components(separatedBy:"\n\n"){
                        let rows=block.split(separator:"\n")
                        guard rows.count>=3 else{continue}
                        let t=rows[1].prefix(12).split(whereSeparator: {":,".contains($0)}).compactMap{Int($0)}
                        guard t.count==4 else{continue}
                        let ms=part*600000+t[0]*3600000+t[1]*60000+t[2]*1000+t[3]
                        lines.append((ms,title+": "+rows.dropFirst(2).joined(separator:" ").trimmingCharacters(in:.whitespaces)))
                    }
                    part+=1
                }
            }
            if before==lines.count{missing.append(title)}
        }
        if sources.isEmpty{throw Problem("No hay pistas disponibles.")}
        var result=[folder.lastPathComponent,high ? "Whisper large-v3-turbo":"Whisper base",""]
        if !missing.isEmpty{result.append("Sin texto en "+missing.joined(separator:" y ")+". Se conservó el audio.")}
        result+=lines.sorted{$0.0<$1.0}.map{"["+stamp($0.0/1000)+"] "+$0.1}
        var txt=folder.appendingPathComponent("Transcripción.txt")
        if fm.fileExists(atPath:txt.path){txt=folder.appendingPathComponent("Transcripción \(UUID().uuidString.prefix(6)).txt")}
        try result.joined(separator:"\n").write(to:txt,atomically:true,encoding:.utf8)
        if !keep && missing.isEmpty{for url in sources{try? fm.removeItem(at:url)}}
        return txt
    }
}

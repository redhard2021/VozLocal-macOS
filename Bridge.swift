import Foundation
guard CommandLine.arguments.dropFirst().first=="chrome-extension://aeflbljibolhaaklpplmbeekjcoegobl/" else{exit(1)}
let folder=FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0].appendingPathComponent("VozLocal/IPC")
func readN(_ n:Int)->Data?{
    var b=Data()
    while b.count<n{
        let d=FileHandle.standardInput.readData(ofLength:n-b.count)
        if d.isEmpty{return nil}
        b.append(d)
    }
    return b
}
while let header=readN(4){
    let n=Int(header.withUnsafeBytes{$0.loadUnaligned(as:UInt32.self)})
    guard n>0,n<96,let bytes=readN(n),let msg=try? JSONDecoder().decode(String.self,from:bytes),msg.range(of:"^(check|(on|off) [a-f0-9]{32})$",options:.regularExpression) != nil else{exit(1)}
    let base=folder.appendingPathComponent(UUID().uuidString)
    let req=base.appendingPathExtension("req"),resp=base.appendingPathExtension("reply")
    var answer="closed"
    if (try? bytes.write(to:req,options:.atomic)) != nil {
        for _ in 0..<35{
            if let s=try? String(contentsOf:resp,encoding:.utf8){answer=s;break}
            usleep(40000)
        }
        try? FileManager.default.removeItem(at:req);try? FileManager.default.removeItem(at:resp)
    }
    let data=try JSONEncoder().encode(answer)
    var len=UInt32(data.count).littleEndian
    FileHandle.standardOutput.write(Data(bytes:&len,count:4)+data)
}

import Foundation
import ScreenCaptureKit
import AVFoundation
import CoreAudio

struct Problem: LocalizedError {
    var errorDescription: String?
    init(_ text:String){errorDescription=text}
}
enum Devices {
    static func inputs()->[AVCaptureDevice] {
        AVCaptureDevice.DiscoverySession(deviceTypes:[.microphone,.external],mediaType:.audio,position:.unspecified).devices
    }
    static func address(_ key:AudioObjectPropertySelector,_ scope:AudioObjectPropertyScope=kAudioObjectPropertyScopeGlobal)->AudioObjectPropertyAddress {
        .init(mSelector:key,mScope:scope,mElement:kAudioObjectPropertyElementMain)
    }
    static func outputs()->[UInt32:String] {
        var key=address(kAudioHardwarePropertyDevices), size:UInt32=0
        let sys=AudioObjectID(kAudioObjectSystemObject)
        guard AudioObjectGetPropertyDataSize(sys,&key,0,nil,&size)==0,size>0 else{return [:]}
        var ids=[UInt32](repeating:0,count:Int(size)/4)
        guard AudioObjectGetPropertyData(sys,&key,0,nil,&size,&ids)==0 else{return [:]}
        var result=[UInt32:String]()
        for id in ids {
            key=address(kAudioDevicePropertyStreams,kAudioDevicePropertyScopeOutput)
            guard AudioObjectGetPropertyDataSize(id,&key,0,nil,&size)==0,size>0 else{continue}
            var name:CFString="" as CFString
            key=address(kAudioObjectPropertyName)
            size=UInt32(MemoryLayout<CFString>.size)
            if AudioObjectGetPropertyData(id,&key,0,nil,&size,&name)==0 {result[id]=name as String}
        }
        return result
    }
    static func select(_ name:String)throws {
        guard !name.isEmpty else{return}
        guard var id=outputs().first(where:{$0.value==name})?.key else{throw Problem("Reconectá la salida o elegí otra en Audio.")}
        var key=address(kAudioHardwarePropertyDefaultOutputDevice)
        if AudioObjectSetPropertyData(AudioObjectID(kAudioObjectSystemObject),&key,0,nil,4,&id) != 0 {throw Problem("No se pudo seleccionar la salida de macOS.")}
    }
}
final class Track {
    let file:AVAudioFile
    let fmt=AVAudioFormat(standardFormatWithSampleRate:16000,channels:1)!
    var converter:AVAudioConverter?
    init(_ url:URL)throws{
        let settings=AVAudioFormat(commonFormat:.pcmFormatInt16,sampleRate:16000,channels:1,interleaved:true)!.settings
        file=try AVAudioFile(forWriting:url,settings:settings)
    }
    func write(_ sb:CMSampleBuffer, start:Double)throws->Double {
        guard let desc=sb.formatDescription,let raw=CMAudioFormatDescriptionGetStreamBasicDescription(desc),
              let input=AVAudioFormat(streamDescription:raw),sb.numSamples>0,
              let buf=AVAudioPCMBuffer(pcmFormat:input,frameCapacity:AVAudioFrameCount(sb.numSamples)) else{return 0}
        buf.frameLength=buf.frameCapacity
        guard CMSampleBufferCopyPCMDataIntoAudioBufferList(sb,at:0,frameCount:Int32(sb.numSamples),into:buf.mutableAudioBufferList)==noErr else{throw Problem("Formato de audio incompatible.")}
        if converter?.inputFormat != input {converter=AVAudioConverter(from:input,to:fmt)}
        let capacity=AVAudioFrameCount(ceil(Double(sb.numSamples)*16000/input.sampleRate))+128
        guard let converter,let out=AVAudioPCMBuffer(pcmFormat:fmt,frameCapacity:capacity) else{throw Problem("Error al convertir el audio.")}
        var fed=false,err:NSError?
        _=converter.convert(to:out,error:&err){_,status in
            if fed{status.pointee = .noDataNow;return nil}
            fed=true;status.pointee = .haveData;return buf
        }
        if let err{throw err}
        let delta=sb.presentationTimeStamp.seconds-start
        if delta.isFinite && delta>0 && delta<86400 {
            var gap=Int64(delta*16000)-file.framePosition
            if gap>1600,let silence=AVAudioPCMBuffer(pcmFormat:fmt,frameCapacity:16000){
                silence.floatChannelData![0].update(repeating:0,count:16000)
                while gap>0{silence.frameLength=AVAudioFrameCount(min(gap,16000));try file.write(from:silence);gap-=Int64(silence.frameLength)}
            }
        }
        guard out.frameLength>0 else{return 0}
        try file.write(from:out)
        var peak:Float=0
        for i in 0..<Int(out.frameLength){peak=max(peak,abs(out.floatChannelData![0][i]))}
        return min(1,Double(peak.squareRoot())*1.6)
    }
}
final class Recorder:NSObject,SCStreamOutput,SCStreamDelegate {
    var stream:SCStream?
    var tracks=[Track]()
    let queue=DispatchQueue(label:"ar.vozlocal.capture")
    var startTime=0.0, last=0.0, levels=[0.0,0.0],failed=false
    var meter:([Double])->Void={_ in}
    var interrupted:(String)->Void={_ in}
    func begin(_ folder:URL, mic:String,output:String)async throws{
        guard await AVCaptureDevice.requestAccess(for:.audio) else{throw Problem("Permití el micrófono en Privacidad y seguridad.")}
        let content=try await SCShareableContent.excludingDesktopWindows(true,onScreenWindowsOnly:true)
        guard let screen=content.displays.first else{throw Problem("No hay pantalla disponible para capturar el audio.")}
        let cfg=SCStreamConfiguration()
        cfg.capturesAudio=true;cfg.captureMicrophone=true;cfg.excludesCurrentProcessAudio=true
        cfg.sampleRate=48000;cfg.channelCount=2;cfg.width=4;cfg.height=4;cfg.minimumFrameInterval=CMTime(value:1,timescale:1)
        if !mic.isEmpty {
            guard Devices.inputs().contains(where:{$0.uniqueID==mic}) else{throw Problem("Revisá el micrófono elegido.")}
            cfg.microphoneCaptureDeviceID=mic
        }
        try Devices.select(output)
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        tracks=try [0,1].map{try Track(folder.appendingPathComponent("\($0).wav"))}
        let filter=SCContentFilter(display:screen,excludingWindows:[])
        let s=SCStream(filter:filter,configuration:cfg,delegate:self)
        stream=s
        try s.addStreamOutput(self,type:.microphone,sampleHandlerQueue:queue)
        try s.addStreamOutput(self,type:.audio,sampleHandlerQueue:queue)
        startTime=CMClockGetTime(CMClockGetHostTimeClock()).seconds
        try await s.startCapture()
    }
    func end()async{
        try? await stream?.stopCapture()
        queue.sync{tracks.removeAll();stream=nil}
    }
    func stream(_ stream:SCStream,didStopWithError error:Error){interrupted(error.localizedDescription)}
    func stream(_ stream:SCStream,didOutputSampleBuffer sb:CMSampleBuffer,of type:SCStreamOutputType){
        guard !failed,tracks.count==2,sb.isValid else{return}
        let i=type == .microphone ? 0:1
        do{
            levels[i]=max(levels[i],try tracks[i].write(sb,start:startTime))
            if ProcessInfo.processInfo.systemUptime-last>0.15{
                meter(levels);levels=[0,0];last=ProcessInfo.processInfo.systemUptime
            }
        }catch{failed=true;interrupted(error.localizedDescription)}
    }
}

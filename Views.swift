import SwiftUI

let navy=Color(red:0.078,green:0.102,blue:0.137)
let mint=Color(red:0.396,green:0.937,blue:0.784)
let coral=Color(red:1,green:0.415,blue:0.411)
struct Widget:View {
    @ObservedObject var m:Model
    func tool(_ symbol:String,_ hint:String,_ act:@escaping ()->Void)->some View{
        Button(action:act){Image(systemName:symbol).font(.system(size:15,weight:.medium)).frame(width:30,height:34).contentShape(Rectangle())}.buttonStyle(.plain).help(hint).accessibilityLabel(hint)
    }
    var clock:String{
        switch m.phase{
        case 1:return stamp(m.seconds)
        case 2:return "Procesando"
        case 3:return "Iniciando"
        default:return m.detail=="TXT listo" ? "TXT listo":m.detail=="Listo para grabar" ? "00:00:00":"Revisar"
        }
    }
    var body:some View{
        VStack(spacing:0){
            HStack(spacing:1){
                Button(action:m.press){
                    ZStack{
                        Circle().fill(m.phase==1 ? coral:m.phase==0 ? mint:Color.gray).frame(width:36,height:36)
                        Image(systemName:m.phase==1 ? "stop.fill":m.phase==0 ? "circle.fill":"ellipsis").foregroundStyle(navy)
                    }
                }.buttonStyle(.plain).disabled(m.phase>1).help(m.phase==1 ? "Detener y transcribir":"Grabar")
                Text(clock).font(.system(size:m.phase==2 ? 11:13,weight:.semibold).monospacedDigit()).foregroundStyle(m.phase==1 ? coral:.white).frame(width:79,height:40).help(m.detail).onTapGesture(count:2){m.delegate?.expand()}
                Divider().frame(height:18)
                tool("folder","Abrir transcripciones",m.openFolder)
                tool("gearshape","Opciones"){m.delegate?.preferences()}
                tool(m.expanded ? "chevron.up":"chevron.down","Detalles"){m.delegate?.expand()}
            }.frame(height:48)
            if m.expanded{
                Divider()
                HStack{Text(m.detail).lineLimit(1).font(.system(size:12,weight:.medium));Spacer()
                    if m.integrated{
                        tool("minus","Ocultar"){m.delegate?.panel.orderOut(nil)}
                        tool("xmark","Ocultar en el menú"){m.delegate?.panel.close()}
                    }
                }.frame(height:33)
                ForEach(0..<2,id:\.self){i in
                    HStack{Text(i==0 ? "Mi voz":"Reunión").frame(width:64,alignment:.leading)
                        HStack(spacing:2){ForEach(0..<18,id:\.self){j in
                            Capsule().fill(Double(j)<m.levels[i]*18 ? mint:Color.white.opacity(0.17)).frame(width:5,height:9)
                        }}
                    }.frame(height:23)
                }
                Divider().padding(.top,6)
                Text("\(m.language.uppercased())    ·    \(m.high ? "Turbo":"Base")    ·    \(m.keep ? "Con audio":"Solo TXT")").frame(height:30)
            }
        }.font(.system(size:12)).foregroundStyle(Color(white:0.88)).frame(width:202).frame(width:224,height:m.expanded ? 174:48)
        .background(navy).clipShape(RoundedRectangle(cornerRadius:m.integrated ? (m.expanded ? 18:24):0))
        .overlay(RoundedRectangle(cornerRadius:m.integrated ? (m.expanded ? 18:24):0).stroke(Color.gray.opacity(0.35),lineWidth:1))
        .preferredColorScheme(.dark)
    }
}
struct Options:View {
    @ObservedObject var m:Model
    @State private var page=0
    @State private var large=false
    var body:some View{
        VStack(alignment:.leading,spacing:17){
            HStack{Image(nsImage:NSApp.applicationIconImage).resizable().frame(width:38,height:38);Text("VozLocal").font(.title2.bold());Spacer();Text("Versión 8.3").foregroundStyle(.secondary)}
            Picker("",selection:$page){Text("Audio").tag(0);Text("Transcripción").tag(1);Text("Ventana").tag(2)}.labelsHidden().pickerStyle(.segmented)
            Group{
                switch page{
                case 0: audio
                case 1: textPanel
                default:window
                }
            }.frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
            Divider()
            HStack{Text("Creado por Nicolas Stella").foregroundStyle(.secondary);Spacer()
                Button("Listo"){m.delegate?.finishOptions()}.keyboardShortcut(.defaultAction).buttonStyle(.borderedProminent)
            }
        }.padding(24).frame(width:470,height:520).toggleStyle(.switch).tint(.teal)
    }
    var audio:some View{
        VStack(alignment:.leading,spacing:13){
            HStack{Text("Mi micrófono").bold();Spacer();Button("Actualizar",action:m.refresh)}
            Picker("Micrófono",selection:$m.mic){
                Text("Predeterminado de macOS").tag("")
                ForEach(m.inputs.keys.sorted(),id:\.self){key in Text(m.inputs[key] ?? key).tag(key)}
            }.labelsHidden()
            Text("Salida de la reunión").bold()
            Picker("Salida",selection:$m.output){
                Text("Mantener la salida actual").tag("")
                ForEach(m.outputs,id:\.self){Text($0).tag($0)}
            }.labelsHidden()
            Text("Elegir una salida cambia la salida general de macOS al grabar. Se captura el audio del sistema, incluidas otras aplicaciones.").foregroundStyle(.secondary)
            Toggle("Conservar audio al terminar",isOn:$m.keep)
            Text("Pedí permiso antes de grabar. El micrófono sigue activo aunque te silencies en la llamada. Documentos puede sincronizarse con iCloud.").foregroundStyle(.secondary)
        }.disabled(m.phase != 0)
    }
    var editor:some View{
        TextEditor(text:$m.terms).padding(5).overlay(RoundedRectangle(cornerRadius:6).stroke(.gray.opacity(0.4))).onChange(of:m.terms){_,v in if v.count>32767{m.terms=String(v.prefix(32767))}}
    }
    var textPanel:some View{
        VStack(alignment:.leading,spacing:12){
            Picker("Idioma",selection:$m.language){Text("Español").tag("es");Text("Inglés").tag("en");Text("Portugués").tag("pt");Text("Automático").tag("auto")}
            Picker("Modelo",selection:$m.high){Text("Alta · Large v3 Turbo (Metal)").tag(true);Text("Liviana · Base (CPU)").tag(false)}
            HStack{Text("Vocabulario").bold();Spacer();Button("Ampliar"){large=true}}
            editor
            Text("Separá los términos con comas o saltos de línea. Poné primero los más importantes.").foregroundStyle(.secondary)
            Button("Volver a transcribir",action:m.recover)
        }.disabled(m.phase != 0).sheet(isPresented:$large){
            VStack{editor;HStack{Text("\(m.terms.count) / 32.767 caracteres");Spacer();Button("Listo"){large=false}}}.padding().frame(width:540,height:380)
        }
    }
    var window:some View{
        VStack(alignment:.leading,spacing:14){
            Toggle("Siempre visible",isOn:$m.pinned)
            Toggle("Controles integrados",isOn:$m.integrated)
            Toggle("Iniciar con macOS",isOn:Binding(get:{m.login},set:m.setLogin))
            Toggle("Iniciar en la barra de menús",isOn:$m.hiddenStart)
            HStack{Slider(value:$m.opacity,in:0.25...1){Text("Opacidad")}.onChange(of:m.opacity){_,n in m.delegate?.panel.alphaValue=n};Text("\(Int(100*m.opacity)) %")}
            Divider()
            Text("Arrastrá el reloj para mover la barra. La X oculta la app. Para recuperarla, usá el ícono de VozLocal en la barra de menús.").foregroundStyle(.secondary)
            Button("Vincular con Chrome y mostrar carpeta"){m.delegate?.link()}
        }
    }
}

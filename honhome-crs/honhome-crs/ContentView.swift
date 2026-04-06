import SwiftUI
import CoreMIDI

var globalColorUpdate: ((UInt8) -> Void)?

struct ContentView: View {

    @State private var backgroundColor: Color = .black  // 默认为黑色背景
    @State private var transitionDuration: Double = 2.0  // 渐变时间
    @State private var screenSize: CGSize = .zero  // 记录屏幕尺寸

    var body: some View {
        ZStack {
            // 显示背景颜色
            backgroundColor
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .onAppear {
            self.setupMIDI()
        }
        .background(GeometryReader { geometry in
            Color.clear.onAppear {
                screenSize = geometry.size  // 获取屏幕的尺寸
            }
        })
    }

    // 设置MIDI
    func setupMIDI() {
        var midiClient = MIDIClientRef()
        var inputPort = MIDIPortRef()

        // 将更新颜色的逻辑赋值给全局变量
        globalColorUpdate = { midiNote in
            DispatchQueue.main.async {
                withAnimation(.easeInOut(duration: self.transitionDuration)) {
                    self.setColorBasedOnMidiNote(midiNote)
                }
            }
        }

        // 创建 MIDI 客户端
        MIDIClientCreate("MIDI Client" as CFString, nil, nil, &midiClient)

        // 使用闭包作为回调，不捕获任何上下文
        MIDIInputPortCreate(midiClient, "Input Port" as CFString, { (packetListPointer, srcConnRefCon, destConnRefCon) in
            let packetList = packetListPointer.pointee
            var packet: MIDIPacket = packetList.packet

            for _ in 0..<packetList.numPackets {
                let midiStatus = packet.data.0
                let midiNote = packet.data.1

                if midiStatus == 0x90 { // Note On 消息
                    print("收到 Note On 消息: 音符 \(midiNote)")

                    // 使用全局函数更新颜色
                    if let updateColor = globalColorUpdate {
                        updateColor(midiNote)
                    }
                }

                packet = MIDIPacketNext(&packet).pointee
            }
        }, nil, &inputPort)

        // 枚举所有的 MIDI 设备
        let sourceCount = MIDIGetNumberOfSources()
        for i in 0..<sourceCount {
            let src = MIDIGetSource(i)
            MIDIPortConnectSource(inputPort, src, nil)
            print("连接到 MIDI 设备: \(src)")
        }
    }

    // 根据 MIDI 音符设置背景颜色，并基于音符音高设置颜色饱和度
    func setColorBasedOnMidiNote(_ midiNote: UInt8) {
        let lowestNote: UInt8 = 21  // A0
        let highestNote: UInt8 = 108  // C8

        // 如果按下了低于A2(33)的按键，则显示黑色或更深的颜色
        if midiNote < 33 {
            // 根据音符音高，显示更深的颜色，最左侧按键为最黑
            let normalizedValue = CGFloat(midiNote - lowestNote) / CGFloat(33 - lowestNote)
            let deepColor = Color.black.opacity(1 - normalizedValue)
            self.backgroundColor = deepColor
            return
        }

        // 检查是否按下的是黑键（C#, D#, F#, G#, A#）
        let noteInOctave = midiNote % 12
        let isBlackKey = (noteInOctave == 1 || noteInOctave == 3 || noteInOctave == 6 || noteInOctave == 8 || noteInOctave == 10)

        if isBlackKey {
            // 如果按下的是黑键，背景变为黑色
            self.backgroundColor = .black
        } else {
            var baseColor: Color = .white

            // 根据音符的音高设定基础颜色
            switch midiNote % 12 {
            case 0: baseColor = .red       // C 音 -> 红色
            case 2: baseColor = .orange    // D 音 -> 橙色
            case 4: baseColor = .yellow    // E 音 -> 黄色
            case 5: baseColor = .green     // F 音 -> 绿色
            case 7: baseColor = .blue      // G 音 -> 蓝色
            case 9: baseColor = .cyan      // A 音 -> 靛色
            case 11: baseColor = .purple   // B 音 -> 紫色
            default: baseColor = .white    // 默认白色
            }

            // 计算音高与饱和度的关系，最低音33（A2）到最高音72（C5）
            let lowestPlayableNote: UInt8 = 33  // A2
            let highestPlayableNote: UInt8 = 72  // C5
            let normalizedValue = CGFloat(midiNote - lowestPlayableNote) / CGFloat(highestPlayableNote - lowestPlayableNote)

            // 调整颜色的饱和度，最高音饱和度最高
            let saturatedColor = baseColor.opacity(Double(normalizedValue))
            self.backgroundColor = saturatedColor
        }
    }
}

struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView()
    }
}

# Looper 🎸🔁

Um **looper ao vivo** nativo para iPhone (e iPad), inspirado no Loopy Pro — versão
**v1 enxuta, porém sólida e de baixa latência**. Feito em **Swift + SwiftUI + AVAudioEngine**.

> Este é um *ponto de partida funcional*, não uma cópia do Loopy Pro. Foca no coração do
> looping para tocar ao vivo. Veja o [Roadmap](#roadmap) para o que ficou de fora.

## O que o v1 faz

- **Gravar + overdub** com camadas, em múltiplas pistas (6 "color rings" táteis).
- **Overdub sem emendas**: cada pista é um buffer em loop que é mexido "ao vivo".
- **Undo** da última camada e **limpar** pista.
- **Metrônomo** com BPM e número de compassos configuráveis + **Tap Tempo**.
- **Quantização por fase**: o áudio gravado é posicionado no ponto certo do compasso,
  com **compensação de latência** (entrada + saída + buffer) para os overdubs ficarem
  alinhados — essencial ao vivo.
- **Mute e volume** independentes por pista; anel de progresso mostrando o compasso.

Todas as pistas e o metrônomo compartilham **exatamente o mesmo comprimento de loop**
(`BPM × compassos`), o que mantém tudo em sincronia perfeita.

## Como compilar e rodar no seu iPhone

> Requer um **Mac com Xcode 16 ou superior** (o projeto usa o formato de "grupos
> sincronizados" do Xcode 16). Não precisa de conta Apple Developer paga.

1. **Abra** `Looper.xcodeproj` no Xcode.
2. Selecione o target **Looper** → aba **Signing & Capabilities**:
   - Em **Team**, escolha seu **Apple ID pessoal** (adicione em *Xcode → Settings →
     Accounts* se necessário).
   - Troque o **Bundle Identifier** `com.example.Looper` por algo único, ex.:
     `com.seunome.Looper`.
   - Clique em **+ Capability** e adicione **Background Modes**, marcando **Audio,
     AirPlay, and Picture in Picture** (mantém o áudio rodando com a tela bloqueada).
     *Obs.: o projeto já tenta habilitar isso via build settings, mas confirme aqui.*
3. Conecte o iPhone via cabo, selecione-o como destino e clique em **Run** (▶).
4. No iPhone, confie no perfil em **Ajustes → Geral → Gerenciamento de VPN e
   dispositivo → (seu Apple ID) → Confiar**.
5. Conceda a permissão de **microfone** quando o app pedir.

### Limitações do "free provisioning" (conta Apple ID grátis)

- O app **expira em ~7 dias** — basta reabrir o Xcode e dar **Run** de novo para renovar.
- Limite de **3 apps** instalados por Apple ID grátis.
- Sem recursos que exigem conta paga (push, alguns entitlements). O Background Audio
  funciona.

### Plano B (se o projeto não abrir no seu Xcode)

Se sua versão do Xcode for anterior à 16, o `project.pbxproj` pode não abrir. Nesse caso:

1. No Xcode: **File → New → Project → iOS → App** (Interface: **SwiftUI**, Language: **Swift**).
2. Apague o `ContentView.swift` gerado e **arraste a pasta `Looper/`** deste repositório
   para dentro do projeto (marque *Copy items if needed* e *Create groups*).
3. Em **Signing & Capabilities**, adicione **Background Modes → Audio** e, em **Info**,
   inclua a chave **Privacy - Microphone Usage Description**.
4. Rode no device.

## Como testar (roteiro)

1. Defina **BPM** (ex.: 100) e **Compassos** (ex.: 4). Toque em **Iniciar**.
2. Com o **metrônomo** ligado, ouça o click estável.
3. Toque **REC** numa pista e toque algo; toque **REC** de novo para parar — a pista
   passa a tocar em loop.
4. Toque **DUB** (mesma pista) e adicione uma camada por cima — deve ficar alinhada.
5. Grave uma **segunda pista** tocando junto. Ajuste **mute/volume** de cada uma.
6. **Undo** remove a última camada; **lixeira** limpa a pista.

### Ajuste fino de latência

A compensação de latência usa um valor padrão calculado da sessão de áudio. Se os
overdubs soarem "adiantados" ou "atrasados", ajuste `latencyCompensationFrames` em
`Looper/Audio/AudioEngine.swift`. Para tocar ao vivo (violão + voz), recomenda-se uma
**interface de áudio USB-C *class-compliant*** e fones — o microfone interno serve para
testes.

## Arquitetura

```
LooperApp ─ ContentView
              ├─ TransportBarView   (BPM, compassos, tap tempo, metrônomo)
              └─ TrackTileView × N  (anel de progresso + REC/DUB, mute, undo, volume)

LooperState (ObservableObject, @MainActor)  ← a UI fala só com isto
   ├─ Transport      (BPM, compassos, comprimento do loop, playhead)
   ├─ [LoopTrack]    (buffer em loop + AVAudioPlayerNode, undo, mute, volume)
   └─ LooperEngine   (AVAudioEngine: sessão, grafo, relógio mestre, gravação)
```

Pontos-chave de áudio (`Looper/Audio/AudioEngine.swift`):

- `AVAudioSession` em `.playAndRecord` / `.measurement`, buffer de E/S ~5 ms.
- Relógio mestre em **amostras**: a 1ª captura do microfone define a fase 0 do loop.
- Gravação = somar o áudio convertido no buffer da pista, na **fase correta** do loop,
  com a compensação de latência subtraída.
- Como o `AVAudioPlayerNode` toca o buffer em `.loops` e lê a memória a cada volta,
  mexer no buffer "ao vivo" produz overdub sem reagendar (sem emendas).

## Roadmap (fora do v1)

Exportar áudio/stems · pedal/controlador **MIDI** · efeitos **AUv3** ·
**time-stretch / pitch-shift** · **Ableton Link** · detecção automática de tempo ·
canvas de UI customizável · cenas/partes da música · adicionar/remover pistas em tempo real.

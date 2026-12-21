# Validação local Web/WASM — 20/12/2026

## Ambiente e resultado

- Build Flutter Web release: `E:\temp\finamind-ocr-web-build`.
- Servidor estático Node isolado em `127.0.0.1:8766`; script temporário em `E:\temp\finamind-preview-server.mjs`, fora do repositório.
- Microsoft Edge headless 159.0.4402.72, em BrowserContext novo e isolado. O armazenamento web começou vazio; não foi usado perfil pessoal.
- A primeira abertura terminou no Panorama vazio, que oferece carregar exemplos fictícios. A captura revisada está em [`../screenshots/first-run-demo-entry.png`](../screenshots/first-run-demo-entry.png).
- A captura foi feita após aguardar 35 s. O app já mostrava o conteúdo depois do limite de timeout de 30 s do `AppStartupGate`, o que confirma que a inicialização concluiu sem cair no estado de falha. A tela de progresso ainda foi observada aos 12 s numa execução anterior; não foi medido o instante exato em que o Panorama apareceu.
- O protocolo de captura não registrou `Runtime.exceptionThrown` nem entradas `Log` de nível `error`. O corpo textual do DOM ficou vazio por usar renderização Flutter/canvas; a inspeção visual do PNG confirmou os rótulos e o CTA.

## Arquivos do servidor

Quatro pedidos concorrentes feitos com `fetch` retornaram HTTP 200:

| Caminho | Bytes |
|---|---:|
| `/` | 1.599 |
| `/main.dart.js` | 5.671.843 |
| `/sqlite3.wasm` | 748.686 |
| `/drift_worker.js` | 373.629 |

## Teste focado da demonstração

`E:\dev\flutter\bin\flutter.bat test --no-pub test/screens_smoke_test.dart --plain-name "telas vazias oferecem carregar dados de exemplo"` passou com **1 teste e 0 falhas**. O caso toca o CTA, confirma a carga do perfil separado e verifica que os lançamentos fictícios aparecem. Naquela execução anterior à identidade Dart separada para o demo, o Drift imprimiu o aviso de múltiplas instâncias `AppDatabase`; a investigação posterior está descrita abaixo.

## Rechecagem do Flutter debug no Edge

Em 20/12/2026, a execução `flutter run --no-pub -d edge --web-port 8773 --verbose`, com diretório de build isolado `D:\Projects Software Engeering\_finamind-debug-build`, abriu o dashboard no Edge. O banner confirmou o modo demonstração e a captura visual mostrou saldo, receitas, despesas e gráficos. Depois de Ctrl+R, a página passou por canvas branco e pela tela “Iniciando o FinaMind...”; cerca de 35 s após a recarga, o mesmo dashboard e os mesmos valores voltaram. Não houve perda aparente do perfil demo.

Essa execução prova que o fluxo debug pode renderizar e que o demo sobrevive a uma recarga, mas também reproduz demora de inicialização perceptível. Ela não identifica se o atraso está no carregamento DDC/DWDS, SQLite WASM/IndexedDB ou queries do dashboard. O log registrou o fallback do armazenamento compartilhado IndexedDB; não foi feita instrumentação de tempo por etapa. A janela/servidor `8773` permaneceu abertos após a observação.

O servidor Dart antigo em `127.0.0.1:8767` continuou sem responder dentro de 4 s; sua causa não foi identificada. Android, câmera/galeria e sincronização Supabase também não foram validados aqui.

### Instrumentação de inicialização no DDC

Uma nova sessão debug isolada em `127.0.0.1:8774` terminou de compilar, estabeleceu DWDS e abriu o Panorama vazio com o convite para carregar o demo. O DevTools mostrou 3.153 scripts DDC carregados e nenhum erro JavaScript. As medições `[finamind-startup]` foram:

| Etapa | Duração |
|---|---:|
| Locale pt-BR | 875 ms |
| Banco local principal | 3.829 ms |
| Banco de demonstração | 684 ms |
| Restauração do perfil | 24 ms |
| Consultas iniciais do Panorama | 7.528 ms |

As etapas instrumentadas somam cerca de 12,9 s depois de iniciar a aplicação; não incluem a duração do carregamento dos módulos DDC nem o tempo até o primeiro quadro. Assim, as medições ajudam a localizar trabalho do Drift e do dashboard, mas não explicam sozinhas os ~35 s vistos na recarga de `8773`. O aviso de múltiplas instâncias `AppDatabase` observado naquela sessão foi rastreado ao contador por `runtimeType` em Drift 2.35.1. Os bancos principal e demo usam executores/nome distintos; `DemoDatabase` agora tem identidade de tipo própria. Os testes focados de provider e tela passaram sem o alerta entre esses dois bancos. Não houve erro JS na sessão observada. O CTA do demo ficou visível; não foi registrada nesta sessão uma carga confirmada do demo via clique.

Os testes focados `app_startup_gate_test.dart`, `startup_timing_test.dart`, `demo_data_test.dart` e `screens_smoke_test.dart` passaram com **39 testes e 0 falhas** em 3min57s. Os casos cobrem o gate de inicialização, a instrumentação, a carga de lista no demo e os fluxos de telas.

### Paralelização das leituras do Panorama

O código da sessão medida aguardava cada leitura do Drift antes de iniciar a seguinte. Foi adicionado um teste com futuros atrasados: antes da alteração, ele falhou porque o pico foi uma leitura ativa; depois, as leituras independentes passaram a iniciar juntas com `Future.wait`. `providers_test.dart`, `screens_smoke_test.dart` e `demo_data_test.dart` passaram com **37 testes e 0 falhas** em 1min19s. A marca de 7.528 ms acima pertence ao código anterior; a nova duração em Web/WASM ainda não foi medida e permanece como tarefa aberta.

### Repetição da medição DDC após agregação do saldo

Em 20/12/2026, o checkout atual foi copiado para `E:\temp\finamind-web-debug-measure-20261220`; o `pubspec.lock` original foi usado na cópia. `flutter run --no-pub -d web-server --web-port 8877 --web-hostname 127.0.0.1 --verbose` compilou e conectou em `383,6 s`. No Edge, o primeiro acesso carregou 3.153 scripts DDC e finalmente mostrou o Panorama vazio/CTA do demo. O console registrou: locale `2.228 ms`, banco principal `24.395 ms`, banco demo `1.584 ms`, restauração `20 ms` e `dashboard.queries` `11.133 ms`.

A medição cobre uma sessão inicial com perfil/origem novos; não é média e não separa rede, execução DDC e tempo até o primeiro quadro. O console mostrou o aviso Drift ao construir `AppDatabase` em `main()` e fallback para IndexedDB compartilhado por falta de SharedArrayBuffer/recursos de worker; não mostrou erro JavaScript na inspeção. A origem 8877 foi encerrada após a observação. Depois, o contador Drift por tipo foi confirmado na fonte 2.35.1; `DemoDatabase` passou a ser um subtipo próprio, e os testes de provider e tela passaram sem o alerta para os dois bancos legítimos. Isso não explica a demora anterior de ~35 s em reload debug; release segue sendo o caminho validado para abrir o app localmente.
## Limites desta evidência

O build release foi validado em Edge isolado e a sessão Flutter debug foi validada visualmente na janela local. Nenhuma dessas verificações cobre Android, câmera/galeria nem sincronização Supabase. A janela pessoal do Edge não foi usada para a verificação release isolada.

### Comparação CDP do servidor DDC e do build release

Em 20/12/2026, um Edge remoto de teste com cache e armazenamento de origem limpos foi usado para medir os listeners DDC (`8774`) e release (`8876`). No DDC, `performance.getEntriesByType('resource')` atingiu o limite de 250 entradas retidas; `document.scripts.length` chegou a 2.582 após 60 s, enquanto o documento ainda não tinha `flt-glass-pane`. Depois de 120 s, continuava sem raiz Flutter/canvas. Não houve falha HTTP nem exceção capturada do código FinaMind. O primeiro probe em perfil com dados existentes mediu aparecimento de raiz entre 72 e 118 s, mas não quadro útil: a tela estava num estado de erro e a extensão Web Highlights cobria o conteúdo.

No mesmo Edge/contexto de teste, o build release em `8876` criou `flt-glass-pane` e canvas em **4,8 s**. A extensão Web Highlights estava ativa no contexto, gerou sua própria exceção React (`chrome-extension://...`) e cobriu a janela com popup; capturas mostraram o Panorama vazio e CTA de demo por baixo da sobreposição. O perfil de teste usava storage separado; nenhum banco financeiro real foi tocado.

Isso mostra a diferença entre a carga modular DDC e o release, mas não prova o tempo do primeiro quadro DDC nem identifica o módulo que impede o `main()`. A contagem de scripts não equivale a módulos executados e o limite da Performance API descarta entradas antigas. O teste de debug deve ser repetido com uma sessão sem extensões e o primeiro quadro precisa ser medido por pixels/renderização, não apenas pelo elemento `flt-glass-pane`.

### Sessão persistente antiga em `8774`

Em nova inspeção no Edge local, o DevTools ainda estava conectado ao listener `8774` (PID 19268), iniciado por `flutter run --no-pub -d web-server --web-port 8774 --verbose`. O console mostra o código anterior que instancia `AppDatabase` duas vezes, então esse processo não contém a correção posterior `DemoDatabase` e não representa o checkout atualizado. O mesmo console tem a asserção do Flutter Web `Trying to render a disposed EngineFlutterView` associada ao ciclo de hot restart. Essa observação não permite atribuir a exceção a uma abertura fria do app nem explica a demora de ~35 s; a sessão e o listener foram preservados. A próxima medida precisa usar build/checkout atual, uma única aba sem extensão e recarga fria, separando tempo até `main()`, inicialização e primeiro quadro.

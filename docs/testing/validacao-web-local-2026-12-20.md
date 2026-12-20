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

`E:\dev\flutter\bin\flutter.bat test --no-pub test/screens_smoke_test.dart --plain-name "telas vazias oferecem carregar dados de exemplo"` passou com **1 teste e 0 falhas**. O caso toca o CTA, confirma a carga do perfil separado e verifica que os lançamentos fictícios aparecem. O Drift imprimiu o aviso conhecido de múltiplas instâncias `AppDatabase` no executor de teste; isso não falhou o caso.

## Limites desta evidência

Isso valida somente o build release local em Edge isolado. Não valida `flutter run`/debug, a sessão pessoal do Edge, Android, câmera/galeria nem sincronização Supabase. O servidor Dart antigo em `127.0.0.1:8767` continuou sem responder dentro de 4 s; sua causa não foi identificada.

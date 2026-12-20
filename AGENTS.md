# Regras para agentes — FinaMind

Leia este arquivo e `docs/arquitetura-e-orientacoes.md` antes de alterar código. Para mudanças em banco, leia também `docs/testing/regra-obrigatoria-de-testes.md` e os testes da área.

## Regras de trabalho

1. **Inspecione antes de editar.** Confirme o comportamento atual no código e nos testes; descreva o resultado observável esperado e mantenha cada tarefa pequena.
2. **Proteja o trabalho local.** Esta cópia não tem metadados `.git`. Não use comandos Git que alterem arquivos nem presuma que existe uma forma local de reverter. Preserve `pubspec.lock` e dados do usuário.
3. **Siga a arquitetura vigente.** Flutter/Dart é a interface multiplataforma; Riverpod fornece estado e injeção; GoRouter controla rotas; Drift/SQLite é o armazenamento local. Supabase é opcional. Não introduza outro backend, banco ou framework sem registrar a decisão e seu custo.
4. **Teste antes de corrigir.** Para cada defeito funcional, acrescente um teste que reproduza o comportamento e confirme que falha pela razão certa; implemente o menor ajuste; repita o teste e rode os verificadores da camada. Para falhas de inicialização, tenha um teste de bootstrap/integração além de testes unitários.
5. **Não declare cobertura sem medir.** Rode `flutter test --coverage` quando a tarefa exigir cobertura, registre o relatório e separe cobertura estrutural de comportamento. Não adote nem reporte os números dos projetos vizinhos como se fossem deste app. O objetivo inicial é estabelecer uma linha de base confiável e eliminar código ativo sem teste; metas percentuais serão decididas com evidência.
6. **Sem falhas silenciosas.** Erros de banco, rede opcional, sincronização e exportação devem resultar em estado ou mensagem compreensível em pt-BR. A tela de inicialização precisa expor carregamento e erro, não ficar vazia indefinidamente.
7. **Preserve dados financeiros.** Valores monetários são centavos inteiros. Migrações Drift precisam preservar bancos existentes, ter teste de migração e manter operações críticas transacionais. Nunca apague banco, preferências ou dados de perfil para “corrigir” inicialização.
8. **Segredos e privacidade.** Não grave credenciais Supabase em código, logs, testes ou assets. Valide configuração ausente e trate a nuvem como opcional. Não envie mensagens a terceiros nem publique alterações sem autorização explícita.
9. **Verifique o resultado inteiro.** Rode análise, testes ou build apropriados ao escopo; leia a saída e corrija regressões introduzidas. Se um comando ficar bloqueado ou não terminar, registre isso sem afirmar sucesso.
10. **Documentação viva e diffs pequenos.** Atualize arquitetura, README e `TAREFAS.md` quando o comportamento ou a direção técnica mudar. Não misture redesign, migração de arquitetura e correções de defeito num único diff.
11. **Comunicação.** Trabalhe em português claro; explique o que já funciona, o que falhou e o próximo passo sem exigir que o usuário interprete logs.

## Verificações usuais

```powershell
flutter analyze
flutter test
flutter test --coverage
dart run build_runner build --delete-conflicting-outputs
flutter build web --release
flutter build apk --debug
```

Rode apenas os comandos relevantes à tarefa. Não execute dois builds Flutter concorrentes. `build/`, `.dart_tool/` e código Drift gerado não são fonte de verdade; não edite `lib/data/database.g.dart` manualmente.

## Git

Antes de qualquer commit ou push, localize e confirme o repositório Git correto, leia `git status`, `git diff` e `git diff --cached`, além de `docs/git-commits-akita.md`. Prepare somente arquivos da tarefa, nunca use `git add -A`, valide os testes focados e revise o staged diff. Não crie commits nesta cópia sem `.git`; localize o checkout existente. Para publicar, confirme que o remoto é `Hackman117/Gerenciador-Financeiro-` e não o repositório de treinos.

## Pesquisa e reuso open source

Antes de criar uma função, ampliar uma existente ou adicionar dependência, procure projetos open source que resolvam o mesmo problema e registre evidências em docs/pesquisa-open-source.md. Compare adequação funcional, atividade/manutenção, licença e avisos, segurança, dependências, testes, compatibilidade com Flutter/Dart/Drift e custo de adaptação. Estrelas e popularidade não substituem evidência. Não copie código nem adicione pacote antes de revisar licença, origem, manutenção, segurança e compatibilidade. Inspecione código baixado antes de executá-lo; se a procedência/licença não estiver clara, use a ideia comportamental e implemente de forma independente. Reavalie quando o escopo ou a stack mudar.

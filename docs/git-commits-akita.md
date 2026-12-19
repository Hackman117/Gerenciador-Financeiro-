# Commits e push do FinaMind

Convenção local para manter um histórico Git revisável. O formato é inspirado em práticas públicas de organização de commits; os limites e comandos abaixo são decisões deste projeto.

## Unidade de mudança e mensagem

- Um commit deve representar uma intenção coerente, compilar e passar os testes focados.
- Separe implementação, refatoração incidental e formatação quando forem intenções diferentes.
- Use assunto imperativo em inglês, com até 50 caracteres, sem ponto final. Escreva o corpo em português, explique o motivo e limites em linhas de até 72 colunas.
- Não use mensagens vagas como `update`, `fix` ou `wip`.

Exemplo:

```text
Add isolated demo database

O modo de demonstração deixa de limpar o banco financeiro local. Os exemplos
passam a usar armazenamento descartável, preservando contas e preferências
reais quando a pessoa sai da demonstração.

Refs: TAREFAS.md
```

## Antes de preparar um commit

```powershell
git status --short
git diff
git diff --cached
```

Leia o diff completo, confirme autoria, arquivos e finalidade. Prepare somente arquivos pertencentes a esta tarefa; não use `git add -A`. Verifique que não entram `build/`, `.dart_tool/`, `local.properties`, chaves, exports ou dados financeiros. Se o checkout não tiver `.git`, não inicialize Git nem crie outro histórico no lugar: localize o checkout correto.

## Testes e validação

- Rode primeiro os testes focados do comportamento alterado e análise aplicável.
- Antes do push, confirme que o staged diff pertence à tarefa e registre a saída dos verificadores.
- Nunca marque testes de navegador, WASM ou aparelho como aprovados usando somente `flutter test`.
- Não faça commit com testes focados falhando; relate o bloqueio e preserve o diff para revisão.

## Remoto e publicação

1. Confira `git remote -v`, branch atual, `git status`, `git diff` e `git diff --cached`.
2. Confirme que o destino é o repositório financeiro `Hackman117/Gerenciador-Financeiro-`; não use por engano o remoto `gerenciador-de-treinos`.
3. Use a chave/alias SSH já configurados localmente. Nunca imprima, copie ou versione chave privada; não grave tokens em arquivo do projeto.
4. Confirme que os commits publicados contêm apenas a tarefa e que o teste focado passou; então faça push da branch esperada.

Não use `git push --force`, `reset --hard`, `clean -fdx` ou reescrita de histórico publicado. Se o remoto, branch ou identidade SSH não puder ser confirmado, pare antes de publicar e informe o dado ausente.

# ADR 0011: Compatível com GitHub Copilot e Claude Code

- Status: aceita
- Camada: 0
- Registrada em: 28/12/2026

## Contexto

O time usa as duas ferramentas no VS Code.

## Decisão

Os arquivos compartilhados são `AGENTS.md`, `.claude/skills/<nome>/SKILL.md` e `.mcp.json` na raiz. Agents e regras por caminho ficam em pastas de cada ferramenta.

## Por quê

Um conjunto de arquivos lido pelas duas evita manter duas versões da mesma orientação.

## Consequências

Verificado em 28/12/2026 na documentação, não no ambiente do time. Confirmar versões, política corporativa e se o Claude Code é permitido em repositórios da empresa.

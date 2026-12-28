# Como mapear as capacidades de uma tecnologia

Resultado: a lista `capacidades` e a lista `fora_da_lista` no `technology.yaml`. É o backlog de construção daquela tecnologia.

Antes, siga `mapear-sub-recursos.md`: a lista bruta depende deles.

## Passo a passo

1. **Levantar a lista bruta** nas fontes oficiais do domínio, na ordem em que aparecem no `domain.yaml`:
   - operações da API;
   - criar, alterar e remover para cada sub-recurso;
   - recursos do serviço descritos na documentação.
2. **Agrupar pela intenção de quem pede.** Uma capacidade não é uma chamada de API. "Adicionar URL" mexe em listener, regra, backend pool e configuração HTTP, mas para quem pede é uma coisa só.
3. **Separar o que não é capacidade.** Leitura que já é do discovery, item sem configuração e o que é de outro time vão para `fora_da_lista`, com o motivo.
4. **Dar nome no formato verbo-objeto**, como `remover-url`.
5. **Citar a fonte.** Sem fonte, não entra.
6. **Marcar o status** como `a_confirmar`. Só o time muda para `planejada`.
7. **Conferir a cobertura.** Todo sub-recurso aparece em ao menos uma capacidade, e toda operação da API está coberta ou em `fora_da_lista`.

## Teste rápido do agrupamento

- Alguém pediria isso sozinho? Se não, é parte de outra capacidade.
- Dá para conferir e desfazer de uma vez? Se não, são duas.
- O nome precisa de "e"? Provavelmente são duas.

## Status

| Status | Significa | Tem pasta? |
|---|---|---|
| `a_confirmar` | Veio da documentação, falta o time validar | Não |
| `planejada` | O time quer construir | Não |
| `em_construcao` | Tem `contract.yaml` em rascunho | Sim |
| `habilitada` | Tem `contract.yaml` definido | Sim |

A ordem de construção ainda não é tratada aqui. A documentação diz o que é possível, não o que vale a pena primeiro.

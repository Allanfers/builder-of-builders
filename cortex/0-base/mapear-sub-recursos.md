# Como encontrar os sub-recursos de uma tecnologia

Faça antes de `mapear-capacidades.md`. Resultado: `sub_recursos` e `sub_recursos_pendentes` no `technology.yaml`.

## Passo a passo

1. **Abrir a especificação do recurso** nas fontes oficiais do domínio, na ordem do `domain.yaml`. Anotar a versão.
2. **Procurar candidatos em dois lugares.** Um só não basta:
   - **Tipos filhos:** o tipo aparece pendurado no pai, como `virtualNetworks/subnets`.
   - **Listas dentro do recurso** em que cada item tem nome e identificador próprios, como `httpListeners`.
3. **Tirar o que não é sub-recurso:**
   - item que só traz o identificador de outro recurso: é uma referência;
   - item sem nome próprio: é um campo;
   - item que pertence a outra tecnologia e só aparece expandido, como as regras do NSG dentro da subnet.
4. **Parar no primeiro nível.** O que está dentro de um sub-recurso, como as delegações da subnet, vira campo do tipo lista.
5. **Decidir cada um:**
   - entra em `sub_recursos` se alguma capacidade precisa dele ou se uma mudança nele deve gerar drift;
   - senão, vai para `sub_recursos_pendentes`, com decisão e motivo.
6. **Conferir a conta:** candidatos = modelados + pendentes. Se não fechar, algo foi esquecido.
7. **Voltar aqui depois de mapear as capacidades.** Uma capacidade pode exigir um pendente.

## Exemplos conferidos na documentação da Azure

| Tecnologia | Tipos filhos | Listas com nome e identificador |
|---|---|---|
| VNet | subnet e peering | os mesmos dois |
| Application Gateway | conexão de private endpoint | 25, com o tipo filho |
| Load Balancer | nenhum na parte consultada | 7 |

Olhando só os tipos filhos, o Application Gateway pareceria ter um sub-recurso só.

Cuidado com listas cujo item não tem nome, como `customErrorConfigurations`: são campo, não sub-recurso.

## Fora da Azure

A documentação muda, as perguntas não: tem identidade própria? Existe sem o pai? Se tem identidade e não existe sem o pai, é sub-recurso.

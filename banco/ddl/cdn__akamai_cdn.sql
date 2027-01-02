-- Gerado das definições por cortex_banco.py. Não edite: mude a definição e gere de novo.

create table tb_cdn__akamai_cdn__base_execucoes (
  `id` varchar(128) not null comment 'Único. Data e hora em UTC mais a capacidade.',
  `capacidade` varchar(64) not null comment 'Nome da capacidade no córtex.',
  `ambiente` varchar(16) not null comment 'Igual ao dos recursos.',
  `escopo` varchar(512) not null comment 'Igual ao dos recursos.',
  `id_raiz` varchar(512) not null comment 'O recurso principal que a execução altera.',
  `solicitante` varchar(80) not null comment 'Quem pediu.',
  `informado_por` varchar(80) comment 'Quem informou o dado de outro time.',
  `trabalho_awx` bigint comment 'Número da execução na plataforma.',
  `inicio` datetime(6) not null comment 'Em UTC.',
  `fim` datetime(6) comment 'Em UTC. Vazio enquanto está em andamento.',
  `resultado` varchar(32) not null check (`resultado` in ('em_andamento', 'aplicado', 'sem_mudanca', 'desfeito', 'recusado', 'interrompido')) comment 'Interrompido é fechado por uma pessoa, quando a execução parou no meio.',
  `motivo` text comment 'Por que foi recusada, desfeita ou não mudou nada.',
  `entradas` json not null comment 'O que foi pedido.',
  `mudancas` json not null comment 'O que muda, item a item.',
  `copia_de_antes` json not null comment 'O recurso inteiro antes da mudança. Gravada antes de mudar.',
  `copia_de_depois` json comment 'O recurso inteiro depois de conferido.',
  `estado_gravado_em` datetime(6) comment 'Quando o resultado entrou nas tabelas de estado.',
  primary key (id),
  index por_raiz (id_raiz),
  trava char(64) as (if(resultado = 'em_andamento', sha2(id_raiz, 256), null)) stored comment 'Impede duas execuções abertas na mesma raiz',
  unique key uma_por_raiz (trava),
  check (solicitante <> '')
) comment 'Cada execução de capacidade, com a cópia de antes. Só aceita uma em andamento por raiz. Terminada, não muda mais.';

create table tb_cdn__akamai_cdn__base_drift_esperado (
  `tabela` varchar(64) not null comment 'Tabela do recurso.',
  `id_recurso` varchar(512) not null comment 'Recurso ou sub-recurso.',
  `campo` varchar(64) not null comment 'Um dos campos de drift.comparar.',
  `escopo` varchar(512) not null comment 'Igual ao dos recursos.',
  `id_raiz` varchar(512) not null comment 'Igual ao dos recursos.',
  `valor` json comment 'Valor esperado.',
  `execucao` varchar(128) comment 'Execução que definiu o valor. Vazio na carga inicial.',
  `desde` datetime(6) not null comment 'Em UTC.',
  primary key (tabela, id_recurso, campo),
  index por_raiz (id_raiz),
  index por_escopo (escopo)
) comment 'O que deveria existir, campo a campo. Uma execução só muda aqui o que ela mudou no ambiente.';

create table tb_cdn__akamai_cdn__base_drift_desvios (
  `tabela` varchar(64) not null comment 'Tabela do recurso.',
  `id_recurso` varchar(512) not null comment 'Recurso ou sub-recurso.',
  `escopo` varchar(512) not null comment 'Igual ao dos recursos.',
  `id_raiz` varchar(512) not null comment 'Igual ao dos recursos.',
  `tipo` varchar(32) not null check (`tipo` in ('alterado', 'removido', 'criado_por_fora')) comment 'O que aconteceu.',
  `campo` varchar(64) comment 'Só quando o tipo é alterado.',
  `esperado` json comment 'Valor esperado.',
  `encontrado` json comment 'Valor lido.',
  `visto_em` datetime(6) not null comment 'Em UTC.',
  `resolvido_em` datetime(6) comment 'Em UTC.',
  id bigint auto_increment primary key,
  aberto char(64) as (if(resolvido_em is null, sha2(concat_ws('|', tabela, id_recurso, coalesce(campo, '')), 256), null)) stored comment 'Impede o mesmo desvio aberto duas vezes',
  unique key um_aberto (aberto),
  index por_raiz (id_raiz),
  index por_escopo (escopo)
) comment 'O que está diferente do esperado. Ao ser resolvido, ganha data e continua na tabela.';

create table tb_cdn__akamai_cdn__base_historico (
  `tabela` varchar(64) not null comment 'Tabela do recurso.',
  `id_recurso` varchar(512) not null comment 'Recurso ou sub-recurso.',
  `id_raiz` varchar(512) not null comment 'Igual ao dos recursos.',
  `acao` varchar(32) not null check (`acao` in ('criado', 'alterado', 'removido', 'voltou', 'apagado')) comment 'O que aconteceu com a linha.',
  `antes` json comment 'Linha antes.',
  `depois` json comment 'Linha depois.',
  `quando` datetime(6) not null comment 'Em UTC.',
  id bigint auto_increment primary key,
  index por_recurso (id_recurso, quando),
  index por_raiz (id_raiz, quando)
) comment 'Toda mudança nas tabelas da tecnologia, gravada por trigger. Não aceita alteração nem exclusão.';

create trigger tb_cdn__akamai_cdn__base_historico__bu before update on tb_cdn__akamai_cdn__base_historico for each row
  signal sqlstate '45000' set message_text = 'O histórico não aceita alteração';

create trigger tb_cdn__akamai_cdn__base_historico__bd before delete on tb_cdn__akamai_cdn__base_historico for each row
  signal sqlstate '45000' set message_text = 'O histórico não aceita exclusão';

create trigger tb_cdn__akamai_cdn__base_execucoes__bd before delete on tb_cdn__akamai_cdn__base_execucoes for each row
  signal sqlstate '45000' set message_text = 'Execução não pode ser apagada';

create trigger tb_cdn__akamai_cdn__base_execucoes__bu before update on tb_cdn__akamai_cdn__base_execucoes for each row
  begin if old.resultado <> 'em_andamento' and (not (old.`id` <=> new.`id`) or not (old.`capacidade` <=> new.`capacidade`) or not (old.`ambiente` <=> new.`ambiente`) or not (old.`escopo` <=> new.`escopo`) or not (old.`id_raiz` <=> new.`id_raiz`) or not (old.`solicitante` <=> new.`solicitante`) or not (old.`informado_por` <=> new.`informado_por`) or not (old.`trabalho_awx` <=> new.`trabalho_awx`) or not (old.`inicio` <=> new.`inicio`) or not (old.`fim` <=> new.`fim`) or not (old.`resultado` <=> new.`resultado`) or not (old.`motivo` <=> new.`motivo`) or not (old.`entradas` <=> new.`entradas`) or not (old.`mudancas` <=> new.`mudancas`) or not (old.`copia_de_antes` <=> new.`copia_de_antes`) or not (old.`copia_de_depois` <=> new.`copia_de_depois`)) then signal sqlstate '45000' set message_text = 'Execução terminada não muda mais'; end if; end;

create table tb_cdn__akamai_cdn (
  `id_recurso` varchar(512) not null comment 'Único. Cada tecnologia diz como montar, em identificacao. Na Azure, é o Resource ID.',
  `dominio` varchar(64) not null comment 'Nome de um domínio existente.',
  `tecnologia` varchar(64) not null comment 'Nome de uma tecnologia existente.',
  `ambiente` varchar(16) not null comment 'Sigla do ambiente, como tst. Cada ambiente tem o próprio banco, com as mesmas tabelas.',
  `escopo` varchar(512) not null comment 'O que uma coleta lê de uma vez, como a assinatura, o projeto ou a conta. Uma coleta só altera linhas do escopo dela.',
  `id_raiz` varchar(512) not null comment 'id_recurso do recurso principal. Limite de uma execução, que só altera linhas da própria raiz.',
  `dono` text not null comment 'Quem responde pelo recurso.',
  `origem` varchar(32) not null check (`origem` in ('configurado', 'aprendido')) comment 'Só o que é configurado pode gerar drift.',
  `coletado_de` text not null comment 'Fonte da coleta, como resource_graph.',
  `visto_por_ultimo` datetime(6) not null comment 'Em UTC. Atualizado a cada coleta em que o recurso aparece.',
  `removido_em` datetime(6) comment 'Em UTC. Preenchido quando o recurso some. A linha nunca é apagada.',
  `status_drift` varchar(32) not null check (`status_drift` in ('sem_drift', 'com_drift', 'nao_avaliado')) comment 'Recurso com origem aprendido fica sempre nao_avaliado.',
  `nome` text not null comment 'Nome da propriedade. Fonte: papi GET /properties/{propertyId} > properties.items[].propertyName',
  `produto` text comment 'Produto contratado que a propriedade usa. Fonte: papi GET /properties/{propertyId} > properties.items[].productId',
  `versao_mais_recente` bigint not null comment 'Última versão gravada, ativa ou não. Fonte: papi GET /properties/{propertyId} > properties.items[].latestVersion',
  `versao_em_teste` bigint comment 'Versão ativa na rede STAGING. Fonte: papi GET /properties/{propertyId} > properties.items[].stagingVersion',
  `versao_em_producao` bigint comment 'Versão ativa na rede PRODUCTION. Fonte: papi GET /properties/{propertyId} > properties.items[].productionVersion',
  `tipo_de_hostnames` text comment 'TRADITIONAL guarda os hostnames na versão; HOSTNAME_BUCKET, fora dela. Fonte: papi GET /properties/{propertyId} > properties.items[].propertyType',
  primary key (id_recurso),
  index por_raiz (id_raiz),
  index por_escopo (escopo),
  foreign key (dominio, tecnologia) references tb_base__catalogo_tecnologias (dominio, nome),
  constraint tb_cdn__akamai_cdn_dela check (dominio = 'cdn' and tecnologia = 'akamai-cdn'),
  constraint tb_cdn__akamai_cdn_apr check (origem = 'configurado' or status_drift = 'nao_avaliado')
) comment 'Propriedade do Akamai Property Manager: as regras de entrega de um conjunto de hostnames.';
create trigger tb_cdn__akamai_cdn__ai after insert on tb_cdn__akamai_cdn for each row
  insert into tb_cdn__akamai_cdn__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_cdn__akamai_cdn', new.id_recurso, new.id_raiz, 'criado', null, json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'nome', new.`nome`, 'produto', new.`produto`, 'versao_mais_recente', new.`versao_mais_recente`, 'versao_em_teste', new.`versao_em_teste`, 'versao_em_producao', new.`versao_em_producao`, 'tipo_de_hostnames', new.`tipo_de_hostnames`), utc_timestamp(6));
create trigger tb_cdn__akamai_cdn__ad after delete on tb_cdn__akamai_cdn for each row
  insert into tb_cdn__akamai_cdn__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_cdn__akamai_cdn', old.id_recurso, old.id_raiz, 'apagado', json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'nome', old.`nome`, 'produto', old.`produto`, 'versao_mais_recente', old.`versao_mais_recente`, 'versao_em_teste', old.`versao_em_teste`, 'versao_em_producao', old.`versao_em_producao`, 'tipo_de_hostnames', old.`tipo_de_hostnames`), null, utc_timestamp(6));
create trigger tb_cdn__akamai_cdn__au after update on tb_cdn__akamai_cdn for each row
  insert into tb_cdn__akamai_cdn__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando)
  select 'tb_cdn__akamai_cdn', new.id_recurso, new.id_raiz,
    case when old.removido_em is null and new.removido_em is not null then 'removido'
         when old.removido_em is not null and new.removido_em is null then 'voltou' else 'alterado' end,
    json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'nome', old.`nome`, 'produto', old.`produto`, 'versao_mais_recente', old.`versao_mais_recente`, 'versao_em_teste', old.`versao_em_teste`, 'versao_em_producao', old.`versao_em_producao`, 'tipo_de_hostnames', old.`tipo_de_hostnames`),
    json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'nome', new.`nome`, 'produto', new.`produto`, 'versao_mais_recente', new.`versao_mais_recente`, 'versao_em_teste', new.`versao_em_teste`, 'versao_em_producao', new.`versao_em_producao`, 'tipo_de_hostnames', new.`tipo_de_hostnames`), utc_timestamp(6)
  from dual where not (json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'nome', old.`nome`, 'produto', old.`produto`, 'versao_mais_recente', old.`versao_mais_recente`, 'versao_em_teste', old.`versao_em_teste`, 'versao_em_producao', old.`versao_em_producao`, 'tipo_de_hostnames', old.`tipo_de_hostnames`) <=> json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'nome', new.`nome`, 'produto', new.`produto`, 'versao_mais_recente', new.`versao_mais_recente`, 'versao_em_teste', new.`versao_em_teste`, 'versao_em_producao', new.`versao_em_producao`, 'tipo_de_hostnames', new.`tipo_de_hostnames`));

create table tb_cdn__akamai_cdn__rec_versoes (
  `id_recurso` varchar(512) not null comment 'Único. Cada tecnologia diz como montar, em identificacao. Na Azure, é o Resource ID.',
  `dominio` varchar(64) not null comment 'Nome de um domínio existente.',
  `tecnologia` varchar(64) not null comment 'Nome de uma tecnologia existente.',
  `ambiente` varchar(16) not null comment 'Sigla do ambiente, como tst. Cada ambiente tem o próprio banco, com as mesmas tabelas.',
  `escopo` varchar(512) not null comment 'O que uma coleta lê de uma vez, como a assinatura, o projeto ou a conta. Uma coleta só altera linhas do escopo dela.',
  `id_raiz` varchar(512) not null comment 'id_recurso do recurso principal. Limite de uma execução, que só altera linhas da própria raiz.',
  `dono` text not null comment 'Quem responde pelo recurso.',
  `origem` varchar(32) not null check (`origem` in ('configurado', 'aprendido')) comment 'Só o que é configurado pode gerar drift.',
  `coletado_de` text not null comment 'Fonte da coleta, como resource_graph.',
  `visto_por_ultimo` datetime(6) not null comment 'Em UTC. Atualizado a cada coleta em que o recurso aparece.',
  `removido_em` datetime(6) comment 'Em UTC. Preenchido quando o recurso some. A linha nunca é apagada.',
  `status_drift` varchar(32) not null check (`status_drift` in ('sem_drift', 'com_drift', 'nao_avaliado')) comment 'Recurso com origem aprendido fica sempre nao_avaliado.',
  `id_recurso_pai` varchar(512) not null comment 'id_recurso da tecnologia a que pertence. Se o pai sumir, o sub-recurso é marcado como removido junto.',
  `numero` bigint not null comment 'Número da versão. Fonte: papi GET /properties/{propertyId}/versions > versions.items[].propertyVersion',
  `nota` text comment 'Texto que explica a mudança. Fonte: papi GET /properties/{propertyId}/versions > versions.items[].note',
  `formato_das_regras` text comment 'Versão do catálogo de comportamentos. Fonte: papi GET /properties/{propertyId}/versions > versions.items[].ruleFormat',
  `estado_em_teste` text not null comment 'Situação na rede STAGING. Fonte: papi GET /properties/{propertyId}/versions > versions.items[].stagingStatus',
  `estado_em_producao` text not null comment 'Situação na rede PRODUCTION. Fonte: papi GET /properties/{propertyId}/versions > versions.items[].productionStatus',
  `regras` json not null comment 'Árvore de critérios e comportamentos: origem, cache, redirecionamento e outros. Fonte: papi GET /properties/{propertyId}/versions/{propertyVersion}/rules > rules',
  primary key (id_recurso),
  index por_raiz (id_raiz),
  index por_escopo (escopo),
  foreign key (dominio, tecnologia) references tb_base__catalogo_tecnologias (dominio, nome),
  constraint tb_cdn__akamai_cdn__rec_versoes_dela check (dominio = 'cdn' and tecnologia = 'akamai-cdn'),
  constraint tb_cdn__akamai_cdn__rec_versoes_apr check (origem = 'configurado' or status_drift = 'nao_avaliado'),
  foreign key (id_recurso_pai) references tb_cdn__akamai_cdn (id_recurso)
) comment 'Fotografia das regras. Depois de ativada não muda mais';
create trigger tb_cdn__akamai_cdn__rec_versoes__ai after insert on tb_cdn__akamai_cdn__rec_versoes for each row
  insert into tb_cdn__akamai_cdn__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_cdn__akamai_cdn__rec_versoes', new.id_recurso, new.id_raiz, 'criado', null, json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'numero', new.`numero`, 'nota', new.`nota`, 'formato_das_regras', new.`formato_das_regras`, 'estado_em_teste', new.`estado_em_teste`, 'estado_em_producao', new.`estado_em_producao`, 'regras', new.`regras`), utc_timestamp(6));
create trigger tb_cdn__akamai_cdn__rec_versoes__ad after delete on tb_cdn__akamai_cdn__rec_versoes for each row
  insert into tb_cdn__akamai_cdn__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_cdn__akamai_cdn__rec_versoes', old.id_recurso, old.id_raiz, 'apagado', json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'numero', old.`numero`, 'nota', old.`nota`, 'formato_das_regras', old.`formato_das_regras`, 'estado_em_teste', old.`estado_em_teste`, 'estado_em_producao', old.`estado_em_producao`, 'regras', old.`regras`), null, utc_timestamp(6));
create trigger tb_cdn__akamai_cdn__rec_versoes__au after update on tb_cdn__akamai_cdn__rec_versoes for each row
  insert into tb_cdn__akamai_cdn__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando)
  select 'tb_cdn__akamai_cdn__rec_versoes', new.id_recurso, new.id_raiz,
    case when old.removido_em is null and new.removido_em is not null then 'removido'
         when old.removido_em is not null and new.removido_em is null then 'voltou' else 'alterado' end,
    json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'numero', old.`numero`, 'nota', old.`nota`, 'formato_das_regras', old.`formato_das_regras`, 'estado_em_teste', old.`estado_em_teste`, 'estado_em_producao', old.`estado_em_producao`, 'regras', old.`regras`),
    json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'numero', new.`numero`, 'nota', new.`nota`, 'formato_das_regras', new.`formato_das_regras`, 'estado_em_teste', new.`estado_em_teste`, 'estado_em_producao', new.`estado_em_producao`, 'regras', new.`regras`), utc_timestamp(6)
  from dual where not (json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'numero', old.`numero`, 'nota', old.`nota`, 'formato_das_regras', old.`formato_das_regras`, 'estado_em_teste', old.`estado_em_teste`, 'estado_em_producao', old.`estado_em_producao`, 'regras', old.`regras`) <=> json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'numero', new.`numero`, 'nota', new.`nota`, 'formato_das_regras', new.`formato_das_regras`, 'estado_em_teste', new.`estado_em_teste`, 'estado_em_producao', new.`estado_em_producao`, 'regras', new.`regras`));

create table tb_cdn__akamai_cdn__rec_hostnames (
  `id_recurso` varchar(512) not null comment 'Único. Cada tecnologia diz como montar, em identificacao. Na Azure, é o Resource ID.',
  `dominio` varchar(64) not null comment 'Nome de um domínio existente.',
  `tecnologia` varchar(64) not null comment 'Nome de uma tecnologia existente.',
  `ambiente` varchar(16) not null comment 'Sigla do ambiente, como tst. Cada ambiente tem o próprio banco, com as mesmas tabelas.',
  `escopo` varchar(512) not null comment 'O que uma coleta lê de uma vez, como a assinatura, o projeto ou a conta. Uma coleta só altera linhas do escopo dela.',
  `id_raiz` varchar(512) not null comment 'id_recurso do recurso principal. Limite de uma execução, que só altera linhas da própria raiz.',
  `dono` text not null comment 'Quem responde pelo recurso.',
  `origem` varchar(32) not null check (`origem` in ('configurado', 'aprendido')) comment 'Só o que é configurado pode gerar drift.',
  `coletado_de` text not null comment 'Fonte da coleta, como resource_graph.',
  `visto_por_ultimo` datetime(6) not null comment 'Em UTC. Atualizado a cada coleta em que o recurso aparece.',
  `removido_em` datetime(6) comment 'Em UTC. Preenchido quando o recurso some. A linha nunca é apagada.',
  `status_drift` varchar(32) not null check (`status_drift` in ('sem_drift', 'com_drift', 'nao_avaliado')) comment 'Recurso com origem aprendido fica sempre nao_avaliado.',
  `id_recurso_pai` varchar(512) not null comment 'id_recurso da tecnologia a que pertence. Se o pai sumir, o sub-recurso é marcado como removido junto.',
  `nome` text not null comment 'Nome que o usuário acessa. Fonte: papi GET /properties/{propertyId}/versions/{propertyVersion}/hostnames > hostnames.items[].cnameFrom',
  `edge_hostname` text not null comment 'Nome da Akamai para onde o DNS aponta, da tecnologia akamai-edge-hostname. Fonte: papi GET /properties/{propertyId}/versions/{propertyVersion}/hostnames > hostnames.items[].cnameTo',
  `origem_do_certificado` text comment 'CPS_MANAGED ou DEFAULT. O certificado é de outro time (akamai-certificados). Fonte: papi GET /properties/{propertyId}/versions/{propertyVersion}/hostnames > hostnames.items[].certProvisioningType',
  primary key (id_recurso),
  index por_raiz (id_raiz),
  index por_escopo (escopo),
  foreign key (dominio, tecnologia) references tb_base__catalogo_tecnologias (dominio, nome),
  constraint tb_cdn__akamai_cdn__rec_hostnames_dela check (dominio = 'cdn' and tecnologia = 'akamai-cdn'),
  constraint tb_cdn__akamai_cdn__rec_hostnames_apr check (origem = 'configurado' or status_drift = 'nao_avaliado'),
  foreign key (id_recurso_pai) references tb_cdn__akamai_cdn (id_recurso)
) comment 'Nome atendido pela propriedade em uma versão';
create trigger tb_cdn__akamai_cdn__rec_hostnames__ai after insert on tb_cdn__akamai_cdn__rec_hostnames for each row
  insert into tb_cdn__akamai_cdn__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_cdn__akamai_cdn__rec_hostnames', new.id_recurso, new.id_raiz, 'criado', null, json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'edge_hostname', new.`edge_hostname`, 'origem_do_certificado', new.`origem_do_certificado`), utc_timestamp(6));
create trigger tb_cdn__akamai_cdn__rec_hostnames__ad after delete on tb_cdn__akamai_cdn__rec_hostnames for each row
  insert into tb_cdn__akamai_cdn__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_cdn__akamai_cdn__rec_hostnames', old.id_recurso, old.id_raiz, 'apagado', json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'edge_hostname', old.`edge_hostname`, 'origem_do_certificado', old.`origem_do_certificado`), null, utc_timestamp(6));
create trigger tb_cdn__akamai_cdn__rec_hostnames__au after update on tb_cdn__akamai_cdn__rec_hostnames for each row
  insert into tb_cdn__akamai_cdn__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando)
  select 'tb_cdn__akamai_cdn__rec_hostnames', new.id_recurso, new.id_raiz,
    case when old.removido_em is null and new.removido_em is not null then 'removido'
         when old.removido_em is not null and new.removido_em is null then 'voltou' else 'alterado' end,
    json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'edge_hostname', old.`edge_hostname`, 'origem_do_certificado', old.`origem_do_certificado`),
    json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'edge_hostname', new.`edge_hostname`, 'origem_do_certificado', new.`origem_do_certificado`), utc_timestamp(6)
  from dual where not (json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'edge_hostname', old.`edge_hostname`, 'origem_do_certificado', old.`origem_do_certificado`) <=> json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'edge_hostname', new.`edge_hostname`, 'origem_do_certificado', new.`origem_do_certificado`));

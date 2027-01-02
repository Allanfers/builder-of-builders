-- Gerado das definições por cortex_banco.py. Não edite: mude a definição e gere de novo.

create table tb_gcp__vpc__base_execucoes (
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

create table tb_gcp__vpc__base_drift_esperado (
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

create table tb_gcp__vpc__base_drift_desvios (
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

create table tb_gcp__vpc__base_historico (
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

create trigger tb_gcp__vpc__base_historico__bu before update on tb_gcp__vpc__base_historico for each row
  signal sqlstate '45000' set message_text = 'O histórico não aceita alteração';

create trigger tb_gcp__vpc__base_historico__bd before delete on tb_gcp__vpc__base_historico for each row
  signal sqlstate '45000' set message_text = 'O histórico não aceita exclusão';

create trigger tb_gcp__vpc__base_execucoes__bd before delete on tb_gcp__vpc__base_execucoes for each row
  signal sqlstate '45000' set message_text = 'Execução não pode ser apagada';

create trigger tb_gcp__vpc__base_execucoes__bu before update on tb_gcp__vpc__base_execucoes for each row
  begin if old.resultado <> 'em_andamento' and (not (old.`id` <=> new.`id`) or not (old.`capacidade` <=> new.`capacidade`) or not (old.`ambiente` <=> new.`ambiente`) or not (old.`escopo` <=> new.`escopo`) or not (old.`id_raiz` <=> new.`id_raiz`) or not (old.`solicitante` <=> new.`solicitante`) or not (old.`informado_por` <=> new.`informado_por`) or not (old.`trabalho_awx` <=> new.`trabalho_awx`) or not (old.`inicio` <=> new.`inicio`) or not (old.`fim` <=> new.`fim`) or not (old.`resultado` <=> new.`resultado`) or not (old.`motivo` <=> new.`motivo`) or not (old.`entradas` <=> new.`entradas`) or not (old.`mudancas` <=> new.`mudancas`) or not (old.`copia_de_antes` <=> new.`copia_de_antes`) or not (old.`copia_de_depois` <=> new.`copia_de_depois`)) then signal sqlstate '45000' set message_text = 'Execução terminada não muda mais'; end if; end;

create table tb_gcp__vpc (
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
  `nome` text not null comment 'Nome da rede. Fonte: api-rest name',
  `descricao` text comment 'Texto livre. Fonte: api-rest description',
  `cria_subnets_sozinha` boolean not null comment 'Modo automático, que cria uma subnet por região. O padrão aqui é não. Fonte: api-rest autoCreateSubnetworks',
  `modo_de_roteamento` text not null comment 'REGIONAL ou GLOBAL. Fonte: api-rest routingConfig.routingMode',
  `mtu` bigint comment 'Maior tamanho de pacote. Fonte: api-rest mtu',
  `ordem_do_firewall` text comment 'Se a política de rede é avaliada antes ou depois das regras da VPC. Fonte: api-rest networkFirewallPolicyEnforcementOrder',
  primary key (id_recurso),
  index por_raiz (id_raiz),
  index por_escopo (escopo),
  foreign key (dominio, tecnologia) references tb_base__catalogo_tecnologias (dominio, nome),
  constraint tb_gcp__vpc_dela check (dominio = 'gcp' and tecnologia = 'vpc'),
  constraint tb_gcp__vpc_apr check (origem = 'configurado' or status_drift = 'nao_avaliado')
) comment 'Rede virtual da Google Cloud. A rede é global e cada subnet é de uma região.';
create trigger tb_gcp__vpc__ai after insert on tb_gcp__vpc for each row
  insert into tb_gcp__vpc__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_gcp__vpc', new.id_recurso, new.id_raiz, 'criado', null, json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'nome', new.`nome`, 'descricao', new.`descricao`, 'cria_subnets_sozinha', new.`cria_subnets_sozinha`, 'modo_de_roteamento', new.`modo_de_roteamento`, 'mtu', new.`mtu`, 'ordem_do_firewall', new.`ordem_do_firewall`), utc_timestamp(6));
create trigger tb_gcp__vpc__ad after delete on tb_gcp__vpc for each row
  insert into tb_gcp__vpc__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_gcp__vpc', old.id_recurso, old.id_raiz, 'apagado', json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'nome', old.`nome`, 'descricao', old.`descricao`, 'cria_subnets_sozinha', old.`cria_subnets_sozinha`, 'modo_de_roteamento', old.`modo_de_roteamento`, 'mtu', old.`mtu`, 'ordem_do_firewall', old.`ordem_do_firewall`), null, utc_timestamp(6));
create trigger tb_gcp__vpc__au after update on tb_gcp__vpc for each row
  insert into tb_gcp__vpc__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando)
  select 'tb_gcp__vpc', new.id_recurso, new.id_raiz,
    case when old.removido_em is null and new.removido_em is not null then 'removido'
         when old.removido_em is not null and new.removido_em is null then 'voltou' else 'alterado' end,
    json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'nome', old.`nome`, 'descricao', old.`descricao`, 'cria_subnets_sozinha', old.`cria_subnets_sozinha`, 'modo_de_roteamento', old.`modo_de_roteamento`, 'mtu', old.`mtu`, 'ordem_do_firewall', old.`ordem_do_firewall`),
    json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'nome', new.`nome`, 'descricao', new.`descricao`, 'cria_subnets_sozinha', new.`cria_subnets_sozinha`, 'modo_de_roteamento', new.`modo_de_roteamento`, 'mtu', new.`mtu`, 'ordem_do_firewall', new.`ordem_do_firewall`), utc_timestamp(6)
  from dual where not (json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'nome', old.`nome`, 'descricao', old.`descricao`, 'cria_subnets_sozinha', old.`cria_subnets_sozinha`, 'modo_de_roteamento', old.`modo_de_roteamento`, 'mtu', old.`mtu`, 'ordem_do_firewall', old.`ordem_do_firewall`) <=> json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'nome', new.`nome`, 'descricao', new.`descricao`, 'cria_subnets_sozinha', new.`cria_subnets_sozinha`, 'modo_de_roteamento', new.`modo_de_roteamento`, 'mtu', new.`mtu`, 'ordem_do_firewall', new.`ordem_do_firewall`));

create table tb_gcp__vpc__rec_subnets (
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
  `nome` text not null comment 'Nome, único na região. Fonte: api-rest Subnetwork.name',
  `regiao` text not null comment 'Região da subnet. Fonte: api-rest Subnetwork.region',
  `prefixo` text not null comment 'Bloco principal, em CIDR. Só pode crescer. Fonte: api-rest Subnetwork.ipCidrRange',
  `prefixos_secundarios` json comment 'Blocos com nome, usados por pods e serviços do GKE. Fonte: api-rest Subnetwork.secondaryIpRanges',
  `acesso_privado_google` boolean comment 'Alcança as APIs do Google sem IP externo. Fonte: api-rest Subnetwork.privateIpGoogleAccess',
  `finalidade` text comment 'Uso comum ou reservado, como proxy de balanceador. Fonte: api-rest Subnetwork.purpose',
  `log_de_fluxo` json comment 'Se grava log e com que amostragem. Fonte: api-rest Subnetwork.logConfig',
  primary key (id_recurso),
  index por_raiz (id_raiz),
  index por_escopo (escopo),
  foreign key (dominio, tecnologia) references tb_base__catalogo_tecnologias (dominio, nome),
  constraint tb_gcp__vpc__rec_subnets_dela check (dominio = 'gcp' and tecnologia = 'vpc'),
  constraint tb_gcp__vpc__rec_subnets_apr check (origem = 'configurado' or status_drift = 'nao_avaliado'),
  foreign key (id_recurso_pai) references tb_gcp__vpc (id_recurso)
) comment 'Bloco de endereços da VPC em uma região';
create trigger tb_gcp__vpc__rec_subnets__ai after insert on tb_gcp__vpc__rec_subnets for each row
  insert into tb_gcp__vpc__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_gcp__vpc__rec_subnets', new.id_recurso, new.id_raiz, 'criado', null, json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'regiao', new.`regiao`, 'prefixo', new.`prefixo`, 'prefixos_secundarios', new.`prefixos_secundarios`, 'acesso_privado_google', new.`acesso_privado_google`, 'finalidade', new.`finalidade`, 'log_de_fluxo', new.`log_de_fluxo`), utc_timestamp(6));
create trigger tb_gcp__vpc__rec_subnets__ad after delete on tb_gcp__vpc__rec_subnets for each row
  insert into tb_gcp__vpc__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_gcp__vpc__rec_subnets', old.id_recurso, old.id_raiz, 'apagado', json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'regiao', old.`regiao`, 'prefixo', old.`prefixo`, 'prefixos_secundarios', old.`prefixos_secundarios`, 'acesso_privado_google', old.`acesso_privado_google`, 'finalidade', old.`finalidade`, 'log_de_fluxo', old.`log_de_fluxo`), null, utc_timestamp(6));
create trigger tb_gcp__vpc__rec_subnets__au after update on tb_gcp__vpc__rec_subnets for each row
  insert into tb_gcp__vpc__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando)
  select 'tb_gcp__vpc__rec_subnets', new.id_recurso, new.id_raiz,
    case when old.removido_em is null and new.removido_em is not null then 'removido'
         when old.removido_em is not null and new.removido_em is null then 'voltou' else 'alterado' end,
    json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'regiao', old.`regiao`, 'prefixo', old.`prefixo`, 'prefixos_secundarios', old.`prefixos_secundarios`, 'acesso_privado_google', old.`acesso_privado_google`, 'finalidade', old.`finalidade`, 'log_de_fluxo', old.`log_de_fluxo`),
    json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'regiao', new.`regiao`, 'prefixo', new.`prefixo`, 'prefixos_secundarios', new.`prefixos_secundarios`, 'acesso_privado_google', new.`acesso_privado_google`, 'finalidade', new.`finalidade`, 'log_de_fluxo', new.`log_de_fluxo`), utc_timestamp(6)
  from dual where not (json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'regiao', old.`regiao`, 'prefixo', old.`prefixo`, 'prefixos_secundarios', old.`prefixos_secundarios`, 'acesso_privado_google', old.`acesso_privado_google`, 'finalidade', old.`finalidade`, 'log_de_fluxo', old.`log_de_fluxo`) <=> json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'regiao', new.`regiao`, 'prefixo', new.`prefixo`, 'prefixos_secundarios', new.`prefixos_secundarios`, 'acesso_privado_google', new.`acesso_privado_google`, 'finalidade', new.`finalidade`, 'log_de_fluxo', new.`log_de_fluxo`));

create table tb_gcp__vpc__rec_regras_de_firewall (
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
  `nome` text not null comment 'Nome, único no projeto. Fonte: api-rest Firewall.name',
  `direcao` text not null comment 'INGRESS ou EGRESS. Fonte: api-rest Firewall.direction',
  `prioridade` bigint not null comment 'De 0 a 65535. O menor número vale primeiro. Fonte: api-rest Firewall.priority',
  `permite` json comment 'Protocolos e portas liberados. Fonte: api-rest Firewall.allowed',
  `bloqueia` json comment 'Protocolos e portas bloqueados. Fonte: api-rest Firewall.denied',
  `origens` json comment 'Blocos de origem, na entrada. Fonte: api-rest Firewall.sourceRanges',
  `destinos` json comment 'Blocos de destino, na saída. Fonte: api-rest Firewall.destinationRanges',
  `tags_alvo` json comment 'Tags de rede das máquinas atingidas. Vazio atinge todas. Fonte: api-rest Firewall.targetTags',
  `contas_alvo` json comment 'Service accounts das máquinas atingidas. Fonte: api-rest Firewall.targetServiceAccounts',
  `desligada` boolean comment 'Regra existe e não é aplicada. Fonte: api-rest Firewall.disabled',
  `log` json comment 'Se grava log dos acessos. Fonte: api-rest Firewall.logConfig',
  primary key (id_recurso),
  index por_raiz (id_raiz),
  index por_escopo (escopo),
  foreign key (dominio, tecnologia) references tb_base__catalogo_tecnologias (dominio, nome),
  constraint tb_gcp__vpc__rec_regras_de_firewall_dela check (dominio = 'gcp' and tecnologia = 'vpc'),
  constraint tb_gcp__vpc__rec_regras_de_firewall_apr check (origem = 'configurado' or status_drift = 'nao_avaliado'),
  foreign key (id_recurso_pai) references tb_gcp__vpc (id_recurso)
) comment 'Regra de acesso da VPC';
create trigger tb_gcp__vpc__rec_regras_de_firewall__ai after insert on tb_gcp__vpc__rec_regras_de_firewall for each row
  insert into tb_gcp__vpc__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_gcp__vpc__rec_regras_de_firewall', new.id_recurso, new.id_raiz, 'criado', null, json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'direcao', new.`direcao`, 'prioridade', new.`prioridade`, 'permite', new.`permite`, 'bloqueia', new.`bloqueia`, 'origens', new.`origens`, 'destinos', new.`destinos`, 'tags_alvo', new.`tags_alvo`, 'contas_alvo', new.`contas_alvo`, 'desligada', new.`desligada`, 'log', new.`log`), utc_timestamp(6));
create trigger tb_gcp__vpc__rec_regras_de_firewall__ad after delete on tb_gcp__vpc__rec_regras_de_firewall for each row
  insert into tb_gcp__vpc__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_gcp__vpc__rec_regras_de_firewall', old.id_recurso, old.id_raiz, 'apagado', json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'direcao', old.`direcao`, 'prioridade', old.`prioridade`, 'permite', old.`permite`, 'bloqueia', old.`bloqueia`, 'origens', old.`origens`, 'destinos', old.`destinos`, 'tags_alvo', old.`tags_alvo`, 'contas_alvo', old.`contas_alvo`, 'desligada', old.`desligada`, 'log', old.`log`), null, utc_timestamp(6));
create trigger tb_gcp__vpc__rec_regras_de_firewall__au after update on tb_gcp__vpc__rec_regras_de_firewall for each row
  insert into tb_gcp__vpc__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando)
  select 'tb_gcp__vpc__rec_regras_de_firewall', new.id_recurso, new.id_raiz,
    case when old.removido_em is null and new.removido_em is not null then 'removido'
         when old.removido_em is not null and new.removido_em is null then 'voltou' else 'alterado' end,
    json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'direcao', old.`direcao`, 'prioridade', old.`prioridade`, 'permite', old.`permite`, 'bloqueia', old.`bloqueia`, 'origens', old.`origens`, 'destinos', old.`destinos`, 'tags_alvo', old.`tags_alvo`, 'contas_alvo', old.`contas_alvo`, 'desligada', old.`desligada`, 'log', old.`log`),
    json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'direcao', new.`direcao`, 'prioridade', new.`prioridade`, 'permite', new.`permite`, 'bloqueia', new.`bloqueia`, 'origens', new.`origens`, 'destinos', new.`destinos`, 'tags_alvo', new.`tags_alvo`, 'contas_alvo', new.`contas_alvo`, 'desligada', new.`desligada`, 'log', new.`log`), utc_timestamp(6)
  from dual where not (json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'direcao', old.`direcao`, 'prioridade', old.`prioridade`, 'permite', old.`permite`, 'bloqueia', old.`bloqueia`, 'origens', old.`origens`, 'destinos', old.`destinos`, 'tags_alvo', old.`tags_alvo`, 'contas_alvo', old.`contas_alvo`, 'desligada', old.`desligada`, 'log', old.`log`) <=> json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'direcao', new.`direcao`, 'prioridade', new.`prioridade`, 'permite', new.`permite`, 'bloqueia', new.`bloqueia`, 'origens', new.`origens`, 'destinos', new.`destinos`, 'tags_alvo', new.`tags_alvo`, 'contas_alvo', new.`contas_alvo`, 'desligada', new.`desligada`, 'log', new.`log`));

create table tb_gcp__vpc__rec_rotas (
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
  `nome` text not null comment 'Nome, único no projeto. Fonte: api-rest Route.name',
  `destino` text not null comment 'Bloco de destino, em CIDR. Fonte: api-rest Route.destRange',
  `prioridade` bigint not null comment 'O menor número vale primeiro. Fonte: api-rest Route.priority',
  `proximo_ip` text comment 'Próximo salto por IP. Fonte: api-rest Route.nextHopIp',
  `proximo_gateway` text comment 'Próximo salto pelo gateway de internet. Fonte: api-rest Route.nextHopGateway',
  `proximo_tunel` text comment 'Túnel da tecnologia cloud-vpn. Fonte: api-rest Route.nextHopVpnTunnel',
  `proximo_balanceador` text comment 'Balanceador interno da tecnologia cloud-load-balancing. Fonte: api-rest Route.nextHopIlb',
  `tags` json comment 'Tags de rede das máquinas que usam a rota. Fonte: api-rest Route.tags',
  `tipo` text comment 'STATIC, BGP, SUBNET ou TRANSIT. Só a STATIC é configurada por pessoas. Fonte: api-rest Route.routeType',
  primary key (id_recurso),
  index por_raiz (id_raiz),
  index por_escopo (escopo),
  foreign key (dominio, tecnologia) references tb_base__catalogo_tecnologias (dominio, nome),
  constraint tb_gcp__vpc__rec_rotas_dela check (dominio = 'gcp' and tecnologia = 'vpc'),
  constraint tb_gcp__vpc__rec_rotas_apr check (origem = 'configurado' or status_drift = 'nao_avaliado'),
  foreign key (id_recurso_pai) references tb_gcp__vpc (id_recurso)
) comment 'Rota estática da VPC. As dinâmicas vêm do Cloud Router';
create trigger tb_gcp__vpc__rec_rotas__ai after insert on tb_gcp__vpc__rec_rotas for each row
  insert into tb_gcp__vpc__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_gcp__vpc__rec_rotas', new.id_recurso, new.id_raiz, 'criado', null, json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'destino', new.`destino`, 'prioridade', new.`prioridade`, 'proximo_ip', new.`proximo_ip`, 'proximo_gateway', new.`proximo_gateway`, 'proximo_tunel', new.`proximo_tunel`, 'proximo_balanceador', new.`proximo_balanceador`, 'tags', new.`tags`, 'tipo', new.`tipo`), utc_timestamp(6));
create trigger tb_gcp__vpc__rec_rotas__ad after delete on tb_gcp__vpc__rec_rotas for each row
  insert into tb_gcp__vpc__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_gcp__vpc__rec_rotas', old.id_recurso, old.id_raiz, 'apagado', json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'destino', old.`destino`, 'prioridade', old.`prioridade`, 'proximo_ip', old.`proximo_ip`, 'proximo_gateway', old.`proximo_gateway`, 'proximo_tunel', old.`proximo_tunel`, 'proximo_balanceador', old.`proximo_balanceador`, 'tags', old.`tags`, 'tipo', old.`tipo`), null, utc_timestamp(6));
create trigger tb_gcp__vpc__rec_rotas__au after update on tb_gcp__vpc__rec_rotas for each row
  insert into tb_gcp__vpc__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando)
  select 'tb_gcp__vpc__rec_rotas', new.id_recurso, new.id_raiz,
    case when old.removido_em is null and new.removido_em is not null then 'removido'
         when old.removido_em is not null and new.removido_em is null then 'voltou' else 'alterado' end,
    json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'destino', old.`destino`, 'prioridade', old.`prioridade`, 'proximo_ip', old.`proximo_ip`, 'proximo_gateway', old.`proximo_gateway`, 'proximo_tunel', old.`proximo_tunel`, 'proximo_balanceador', old.`proximo_balanceador`, 'tags', old.`tags`, 'tipo', old.`tipo`),
    json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'destino', new.`destino`, 'prioridade', new.`prioridade`, 'proximo_ip', new.`proximo_ip`, 'proximo_gateway', new.`proximo_gateway`, 'proximo_tunel', new.`proximo_tunel`, 'proximo_balanceador', new.`proximo_balanceador`, 'tags', new.`tags`, 'tipo', new.`tipo`), utc_timestamp(6)
  from dual where not (json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'destino', old.`destino`, 'prioridade', old.`prioridade`, 'proximo_ip', old.`proximo_ip`, 'proximo_gateway', old.`proximo_gateway`, 'proximo_tunel', old.`proximo_tunel`, 'proximo_balanceador', old.`proximo_balanceador`, 'tags', old.`tags`, 'tipo', old.`tipo`) <=> json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'destino', new.`destino`, 'prioridade', new.`prioridade`, 'proximo_ip', new.`proximo_ip`, 'proximo_gateway', new.`proximo_gateway`, 'proximo_tunel', new.`proximo_tunel`, 'proximo_balanceador', new.`proximo_balanceador`, 'tags', new.`tags`, 'tipo', new.`tipo`));

create table tb_gcp__vpc__rec_peerings (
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
  `nome` text not null comment 'Nome dentro da VPC. Fonte: api-rest NetworkPeering.name',
  `vpc_remota` text not null comment 'Outra VPC, desta tecnologia ou de outra organização. Fonte: api-rest NetworkPeering.network',
  `exporta_rotas` boolean comment 'Envia rotas próprias para o outro lado. Fonte: api-rest NetworkPeering.exportCustomRoutes',
  `importa_rotas` boolean comment 'Aceita rotas do outro lado. Fonte: api-rest NetworkPeering.importCustomRoutes',
  `estado` text comment 'ACTIVE quando os dois lados existem. Calculado pela plataforma. Fonte: api-rest NetworkPeering.state',
  primary key (id_recurso),
  index por_raiz (id_raiz),
  index por_escopo (escopo),
  foreign key (dominio, tecnologia) references tb_base__catalogo_tecnologias (dominio, nome),
  constraint tb_gcp__vpc__rec_peerings_dela check (dominio = 'gcp' and tecnologia = 'vpc'),
  constraint tb_gcp__vpc__rec_peerings_apr check (origem = 'configurado' or status_drift = 'nao_avaliado'),
  foreign key (id_recurso_pai) references tb_gcp__vpc (id_recurso)
) comment 'Ligação com outra VPC. Cada lado cria o seu';
create trigger tb_gcp__vpc__rec_peerings__ai after insert on tb_gcp__vpc__rec_peerings for each row
  insert into tb_gcp__vpc__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_gcp__vpc__rec_peerings', new.id_recurso, new.id_raiz, 'criado', null, json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'vpc_remota', new.`vpc_remota`, 'exporta_rotas', new.`exporta_rotas`, 'importa_rotas', new.`importa_rotas`, 'estado', new.`estado`), utc_timestamp(6));
create trigger tb_gcp__vpc__rec_peerings__ad after delete on tb_gcp__vpc__rec_peerings for each row
  insert into tb_gcp__vpc__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_gcp__vpc__rec_peerings', old.id_recurso, old.id_raiz, 'apagado', json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'vpc_remota', old.`vpc_remota`, 'exporta_rotas', old.`exporta_rotas`, 'importa_rotas', old.`importa_rotas`, 'estado', old.`estado`), null, utc_timestamp(6));
create trigger tb_gcp__vpc__rec_peerings__au after update on tb_gcp__vpc__rec_peerings for each row
  insert into tb_gcp__vpc__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando)
  select 'tb_gcp__vpc__rec_peerings', new.id_recurso, new.id_raiz,
    case when old.removido_em is null and new.removido_em is not null then 'removido'
         when old.removido_em is not null and new.removido_em is null then 'voltou' else 'alterado' end,
    json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'vpc_remota', old.`vpc_remota`, 'exporta_rotas', old.`exporta_rotas`, 'importa_rotas', old.`importa_rotas`, 'estado', old.`estado`),
    json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'vpc_remota', new.`vpc_remota`, 'exporta_rotas', new.`exporta_rotas`, 'importa_rotas', new.`importa_rotas`, 'estado', new.`estado`), utc_timestamp(6)
  from dual where not (json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'vpc_remota', old.`vpc_remota`, 'exporta_rotas', old.`exporta_rotas`, 'importa_rotas', old.`importa_rotas`, 'estado', old.`estado`) <=> json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'vpc_remota', new.`vpc_remota`, 'exporta_rotas', new.`exporta_rotas`, 'importa_rotas', new.`importa_rotas`, 'estado', new.`estado`));

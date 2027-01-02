-- Gerado das definições por cortex_banco.py. Não edite: mude a definição e gere de novo.

create table tb_azure__vnet__base_execucoes (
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

create table tb_azure__vnet__base_drift_esperado (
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

create table tb_azure__vnet__base_drift_desvios (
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

create table tb_azure__vnet__base_historico (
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

create trigger tb_azure__vnet__base_historico__bu before update on tb_azure__vnet__base_historico for each row
  signal sqlstate '45000' set message_text = 'O histórico não aceita alteração';

create trigger tb_azure__vnet__base_historico__bd before delete on tb_azure__vnet__base_historico for each row
  signal sqlstate '45000' set message_text = 'O histórico não aceita exclusão';

create trigger tb_azure__vnet__base_execucoes__bd before delete on tb_azure__vnet__base_execucoes for each row
  signal sqlstate '45000' set message_text = 'Execução não pode ser apagada';

create trigger tb_azure__vnet__base_execucoes__bu before update on tb_azure__vnet__base_execucoes for each row
  begin if old.resultado <> 'em_andamento' and (not (old.`id` <=> new.`id`) or not (old.`capacidade` <=> new.`capacidade`) or not (old.`ambiente` <=> new.`ambiente`) or not (old.`escopo` <=> new.`escopo`) or not (old.`id_raiz` <=> new.`id_raiz`) or not (old.`solicitante` <=> new.`solicitante`) or not (old.`informado_por` <=> new.`informado_por`) or not (old.`trabalho_awx` <=> new.`trabalho_awx`) or not (old.`inicio` <=> new.`inicio`) or not (old.`fim` <=> new.`fim`) or not (old.`resultado` <=> new.`resultado`) or not (old.`motivo` <=> new.`motivo`) or not (old.`entradas` <=> new.`entradas`) or not (old.`mudancas` <=> new.`mudancas`) or not (old.`copia_de_antes` <=> new.`copia_de_antes`) or not (old.`copia_de_depois` <=> new.`copia_de_depois`)) then signal sqlstate '45000' set message_text = 'Execução terminada não muda mais'; end if; end;

create table tb_azure__vnet (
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
  `nome` text not null comment 'Nome da VNet. Fonte: api-rest name',
  `localizacao` text not null comment 'Região da Azure. Fonte: api-rest location',
  `tags` json not null comment 'Tags do recurso. Fonte: api-rest tags',
  `prefixos` json not null comment 'Blocos de endereço da VNet, em CIDR. Fonte: api-rest properties.addressSpace.addressPrefixes',
  `servidores_dns` json comment 'Servidores DNS próprios. Vazio usa o da Azure. Fonte: api-rest properties.dhcpOptions.dnsServers',
  `plano_ddos` text comment 'Plano de proteção DDoS. O recurso ainda não está em nenhuma lista do domínio. Fonte: api-rest properties.ddosProtectionPlan',
  `protecao_ddos` boolean comment 'Proteção DDoS ligada. Fonte: api-rest properties.enableDdosProtection',
  primary key (id_recurso),
  index por_raiz (id_raiz),
  index por_escopo (escopo),
  foreign key (dominio, tecnologia) references tb_base__catalogo_tecnologias (dominio, nome),
  constraint tb_azure__vnet_dela check (dominio = 'azure' and tecnologia = 'vnet'),
  constraint tb_azure__vnet_apr check (origem = 'configurado' or status_drift = 'nao_avaliado')
) comment 'Rede virtual da Azure, com subnets e peerings.';
create trigger tb_azure__vnet__ai after insert on tb_azure__vnet for each row
  insert into tb_azure__vnet__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_azure__vnet', new.id_recurso, new.id_raiz, 'criado', null, json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'nome', new.`nome`, 'localizacao', new.`localizacao`, 'tags', new.`tags`, 'prefixos', new.`prefixos`, 'servidores_dns', new.`servidores_dns`, 'plano_ddos', new.`plano_ddos`, 'protecao_ddos', new.`protecao_ddos`), utc_timestamp(6));
create trigger tb_azure__vnet__ad after delete on tb_azure__vnet for each row
  insert into tb_azure__vnet__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_azure__vnet', old.id_recurso, old.id_raiz, 'apagado', json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'nome', old.`nome`, 'localizacao', old.`localizacao`, 'tags', old.`tags`, 'prefixos', old.`prefixos`, 'servidores_dns', old.`servidores_dns`, 'plano_ddos', old.`plano_ddos`, 'protecao_ddos', old.`protecao_ddos`), null, utc_timestamp(6));
create trigger tb_azure__vnet__au after update on tb_azure__vnet for each row
  insert into tb_azure__vnet__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando)
  select 'tb_azure__vnet', new.id_recurso, new.id_raiz,
    case when old.removido_em is null and new.removido_em is not null then 'removido'
         when old.removido_em is not null and new.removido_em is null then 'voltou' else 'alterado' end,
    json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'nome', old.`nome`, 'localizacao', old.`localizacao`, 'tags', old.`tags`, 'prefixos', old.`prefixos`, 'servidores_dns', old.`servidores_dns`, 'plano_ddos', old.`plano_ddos`, 'protecao_ddos', old.`protecao_ddos`),
    json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'nome', new.`nome`, 'localizacao', new.`localizacao`, 'tags', new.`tags`, 'prefixos', new.`prefixos`, 'servidores_dns', new.`servidores_dns`, 'plano_ddos', new.`plano_ddos`, 'protecao_ddos', new.`protecao_ddos`), utc_timestamp(6)
  from dual where not (json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'nome', old.`nome`, 'localizacao', old.`localizacao`, 'tags', old.`tags`, 'prefixos', old.`prefixos`, 'servidores_dns', old.`servidores_dns`, 'plano_ddos', old.`plano_ddos`, 'protecao_ddos', old.`protecao_ddos`) <=> json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'nome', new.`nome`, 'localizacao', new.`localizacao`, 'tags', new.`tags`, 'prefixos', new.`prefixos`, 'servidores_dns', new.`servidores_dns`, 'plano_ddos', new.`plano_ddos`, 'protecao_ddos', new.`protecao_ddos`));

create table tb_azure__vnet__rec_subnets (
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
  `nome` text not null comment 'Nome dentro da VNet. Fonte: api-rest properties.subnets[].name',
  `prefixos` json not null comment 'Blocos de endereço da subnet, em CIDR. Fonte: api-rest properties.subnets[].properties.addressPrefixes',
  `nsg` text comment 'Recurso da tecnologia nsg. Fonte: api-rest properties.subnets[].properties.networkSecurityGroup',
  `route_table` text comment 'Recurso da tecnologia route-table. Fonte: api-rest properties.subnets[].properties.routeTable',
  `nat_gateway` text comment 'Recurso da tecnologia nat-gateway. Fonte: api-rest properties.subnets[].properties.natGateway',
  `service_endpoints` json comment 'Serviços da Azure com acesso direto pela subnet. Fonte: api-rest properties.subnets[].properties.serviceEndpoints',
  `delegacoes` json comment 'Serviço que pode injetar recursos na subnet. Fonte: api-rest properties.subnets[].properties.delegations',
  `politica_private_endpoint` text comment 'Se NSG e rota valem para private endpoints. Fonte: api-rest properties.subnets[].properties.privateEndpointNetworkPolicies',
  `saida_padrao` boolean comment 'Se a subnet sai para a internet sem NAT próprio. Fonte: api-rest properties.subnets[].properties.defaultOutboundAccess',
  primary key (id_recurso),
  index por_raiz (id_raiz),
  index por_escopo (escopo),
  foreign key (dominio, tecnologia) references tb_base__catalogo_tecnologias (dominio, nome),
  constraint tb_azure__vnet__rec_subnets_dela check (dominio = 'azure' and tecnologia = 'vnet'),
  constraint tb_azure__vnet__rec_subnets_apr check (origem = 'configurado' or status_drift = 'nao_avaliado'),
  foreign key (id_recurso_pai) references tb_azure__vnet (id_recurso)
) comment 'Fatia da VNet onde os recursos são ligados';
create trigger tb_azure__vnet__rec_subnets__ai after insert on tb_azure__vnet__rec_subnets for each row
  insert into tb_azure__vnet__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_azure__vnet__rec_subnets', new.id_recurso, new.id_raiz, 'criado', null, json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'prefixos', new.`prefixos`, 'nsg', new.`nsg`, 'route_table', new.`route_table`, 'nat_gateway', new.`nat_gateway`, 'service_endpoints', new.`service_endpoints`, 'delegacoes', new.`delegacoes`, 'politica_private_endpoint', new.`politica_private_endpoint`, 'saida_padrao', new.`saida_padrao`), utc_timestamp(6));
create trigger tb_azure__vnet__rec_subnets__ad after delete on tb_azure__vnet__rec_subnets for each row
  insert into tb_azure__vnet__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_azure__vnet__rec_subnets', old.id_recurso, old.id_raiz, 'apagado', json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'prefixos', old.`prefixos`, 'nsg', old.`nsg`, 'route_table', old.`route_table`, 'nat_gateway', old.`nat_gateway`, 'service_endpoints', old.`service_endpoints`, 'delegacoes', old.`delegacoes`, 'politica_private_endpoint', old.`politica_private_endpoint`, 'saida_padrao', old.`saida_padrao`), null, utc_timestamp(6));
create trigger tb_azure__vnet__rec_subnets__au after update on tb_azure__vnet__rec_subnets for each row
  insert into tb_azure__vnet__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando)
  select 'tb_azure__vnet__rec_subnets', new.id_recurso, new.id_raiz,
    case when old.removido_em is null and new.removido_em is not null then 'removido'
         when old.removido_em is not null and new.removido_em is null then 'voltou' else 'alterado' end,
    json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'prefixos', old.`prefixos`, 'nsg', old.`nsg`, 'route_table', old.`route_table`, 'nat_gateway', old.`nat_gateway`, 'service_endpoints', old.`service_endpoints`, 'delegacoes', old.`delegacoes`, 'politica_private_endpoint', old.`politica_private_endpoint`, 'saida_padrao', old.`saida_padrao`),
    json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'prefixos', new.`prefixos`, 'nsg', new.`nsg`, 'route_table', new.`route_table`, 'nat_gateway', new.`nat_gateway`, 'service_endpoints', new.`service_endpoints`, 'delegacoes', new.`delegacoes`, 'politica_private_endpoint', new.`politica_private_endpoint`, 'saida_padrao', new.`saida_padrao`), utc_timestamp(6)
  from dual where not (json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'prefixos', old.`prefixos`, 'nsg', old.`nsg`, 'route_table', old.`route_table`, 'nat_gateway', old.`nat_gateway`, 'service_endpoints', old.`service_endpoints`, 'delegacoes', old.`delegacoes`, 'politica_private_endpoint', old.`politica_private_endpoint`, 'saida_padrao', old.`saida_padrao`) <=> json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'prefixos', new.`prefixos`, 'nsg', new.`nsg`, 'route_table', new.`route_table`, 'nat_gateway', new.`nat_gateway`, 'service_endpoints', new.`service_endpoints`, 'delegacoes', new.`delegacoes`, 'politica_private_endpoint', new.`politica_private_endpoint`, 'saida_padrao', new.`saida_padrao`));

create table tb_azure__vnet__rec_peerings (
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
  `nome` text not null comment 'Nome dentro da VNet. Fonte: api-rest properties.virtualNetworkPeerings[].name',
  `vnet_remota` text not null comment 'Outra VNet, desta tecnologia. Fonte: api-rest properties.virtualNetworkPeerings[].properties.remoteVirtualNetwork',
  `permite_acesso` boolean not null comment 'Se as duas VNets se falam. Fonte: api-rest properties.virtualNetworkPeerings[].properties.allowVirtualNetworkAccess',
  `permite_trafego_encaminhado` boolean not null comment 'Se aceita tráfego que não nasceu na VNet remota. Fonte: api-rest properties.virtualNetworkPeerings[].properties.allowForwardedTraffic',
  `oferece_gateway` boolean not null comment 'Se empresta o gateway para a VNet remota. Fonte: api-rest properties.virtualNetworkPeerings[].properties.allowGatewayTransit',
  `usa_gateway_remoto` boolean not null comment 'Se usa o gateway da VNet remota. Fonte: api-rest properties.virtualNetworkPeerings[].properties.useRemoteGateways',
  `estado` text comment 'Initiated, Connected ou Disconnected. Calculado pela plataforma. Fonte: api-rest properties.virtualNetworkPeerings[].properties.peeringState',
  primary key (id_recurso),
  index por_raiz (id_raiz),
  index por_escopo (escopo),
  foreign key (dominio, tecnologia) references tb_base__catalogo_tecnologias (dominio, nome),
  constraint tb_azure__vnet__rec_peerings_dela check (dominio = 'azure' and tecnologia = 'vnet'),
  constraint tb_azure__vnet__rec_peerings_apr check (origem = 'configurado' or status_drift = 'nao_avaliado'),
  foreign key (id_recurso_pai) references tb_azure__vnet (id_recurso)
) comment 'Ligação desta VNet com outra. Existe um lado em cada VNet';
create trigger tb_azure__vnet__rec_peerings__ai after insert on tb_azure__vnet__rec_peerings for each row
  insert into tb_azure__vnet__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_azure__vnet__rec_peerings', new.id_recurso, new.id_raiz, 'criado', null, json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'vnet_remota', new.`vnet_remota`, 'permite_acesso', new.`permite_acesso`, 'permite_trafego_encaminhado', new.`permite_trafego_encaminhado`, 'oferece_gateway', new.`oferece_gateway`, 'usa_gateway_remoto', new.`usa_gateway_remoto`, 'estado', new.`estado`), utc_timestamp(6));
create trigger tb_azure__vnet__rec_peerings__ad after delete on tb_azure__vnet__rec_peerings for each row
  insert into tb_azure__vnet__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando) values ('tb_azure__vnet__rec_peerings', old.id_recurso, old.id_raiz, 'apagado', json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'vnet_remota', old.`vnet_remota`, 'permite_acesso', old.`permite_acesso`, 'permite_trafego_encaminhado', old.`permite_trafego_encaminhado`, 'oferece_gateway', old.`oferece_gateway`, 'usa_gateway_remoto', old.`usa_gateway_remoto`, 'estado', old.`estado`), null, utc_timestamp(6));
create trigger tb_azure__vnet__rec_peerings__au after update on tb_azure__vnet__rec_peerings for each row
  insert into tb_azure__vnet__base_historico (tabela, id_recurso, id_raiz, acao, antes, depois, quando)
  select 'tb_azure__vnet__rec_peerings', new.id_recurso, new.id_raiz,
    case when old.removido_em is null and new.removido_em is not null then 'removido'
         when old.removido_em is not null and new.removido_em is null then 'voltou' else 'alterado' end,
    json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'vnet_remota', old.`vnet_remota`, 'permite_acesso', old.`permite_acesso`, 'permite_trafego_encaminhado', old.`permite_trafego_encaminhado`, 'oferece_gateway', old.`oferece_gateway`, 'usa_gateway_remoto', old.`usa_gateway_remoto`, 'estado', old.`estado`),
    json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'vnet_remota', new.`vnet_remota`, 'permite_acesso', new.`permite_acesso`, 'permite_trafego_encaminhado', new.`permite_trafego_encaminhado`, 'oferece_gateway', new.`oferece_gateway`, 'usa_gateway_remoto', new.`usa_gateway_remoto`, 'estado', new.`estado`), utc_timestamp(6)
  from dual where not (json_object('id_recurso', old.`id_recurso`, 'dominio', old.`dominio`, 'tecnologia', old.`tecnologia`, 'ambiente', old.`ambiente`, 'escopo', old.`escopo`, 'id_raiz', old.`id_raiz`, 'dono', old.`dono`, 'origem', old.`origem`, 'coletado_de', old.`coletado_de`, 'removido_em', old.`removido_em`, 'id_recurso_pai', old.`id_recurso_pai`, 'nome', old.`nome`, 'vnet_remota', old.`vnet_remota`, 'permite_acesso', old.`permite_acesso`, 'permite_trafego_encaminhado', old.`permite_trafego_encaminhado`, 'oferece_gateway', old.`oferece_gateway`, 'usa_gateway_remoto', old.`usa_gateway_remoto`, 'estado', old.`estado`) <=> json_object('id_recurso', new.`id_recurso`, 'dominio', new.`dominio`, 'tecnologia', new.`tecnologia`, 'ambiente', new.`ambiente`, 'escopo', new.`escopo`, 'id_raiz', new.`id_raiz`, 'dono', new.`dono`, 'origem', new.`origem`, 'coletado_de', new.`coletado_de`, 'removido_em', new.`removido_em`, 'id_recurso_pai', new.`id_recurso_pai`, 'nome', new.`nome`, 'vnet_remota', new.`vnet_remota`, 'permite_acesso', new.`permite_acesso`, 'permite_trafego_encaminhado', new.`permite_trafego_encaminhado`, 'oferece_gateway', new.`oferece_gateway`, 'usa_gateway_remoto', new.`usa_gateway_remoto`, 'estado', new.`estado`));

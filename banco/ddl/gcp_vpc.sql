-- Gerado de technology.yaml por cortex_banco.py. Não edite: mude a definição e gere de novo.

create table gcp_vpc (
  id_recurso text not null primary key,
  dominio text not null,
  tecnologia text not null,
  dono text not null,
  origem text not null check (origem in ('configurado', 'aprendido')),
  coletado_de text not null,
  visto_por_ultimo timestamptz not null,
  status_drift text not null check (status_drift in ('sem_drift', 'com_drift', 'nao_avaliado')),
  nome text not null,
  descricao text,
  cria_subnets_sozinha boolean not null,
  modo_de_roteamento text not null,
  mtu bigint,
  ordem_do_firewall text,
  foreign key (dominio, tecnologia) references catalogo_tecnologias,
  constraint gcp_vpc_so_dela check (dominio = 'gcp' and tecnologia = 'vpc'),
  constraint gcp_vpc_aprendido check (origem = 'configurado' or status_drift = 'nao_avaliado')
);
create trigger gcp_vpc_historico after insert or update or delete on gcp_vpc
  for each row execute function gravar_historico();
comment on table gcp_vpc is 'Rede virtual da Google Cloud. A rede é global e cada subnet é de uma região.';
comment on column gcp_vpc.nome is 'Nome da rede. Fonte: api-rest name';
comment on column gcp_vpc.descricao is 'Texto livre. Fonte: api-rest description';
comment on column gcp_vpc.cria_subnets_sozinha is 'Modo automático, que cria uma subnet por região. O padrão aqui é não. Fonte: api-rest autoCreateSubnetworks';
comment on column gcp_vpc.modo_de_roteamento is 'REGIONAL ou GLOBAL. Fonte: api-rest routingConfig.routingMode';
comment on column gcp_vpc.mtu is 'Maior tamanho de pacote. Fonte: api-rest mtu';
comment on column gcp_vpc.ordem_do_firewall is 'Se a política de rede é avaliada antes ou depois das regras da VPC. Fonte: api-rest networkFirewallPolicyEnforcementOrder';

create table gcp_vpc_subnets (
  id_recurso text not null primary key,
  dominio text not null,
  tecnologia text not null,
  dono text not null,
  origem text not null check (origem in ('configurado', 'aprendido')),
  coletado_de text not null,
  visto_por_ultimo timestamptz not null,
  status_drift text not null check (status_drift in ('sem_drift', 'com_drift', 'nao_avaliado')),
  id_recurso_pai text not null references gcp_vpc on delete cascade,
  nome text not null,
  regiao text not null,
  prefixo text not null,
  prefixos_secundarios jsonb,
  acesso_privado_google boolean,
  finalidade text,
  log_de_fluxo jsonb,
  foreign key (dominio, tecnologia) references catalogo_tecnologias,
  constraint gcp_vpc_subnets_so_dela check (dominio = 'gcp' and tecnologia = 'vpc'),
  constraint gcp_vpc_subnets_aprendido check (origem = 'configurado' or status_drift = 'nao_avaliado')
);
create index gcp_vpc_subnets_pai on gcp_vpc_subnets (id_recurso_pai);
create trigger gcp_vpc_subnets_historico after insert or update or delete on gcp_vpc_subnets
  for each row execute function gravar_historico();
comment on table gcp_vpc_subnets is 'Bloco de endereços da VPC em uma região';
comment on column gcp_vpc_subnets.nome is 'Nome, único na região. Fonte: api-rest Subnetwork.name';
comment on column gcp_vpc_subnets.regiao is 'Região da subnet. Fonte: api-rest Subnetwork.region';
comment on column gcp_vpc_subnets.prefixo is 'Bloco principal, em CIDR. Só pode crescer. Fonte: api-rest Subnetwork.ipCidrRange';
comment on column gcp_vpc_subnets.prefixos_secundarios is 'Blocos com nome, usados por pods e serviços do GKE. Fonte: api-rest Subnetwork.secondaryIpRanges';
comment on column gcp_vpc_subnets.acesso_privado_google is 'Alcança as APIs do Google sem IP externo. Fonte: api-rest Subnetwork.privateIpGoogleAccess';
comment on column gcp_vpc_subnets.finalidade is 'Uso comum ou reservado, como proxy de balanceador. Fonte: api-rest Subnetwork.purpose';
comment on column gcp_vpc_subnets.log_de_fluxo is 'Se grava log e com que amostragem. Fonte: api-rest Subnetwork.logConfig';

create table gcp_vpc_regras_de_firewall (
  id_recurso text not null primary key,
  dominio text not null,
  tecnologia text not null,
  dono text not null,
  origem text not null check (origem in ('configurado', 'aprendido')),
  coletado_de text not null,
  visto_por_ultimo timestamptz not null,
  status_drift text not null check (status_drift in ('sem_drift', 'com_drift', 'nao_avaliado')),
  id_recurso_pai text not null references gcp_vpc on delete cascade,
  nome text not null,
  direcao text not null,
  prioridade bigint not null,
  permite jsonb,
  bloqueia jsonb,
  origens jsonb,
  destinos jsonb,
  tags_alvo jsonb,
  contas_alvo jsonb,
  desligada boolean,
  log jsonb,
  foreign key (dominio, tecnologia) references catalogo_tecnologias,
  constraint gcp_vpc_regras_de_firewall_so_dela check (dominio = 'gcp' and tecnologia = 'vpc'),
  constraint gcp_vpc_regras_de_firewall_aprendido check (origem = 'configurado' or status_drift = 'nao_avaliado')
);
create index gcp_vpc_regras_de_firewall_pai on gcp_vpc_regras_de_firewall (id_recurso_pai);
create trigger gcp_vpc_regras_de_firewall_historico after insert or update or delete on gcp_vpc_regras_de_firewall
  for each row execute function gravar_historico();
comment on table gcp_vpc_regras_de_firewall is 'Regra de acesso da VPC';
comment on column gcp_vpc_regras_de_firewall.nome is 'Nome, único no projeto. Fonte: api-rest Firewall.name';
comment on column gcp_vpc_regras_de_firewall.direcao is 'INGRESS ou EGRESS. Fonte: api-rest Firewall.direction';
comment on column gcp_vpc_regras_de_firewall.prioridade is 'De 0 a 65535. O menor número vale primeiro. Fonte: api-rest Firewall.priority';
comment on column gcp_vpc_regras_de_firewall.permite is 'Protocolos e portas liberados. Fonte: api-rest Firewall.allowed';
comment on column gcp_vpc_regras_de_firewall.bloqueia is 'Protocolos e portas bloqueados. Fonte: api-rest Firewall.denied';
comment on column gcp_vpc_regras_de_firewall.origens is 'Blocos de origem, na entrada. Fonte: api-rest Firewall.sourceRanges';
comment on column gcp_vpc_regras_de_firewall.destinos is 'Blocos de destino, na saída. Fonte: api-rest Firewall.destinationRanges';
comment on column gcp_vpc_regras_de_firewall.tags_alvo is 'Tags de rede das máquinas atingidas. Vazio atinge todas. Fonte: api-rest Firewall.targetTags';
comment on column gcp_vpc_regras_de_firewall.contas_alvo is 'Service accounts das máquinas atingidas. Fonte: api-rest Firewall.targetServiceAccounts';
comment on column gcp_vpc_regras_de_firewall.desligada is 'Regra existe e não é aplicada. Fonte: api-rest Firewall.disabled';
comment on column gcp_vpc_regras_de_firewall.log is 'Se grava log dos acessos. Fonte: api-rest Firewall.logConfig';

create table gcp_vpc_rotas (
  id_recurso text not null primary key,
  dominio text not null,
  tecnologia text not null,
  dono text not null,
  origem text not null check (origem in ('configurado', 'aprendido')),
  coletado_de text not null,
  visto_por_ultimo timestamptz not null,
  status_drift text not null check (status_drift in ('sem_drift', 'com_drift', 'nao_avaliado')),
  id_recurso_pai text not null references gcp_vpc on delete cascade,
  nome text not null,
  destino text not null,
  prioridade bigint not null,
  proximo_ip text,
  proximo_gateway text,
  proximo_tunel text,
  proximo_balanceador text,
  tags jsonb,
  tipo text,
  foreign key (dominio, tecnologia) references catalogo_tecnologias,
  constraint gcp_vpc_rotas_so_dela check (dominio = 'gcp' and tecnologia = 'vpc'),
  constraint gcp_vpc_rotas_aprendido check (origem = 'configurado' or status_drift = 'nao_avaliado')
);
create index gcp_vpc_rotas_pai on gcp_vpc_rotas (id_recurso_pai);
create trigger gcp_vpc_rotas_historico after insert or update or delete on gcp_vpc_rotas
  for each row execute function gravar_historico();
comment on table gcp_vpc_rotas is 'Rota estática da VPC. As dinâmicas vêm do Cloud Router';
comment on column gcp_vpc_rotas.nome is 'Nome, único no projeto. Fonte: api-rest Route.name';
comment on column gcp_vpc_rotas.destino is 'Bloco de destino, em CIDR. Fonte: api-rest Route.destRange';
comment on column gcp_vpc_rotas.prioridade is 'O menor número vale primeiro. Fonte: api-rest Route.priority';
comment on column gcp_vpc_rotas.proximo_ip is 'Próximo salto por IP. Fonte: api-rest Route.nextHopIp';
comment on column gcp_vpc_rotas.proximo_gateway is 'Próximo salto pelo gateway de internet. Fonte: api-rest Route.nextHopGateway';
comment on column gcp_vpc_rotas.proximo_tunel is 'Túnel da tecnologia cloud-vpn. Fonte: api-rest Route.nextHopVpnTunnel';
comment on column gcp_vpc_rotas.proximo_balanceador is 'Balanceador interno da tecnologia cloud-load-balancing. Fonte: api-rest Route.nextHopIlb';
comment on column gcp_vpc_rotas.tags is 'Tags de rede das máquinas que usam a rota. Fonte: api-rest Route.tags';
comment on column gcp_vpc_rotas.tipo is 'STATIC, BGP, SUBNET ou TRANSIT. Só a STATIC é configurada por pessoas. Fonte: api-rest Route.routeType';

create table gcp_vpc_peerings (
  id_recurso text not null primary key,
  dominio text not null,
  tecnologia text not null,
  dono text not null,
  origem text not null check (origem in ('configurado', 'aprendido')),
  coletado_de text not null,
  visto_por_ultimo timestamptz not null,
  status_drift text not null check (status_drift in ('sem_drift', 'com_drift', 'nao_avaliado')),
  id_recurso_pai text not null references gcp_vpc on delete cascade,
  nome text not null,
  vpc_remota text not null,
  exporta_rotas boolean,
  importa_rotas boolean,
  estado text,
  foreign key (dominio, tecnologia) references catalogo_tecnologias,
  constraint gcp_vpc_peerings_so_dela check (dominio = 'gcp' and tecnologia = 'vpc'),
  constraint gcp_vpc_peerings_aprendido check (origem = 'configurado' or status_drift = 'nao_avaliado')
);
create index gcp_vpc_peerings_pai on gcp_vpc_peerings (id_recurso_pai);
create trigger gcp_vpc_peerings_historico after insert or update or delete on gcp_vpc_peerings
  for each row execute function gravar_historico();
comment on table gcp_vpc_peerings is 'Ligação com outra VPC. Cada lado cria o seu';
comment on column gcp_vpc_peerings.nome is 'Nome dentro da VPC. Fonte: api-rest NetworkPeering.name';
comment on column gcp_vpc_peerings.vpc_remota is 'Outra VPC, desta tecnologia ou de outra organização. Fonte: api-rest NetworkPeering.network';
comment on column gcp_vpc_peerings.exporta_rotas is 'Envia rotas próprias para o outro lado. Fonte: api-rest NetworkPeering.exportCustomRoutes';
comment on column gcp_vpc_peerings.importa_rotas is 'Aceita rotas do outro lado. Fonte: api-rest NetworkPeering.importCustomRoutes';
comment on column gcp_vpc_peerings.estado is 'ACTIVE quando os dois lados existem. Calculado pela plataforma. Fonte: api-rest NetworkPeering.state';

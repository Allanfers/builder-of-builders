-- Gerado de technology.yaml por cortex_banco.py. Não edite: mude a definição e gere de novo.

create table azure_vnet (
  id_recurso text not null primary key,
  dominio text not null,
  tecnologia text not null,
  dono text not null,
  origem text not null check (origem in ('configurado', 'aprendido')),
  coletado_de text not null,
  visto_por_ultimo timestamptz not null,
  status_drift text not null check (status_drift in ('sem_drift', 'com_drift', 'nao_avaliado')),
  nome text not null,
  localizacao text not null,
  tags jsonb not null,
  prefixos jsonb not null,
  servidores_dns jsonb,
  plano_ddos text,
  protecao_ddos boolean,
  foreign key (dominio, tecnologia) references catalogo_tecnologias,
  constraint azure_vnet_so_dela check (dominio = 'azure' and tecnologia = 'vnet'),
  constraint azure_vnet_aprendido check (origem = 'configurado' or status_drift = 'nao_avaliado')
);
create trigger azure_vnet_historico after insert or update or delete on azure_vnet
  for each row execute function gravar_historico();
comment on table azure_vnet is 'Rede virtual da Azure, com subnets e peerings.';
comment on column azure_vnet.nome is 'Nome da VNet. Fonte: api-rest name';
comment on column azure_vnet.localizacao is 'Região da Azure. Fonte: api-rest location';
comment on column azure_vnet.tags is 'Tags do recurso. Fonte: api-rest tags';
comment on column azure_vnet.prefixos is 'Blocos de endereço da VNet, em CIDR. Fonte: api-rest properties.addressSpace.addressPrefixes';
comment on column azure_vnet.servidores_dns is 'Servidores DNS próprios. Vazio usa o da Azure. Fonte: api-rest properties.dhcpOptions.dnsServers';
comment on column azure_vnet.plano_ddos is 'Plano de proteção DDoS. O recurso ainda não está em nenhuma lista do domínio. Fonte: api-rest properties.ddosProtectionPlan';
comment on column azure_vnet.protecao_ddos is 'Proteção DDoS ligada. Fonte: api-rest properties.enableDdosProtection';

create table azure_vnet_subnets (
  id_recurso text not null primary key,
  dominio text not null,
  tecnologia text not null,
  dono text not null,
  origem text not null check (origem in ('configurado', 'aprendido')),
  coletado_de text not null,
  visto_por_ultimo timestamptz not null,
  status_drift text not null check (status_drift in ('sem_drift', 'com_drift', 'nao_avaliado')),
  id_recurso_pai text not null references azure_vnet on delete cascade,
  nome text not null,
  prefixos jsonb not null,
  nsg text,
  route_table text,
  nat_gateway text,
  service_endpoints jsonb,
  delegacoes jsonb,
  politica_private_endpoint text,
  saida_padrao boolean,
  foreign key (dominio, tecnologia) references catalogo_tecnologias,
  constraint azure_vnet_subnets_so_dela check (dominio = 'azure' and tecnologia = 'vnet'),
  constraint azure_vnet_subnets_aprendido check (origem = 'configurado' or status_drift = 'nao_avaliado')
);
create index azure_vnet_subnets_pai on azure_vnet_subnets (id_recurso_pai);
create trigger azure_vnet_subnets_historico after insert or update or delete on azure_vnet_subnets
  for each row execute function gravar_historico();
comment on table azure_vnet_subnets is 'Fatia da VNet onde os recursos são ligados';
comment on column azure_vnet_subnets.nome is 'Nome dentro da VNet. Fonte: api-rest properties.subnets[].name';
comment on column azure_vnet_subnets.prefixos is 'Blocos de endereço da subnet, em CIDR. Fonte: api-rest properties.subnets[].properties.addressPrefixes';
comment on column azure_vnet_subnets.nsg is 'Recurso da tecnologia nsg. Fonte: api-rest properties.subnets[].properties.networkSecurityGroup';
comment on column azure_vnet_subnets.route_table is 'Recurso da tecnologia route-table. Fonte: api-rest properties.subnets[].properties.routeTable';
comment on column azure_vnet_subnets.nat_gateway is 'Recurso da tecnologia nat-gateway. Fonte: api-rest properties.subnets[].properties.natGateway';
comment on column azure_vnet_subnets.service_endpoints is 'Serviços da Azure com acesso direto pela subnet. Fonte: api-rest properties.subnets[].properties.serviceEndpoints';
comment on column azure_vnet_subnets.delegacoes is 'Serviço que pode injetar recursos na subnet. Fonte: api-rest properties.subnets[].properties.delegations';
comment on column azure_vnet_subnets.politica_private_endpoint is 'Se NSG e rota valem para private endpoints. Fonte: api-rest properties.subnets[].properties.privateEndpointNetworkPolicies';
comment on column azure_vnet_subnets.saida_padrao is 'Se a subnet sai para a internet sem NAT próprio. Fonte: api-rest properties.subnets[].properties.defaultOutboundAccess';

create table azure_vnet_peerings (
  id_recurso text not null primary key,
  dominio text not null,
  tecnologia text not null,
  dono text not null,
  origem text not null check (origem in ('configurado', 'aprendido')),
  coletado_de text not null,
  visto_por_ultimo timestamptz not null,
  status_drift text not null check (status_drift in ('sem_drift', 'com_drift', 'nao_avaliado')),
  id_recurso_pai text not null references azure_vnet on delete cascade,
  nome text not null,
  vnet_remota text not null,
  permite_acesso boolean not null,
  permite_trafego_encaminhado boolean not null,
  oferece_gateway boolean not null,
  usa_gateway_remoto boolean not null,
  estado text,
  foreign key (dominio, tecnologia) references catalogo_tecnologias,
  constraint azure_vnet_peerings_so_dela check (dominio = 'azure' and tecnologia = 'vnet'),
  constraint azure_vnet_peerings_aprendido check (origem = 'configurado' or status_drift = 'nao_avaliado')
);
create index azure_vnet_peerings_pai on azure_vnet_peerings (id_recurso_pai);
create trigger azure_vnet_peerings_historico after insert or update or delete on azure_vnet_peerings
  for each row execute function gravar_historico();
comment on table azure_vnet_peerings is 'Ligação desta VNet com outra. Existe um lado em cada VNet';
comment on column azure_vnet_peerings.nome is 'Nome dentro da VNet. Fonte: api-rest properties.virtualNetworkPeerings[].name';
comment on column azure_vnet_peerings.vnet_remota is 'Outra VNet, desta tecnologia. Fonte: api-rest properties.virtualNetworkPeerings[].properties.remoteVirtualNetwork';
comment on column azure_vnet_peerings.permite_acesso is 'Se as duas VNets se falam. Fonte: api-rest properties.virtualNetworkPeerings[].properties.allowVirtualNetworkAccess';
comment on column azure_vnet_peerings.permite_trafego_encaminhado is 'Se aceita tráfego que não nasceu na VNet remota. Fonte: api-rest properties.virtualNetworkPeerings[].properties.allowForwardedTraffic';
comment on column azure_vnet_peerings.oferece_gateway is 'Se empresta o gateway para a VNet remota. Fonte: api-rest properties.virtualNetworkPeerings[].properties.allowGatewayTransit';
comment on column azure_vnet_peerings.usa_gateway_remoto is 'Se usa o gateway da VNet remota. Fonte: api-rest properties.virtualNetworkPeerings[].properties.useRemoteGateways';
comment on column azure_vnet_peerings.estado is 'Initiated, Connected ou Disconnected. Calculado pela plataforma. Fonte: api-rest properties.virtualNetworkPeerings[].properties.peeringState';

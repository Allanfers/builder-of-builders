-- Gerado de technology.yaml por cortex_banco.py. Não edite: mude a definição e gere de novo.

create table azure_app_gateway (
  id_recurso text not null primary key,
  dominio text not null,
  tecnologia text not null,
  dono text not null,
  origem text not null check (origem in ('configurado', 'aprendido')),
  coletado_de text not null,
  visto_por_ultimo timestamptz not null,
  status_drift text not null check (status_drift in ('sem_drift', 'com_drift', 'nao_avaliado')),
  nome text not null,
  sku text not null,
  localizacao text not null,
  zonas jsonb,
  tags jsonb not null,
  escala_minima bigint,
  escala_maxima bigint,
  politica_tls text,
  politica_waf text,
  http2 boolean,
  estado_operacional text,
  foreign key (dominio, tecnologia) references catalogo_tecnologias,
  constraint azure_app_gateway_so_dela check (dominio = 'azure' and tecnologia = 'app-gateway'),
  constraint azure_app_gateway_aprendido check (origem = 'configurado' or status_drift = 'nao_avaliado')
);
create trigger azure_app_gateway_historico after insert or update or delete on azure_app_gateway
  for each row execute function gravar_historico();
comment on table azure_app_gateway is 'Balanceador de aplicação da Azure, com roteamento por host e caminho.';
comment on column azure_app_gateway.nome is 'Nome do gateway. Fonte: api-rest name';
comment on column azure_app_gateway.sku is 'Modelo contratado. Fonte: api-rest properties.sku.name';
comment on column azure_app_gateway.localizacao is 'Região da Azure. Fonte: api-rest location';
comment on column azure_app_gateway.zonas is 'Zonas de disponibilidade. Só podem ser escolhidas na criação. Fonte: api-rest zones';
comment on column azure_app_gateway.tags is 'Tags do recurso. Fonte: api-rest tags';
comment on column azure_app_gateway.escala_minima is 'Capacidade mínima do autoscaling. Fonte: api-rest properties.autoscaleConfiguration.minCapacity';
comment on column azure_app_gateway.escala_maxima is 'Capacidade máxima do autoscaling. Fonte: api-rest properties.autoscaleConfiguration.maxCapacity';
comment on column azure_app_gateway.politica_tls is 'Política predefinida de versões e cifras. Fonte: api-rest properties.sslPolicy.policyName';
comment on column azure_app_gateway.politica_waf is 'Política de WAF do gateway. Pertence a outro time (waf-policy). Fonte: api-rest properties.firewallPolicy';
comment on column azure_app_gateway.http2 is 'HTTP/2 ligado. Fonte: api-rest properties.enableHttp2';
comment on column azure_app_gateway.estado_operacional is 'Running ou Stopped. Calculado pela plataforma. Fonte: api-rest properties.operationalState';

create table azure_app_gateway_listeners (
  id_recurso text not null primary key,
  dominio text not null,
  tecnologia text not null,
  dono text not null,
  origem text not null check (origem in ('configurado', 'aprendido')),
  coletado_de text not null,
  visto_por_ultimo timestamptz not null,
  status_drift text not null check (status_drift in ('sem_drift', 'com_drift', 'nao_avaliado')),
  id_recurso_pai text not null references azure_app_gateway on delete cascade,
  nome text not null,
  hosts jsonb,
  protocolo text not null,
  porta text not null,
  certificado text,
  ip_de_entrada text not null,
  politica_waf text,
  paginas_de_erro jsonb,
  foreign key (dominio, tecnologia) references catalogo_tecnologias,
  constraint azure_app_gateway_listeners_so_dela check (dominio = 'azure' and tecnologia = 'app-gateway'),
  constraint azure_app_gateway_listeners_aprendido check (origem = 'configurado' or status_drift = 'nao_avaliado')
);
create index azure_app_gateway_listeners_pai on azure_app_gateway_listeners (id_recurso_pai);
create trigger azure_app_gateway_listeners_historico after insert or update or delete on azure_app_gateway_listeners
  for each row execute function gravar_historico();
comment on table azure_app_gateway_listeners is 'Ponto de entrada: host, porta e protocolo';
comment on column azure_app_gateway_listeners.nome is 'Nome dentro do gateway. Fonte: api-rest properties.httpListeners[].name';
comment on column azure_app_gateway_listeners.hosts is 'Nomes atendidos. Fonte: api-rest properties.httpListeners[].properties.hostNames';
comment on column azure_app_gateway_listeners.protocolo is 'Http ou Https. Fonte: api-rest properties.httpListeners[].properties.protocol';
comment on column azure_app_gateway_listeners.porta is 'Porta de entrada. Fonte: api-rest properties.httpListeners[].properties.frontendPort';
comment on column azure_app_gateway_listeners.certificado is 'Certificado usado, quando Https. Fonte: api-rest properties.httpListeners[].properties.sslCertificate';
comment on column azure_app_gateway_listeners.ip_de_entrada is 'IP em que o listener atende. Fonte: api-rest properties.httpListeners[].properties.frontendIPConfiguration';
comment on column azure_app_gateway_listeners.politica_waf is 'Política de WAF só deste endereço. Pertence a outro time (waf-policy). Fonte: api-rest properties.httpListeners[].properties.firewallPolicy';
comment on column azure_app_gateway_listeners.paginas_de_erro is 'Código HTTP e endereço da página de erro. Fonte: api-rest properties.httpListeners[].properties.customErrorConfigurations';

create table azure_app_gateway_regras (
  id_recurso text not null primary key,
  dominio text not null,
  tecnologia text not null,
  dono text not null,
  origem text not null check (origem in ('configurado', 'aprendido')),
  coletado_de text not null,
  visto_por_ultimo timestamptz not null,
  status_drift text not null check (status_drift in ('sem_drift', 'com_drift', 'nao_avaliado')),
  id_recurso_pai text not null references azure_app_gateway on delete cascade,
  nome text not null,
  prioridade bigint not null,
  tipo text not null,
  listener text not null,
  backend_pool text,
  configuracao_http text,
  mapa_de_caminhos text,
  redirecionamento text,
  conjunto_de_reescrita text,
  foreign key (dominio, tecnologia) references catalogo_tecnologias,
  constraint azure_app_gateway_regras_so_dela check (dominio = 'azure' and tecnologia = 'app-gateway'),
  constraint azure_app_gateway_regras_aprendido check (origem = 'configurado' or status_drift = 'nao_avaliado')
);
create index azure_app_gateway_regras_pai on azure_app_gateway_regras (id_recurso_pai);
create trigger azure_app_gateway_regras_historico after insert or update or delete on azure_app_gateway_regras
  for each row execute function gravar_historico();
comment on table azure_app_gateway_regras is 'Liga um listener a um destino';
comment on column azure_app_gateway_regras.nome is 'Nome dentro do gateway. Fonte: api-rest properties.requestRoutingRules[].name';
comment on column azure_app_gateway_regras.prioridade is 'Ordem de avaliação. Fonte: api-rest properties.requestRoutingRules[].properties.priority';
comment on column azure_app_gateway_regras.tipo is 'Básica ou por caminho. Fonte: api-rest properties.requestRoutingRules[].properties.ruleType';
comment on column azure_app_gateway_regras.listener is 'Listener de origem. Fonte: api-rest properties.requestRoutingRules[].properties.httpListener';
comment on column azure_app_gateway_regras.backend_pool is 'Destino. Fonte: api-rest properties.requestRoutingRules[].properties.backendAddressPool';
comment on column azure_app_gateway_regras.configuracao_http is 'Como falar com o destino. Fonte: api-rest properties.requestRoutingRules[].properties.backendHttpSettings';
comment on column azure_app_gateway_regras.mapa_de_caminhos is 'Usado quando a regra é por caminho. Fonte: api-rest properties.requestRoutingRules[].properties.urlPathMap';
comment on column azure_app_gateway_regras.redirecionamento is 'Usado quando a regra leva para outro endereço. Fonte: api-rest properties.requestRoutingRules[].properties.redirectConfiguration';
comment on column azure_app_gateway_regras.conjunto_de_reescrita is 'Reescritas aplicadas na passagem. Fonte: api-rest properties.requestRoutingRules[].properties.rewriteRuleSet';

create table azure_app_gateway_backend_pools (
  id_recurso text not null primary key,
  dominio text not null,
  tecnologia text not null,
  dono text not null,
  origem text not null check (origem in ('configurado', 'aprendido')),
  coletado_de text not null,
  visto_por_ultimo timestamptz not null,
  status_drift text not null check (status_drift in ('sem_drift', 'com_drift', 'nao_avaliado')),
  id_recurso_pai text not null references azure_app_gateway on delete cascade,
  nome text not null,
  enderecos jsonb not null,
  foreign key (dominio, tecnologia) references catalogo_tecnologias,
  constraint azure_app_gateway_backend_pools_so_dela check (dominio = 'azure' and tecnologia = 'app-gateway'),
  constraint azure_app_gateway_backend_pools_aprendido check (origem = 'configurado' or status_drift = 'nao_avaliado')
);
create index azure_app_gateway_backend_pools_pai on azure_app_gateway_backend_pools (id_recurso_pai);
create trigger azure_app_gateway_backend_pools_historico after insert or update or delete on azure_app_gateway_backend_pools
  for each row execute function gravar_historico();
comment on table azure_app_gateway_backend_pools is 'Grupo de servidores de destino';
comment on column azure_app_gateway_backend_pools.nome is 'Nome dentro do gateway. Fonte: api-rest properties.backendAddressPools[].name';
comment on column azure_app_gateway_backend_pools.enderecos is 'IPs ou nomes de destino. Fonte: api-rest properties.backendAddressPools[].properties.backendAddresses';

create table azure_app_gateway_configuracoes_http (
  id_recurso text not null primary key,
  dominio text not null,
  tecnologia text not null,
  dono text not null,
  origem text not null check (origem in ('configurado', 'aprendido')),
  coletado_de text not null,
  visto_por_ultimo timestamptz not null,
  status_drift text not null check (status_drift in ('sem_drift', 'com_drift', 'nao_avaliado')),
  id_recurso_pai text not null references azure_app_gateway on delete cascade,
  nome text not null,
  porta bigint not null,
  protocolo text not null,
  probe text,
  tempo_limite bigint,
  afinidade text,
  drenagem jsonb,
  foreign key (dominio, tecnologia) references catalogo_tecnologias,
  constraint azure_app_gateway_configuracoes_http_so_dela check (dominio = 'azure' and tecnologia = 'app-gateway'),
  constraint azure_app_gateway_configuracoes_http_aprendido check (origem = 'configurado' or status_drift = 'nao_avaliado')
);
create index azure_app_gateway_configuracoes_http_pai on azure_app_gateway_configuracoes_http (id_recurso_pai);
create trigger azure_app_gateway_configuracoes_http_historico after insert or update or delete on azure_app_gateway_configuracoes_http
  for each row execute function gravar_historico();
comment on table azure_app_gateway_configuracoes_http is 'Porta e protocolo usados com o destino';
comment on column azure_app_gateway_configuracoes_http.nome is 'Nome dentro do gateway. Fonte: api-rest properties.backendHttpSettingsCollection[].name';
comment on column azure_app_gateway_configuracoes_http.porta is 'Porta do serviço no destino. Fonte: api-rest properties.backendHttpSettingsCollection[].properties.port';
comment on column azure_app_gateway_configuracoes_http.protocolo is 'Http ou Https. Fonte: api-rest properties.backendHttpSettingsCollection[].properties.protocol';
comment on column azure_app_gateway_configuracoes_http.probe is 'Checagem de saúde associada. Fonte: api-rest properties.backendHttpSettingsCollection[].properties.probe';
comment on column azure_app_gateway_configuracoes_http.tempo_limite is 'Segundos de espera pela resposta do destino. Fonte: api-rest properties.backendHttpSettingsCollection[].properties.requestTimeout';
comment on column azure_app_gateway_configuracoes_http.afinidade is 'Afinidade por cookie: Enabled ou Disabled. Fonte: api-rest properties.backendHttpSettingsCollection[].properties.cookieBasedAffinity';
comment on column azure_app_gateway_configuracoes_http.drenagem is 'Se a drenagem de conexões está ligada e por quantos segundos. Fonte: api-rest properties.backendHttpSettingsCollection[].properties.connectionDraining';

create table azure_app_gateway_probes (
  id_recurso text not null primary key,
  dominio text not null,
  tecnologia text not null,
  dono text not null,
  origem text not null check (origem in ('configurado', 'aprendido')),
  coletado_de text not null,
  visto_por_ultimo timestamptz not null,
  status_drift text not null check (status_drift in ('sem_drift', 'com_drift', 'nao_avaliado')),
  id_recurso_pai text not null references azure_app_gateway on delete cascade,
  nome text not null,
  host text,
  caminho text not null,
  intervalo bigint not null,
  protocolo text not null,
  tempo_limite bigint not null,
  limite_de_falhas bigint not null,
  foreign key (dominio, tecnologia) references catalogo_tecnologias,
  constraint azure_app_gateway_probes_so_dela check (dominio = 'azure' and tecnologia = 'app-gateway'),
  constraint azure_app_gateway_probes_aprendido check (origem = 'configurado' or status_drift = 'nao_avaliado')
);
create index azure_app_gateway_probes_pai on azure_app_gateway_probes (id_recurso_pai);
create trigger azure_app_gateway_probes_historico after insert or update or delete on azure_app_gateway_probes
  for each row execute function gravar_historico();
comment on table azure_app_gateway_probes is 'Checagem de saúde do destino';
comment on column azure_app_gateway_probes.nome is 'Nome dentro do gateway. Fonte: api-rest properties.probes[].name';
comment on column azure_app_gateway_probes.host is 'Host usado na checagem. Fonte: api-rest properties.probes[].properties.host';
comment on column azure_app_gateway_probes.caminho is 'Caminho testado. Fonte: api-rest properties.probes[].properties.path';
comment on column azure_app_gateway_probes.intervalo is 'Segundos entre checagens. Fonte: api-rest properties.probes[].properties.interval';
comment on column azure_app_gateway_probes.protocolo is 'Http ou Https. Fonte: api-rest properties.probes[].properties.protocol';
comment on column azure_app_gateway_probes.tempo_limite is 'Segundos até considerar a checagem perdida. Fonte: api-rest properties.probes[].properties.timeout';
comment on column azure_app_gateway_probes.limite_de_falhas is 'Falhas seguidas até marcar o destino como fora. Fonte: api-rest properties.probes[].properties.unhealthyThreshold';

create table azure_app_gateway_certificados (
  id_recurso text not null primary key,
  dominio text not null,
  tecnologia text not null,
  dono text not null,
  origem text not null check (origem in ('configurado', 'aprendido')),
  coletado_de text not null,
  visto_por_ultimo timestamptz not null,
  status_drift text not null check (status_drift in ('sem_drift', 'com_drift', 'nao_avaliado')),
  id_recurso_pai text not null references azure_app_gateway on delete cascade,
  nome text not null,
  referencia_cofre text,
  foreign key (dominio, tecnologia) references catalogo_tecnologias,
  constraint azure_app_gateway_certificados_so_dela check (dominio = 'azure' and tecnologia = 'app-gateway'),
  constraint azure_app_gateway_certificados_aprendido check (origem = 'configurado' or status_drift = 'nao_avaliado')
);
create index azure_app_gateway_certificados_pai on azure_app_gateway_certificados (id_recurso_pai);
create trigger azure_app_gateway_certificados_historico after insert or update or delete on azure_app_gateway_certificados
  for each row execute function gravar_historico();
comment on table azure_app_gateway_certificados is 'Certificado instalado no gateway';
comment on column azure_app_gateway_certificados.nome is 'Nome dentro do gateway. Fonte: api-rest properties.sslCertificates[].name';
comment on column azure_app_gateway_certificados.referencia_cofre is 'Endereço no Key Vault, nunca o conteúdo. Fonte: api-rest properties.sslCertificates[].properties.keyVaultSecretId';

create table azure_app_gateway_mapas_de_caminhos (
  id_recurso text not null primary key,
  dominio text not null,
  tecnologia text not null,
  dono text not null,
  origem text not null check (origem in ('configurado', 'aprendido')),
  coletado_de text not null,
  visto_por_ultimo timestamptz not null,
  status_drift text not null check (status_drift in ('sem_drift', 'com_drift', 'nao_avaliado')),
  id_recurso_pai text not null references azure_app_gateway on delete cascade,
  nome text not null,
  destino_padrao text,
  configuracao_padrao text,
  rotas jsonb not null,
  foreign key (dominio, tecnologia) references catalogo_tecnologias,
  constraint azure_app_gateway_mapas_de_caminhos_so_dela check (dominio = 'azure' and tecnologia = 'app-gateway'),
  constraint azure_app_gateway_mapas_de_caminhos_aprendido check (origem = 'configurado' or status_drift = 'nao_avaliado')
);
create index azure_app_gateway_mapas_de_caminhos_pai on azure_app_gateway_mapas_de_caminhos (id_recurso_pai);
create trigger azure_app_gateway_mapas_de_caminhos_historico after insert or update or delete on azure_app_gateway_mapas_de_caminhos
  for each row execute function gravar_historico();
comment on table azure_app_gateway_mapas_de_caminhos is 'Divide um endereço por caminho, cada um com o seu destino';
comment on column azure_app_gateway_mapas_de_caminhos.nome is 'Nome dentro do gateway. Fonte: api-rest properties.urlPathMaps[].name';
comment on column azure_app_gateway_mapas_de_caminhos.destino_padrao is 'Backend pool dos caminhos sem regra própria. Fonte: api-rest properties.urlPathMaps[].properties.defaultBackendAddressPool';
comment on column azure_app_gateway_mapas_de_caminhos.configuracao_padrao is 'Configuração HTTP dos caminhos sem regra própria. Fonte: api-rest properties.urlPathMaps[].properties.defaultBackendHttpSettings';
comment on column azure_app_gateway_mapas_de_caminhos.rotas is 'Caminhos, com destino e configuração de cada um. Fonte: api-rest properties.urlPathMaps[].properties.pathRules';

create table azure_app_gateway_redirecionamentos (
  id_recurso text not null primary key,
  dominio text not null,
  tecnologia text not null,
  dono text not null,
  origem text not null check (origem in ('configurado', 'aprendido')),
  coletado_de text not null,
  visto_por_ultimo timestamptz not null,
  status_drift text not null check (status_drift in ('sem_drift', 'com_drift', 'nao_avaliado')),
  id_recurso_pai text not null references azure_app_gateway on delete cascade,
  nome text not null,
  tipo text not null,
  listener_de_destino text,
  url_de_destino text,
  manter_caminho boolean,
  manter_parametros boolean,
  foreign key (dominio, tecnologia) references catalogo_tecnologias,
  constraint azure_app_gateway_redirecionamentos_so_dela check (dominio = 'azure' and tecnologia = 'app-gateway'),
  constraint azure_app_gateway_redirecionamentos_aprendido check (origem = 'configurado' or status_drift = 'nao_avaliado')
);
create index azure_app_gateway_redirecionamentos_pai on azure_app_gateway_redirecionamentos (id_recurso_pai);
create trigger azure_app_gateway_redirecionamentos_historico after insert or update or delete on azure_app_gateway_redirecionamentos
  for each row execute function gravar_historico();
comment on table azure_app_gateway_redirecionamentos is 'Leva quem acessa para outro endereço';
comment on column azure_app_gateway_redirecionamentos.nome is 'Nome dentro do gateway. Fonte: api-rest properties.redirectConfigurations[].name';
comment on column azure_app_gateway_redirecionamentos.tipo is 'Permanent, Found, SeeOther ou Temporary. Fonte: api-rest properties.redirectConfigurations[].properties.redirectType';
comment on column azure_app_gateway_redirecionamentos.listener_de_destino is 'Destino, quando é outro listener do gateway. Fonte: api-rest properties.redirectConfigurations[].properties.targetListener';
comment on column azure_app_gateway_redirecionamentos.url_de_destino is 'Destino, quando é um endereço externo. Fonte: api-rest properties.redirectConfigurations[].properties.targetUrl';
comment on column azure_app_gateway_redirecionamentos.manter_caminho is 'Leva o caminho original. Fonte: api-rest properties.redirectConfigurations[].properties.includePath';
comment on column azure_app_gateway_redirecionamentos.manter_parametros is 'Leva os parâmetros originais. Fonte: api-rest properties.redirectConfigurations[].properties.includeQueryString';

create table azure_app_gateway_conjuntos_de_reescrita (
  id_recurso text not null primary key,
  dominio text not null,
  tecnologia text not null,
  dono text not null,
  origem text not null check (origem in ('configurado', 'aprendido')),
  coletado_de text not null,
  visto_por_ultimo timestamptz not null,
  status_drift text not null check (status_drift in ('sem_drift', 'com_drift', 'nao_avaliado')),
  id_recurso_pai text not null references azure_app_gateway on delete cascade,
  nome text not null,
  regras_de_reescrita jsonb not null,
  foreign key (dominio, tecnologia) references catalogo_tecnologias,
  constraint azure_app_gateway_conjuntos_de_reescrita_so_dela check (dominio = 'azure' and tecnologia = 'app-gateway'),
  constraint azure_app_gateway_conjuntos_de_reescrita_aprendido check (origem = 'configurado' or status_drift = 'nao_avaliado')
);
create index azure_app_gateway_conjuntos_de_reescrita_pai on azure_app_gateway_conjuntos_de_reescrita (id_recurso_pai);
create trigger azure_app_gateway_conjuntos_de_reescrita_historico after insert or update or delete on azure_app_gateway_conjuntos_de_reescrita
  for each row execute function gravar_historico();
comment on table azure_app_gateway_conjuntos_de_reescrita is 'Mudanças de cabeçalho ou URL aplicadas na passagem';
comment on column azure_app_gateway_conjuntos_de_reescrita.nome is 'Nome dentro do gateway. Fonte: api-rest properties.rewriteRuleSets[].name';
comment on column azure_app_gateway_conjuntos_de_reescrita.regras_de_reescrita is 'Ordem, condições e ações de cada reescrita. Fonte: api-rest properties.rewriteRuleSets[].properties.rewriteRules';

create table azure_app_gateway_portas_de_entrada (
  id_recurso text not null primary key,
  dominio text not null,
  tecnologia text not null,
  dono text not null,
  origem text not null check (origem in ('configurado', 'aprendido')),
  coletado_de text not null,
  visto_por_ultimo timestamptz not null,
  status_drift text not null check (status_drift in ('sem_drift', 'com_drift', 'nao_avaliado')),
  id_recurso_pai text not null references azure_app_gateway on delete cascade,
  nome text not null,
  porta bigint not null,
  foreign key (dominio, tecnologia) references catalogo_tecnologias,
  constraint azure_app_gateway_portas_de_entrada_so_dela check (dominio = 'azure' and tecnologia = 'app-gateway'),
  constraint azure_app_gateway_portas_de_entrada_aprendido check (origem = 'configurado' or status_drift = 'nao_avaliado')
);
create index azure_app_gateway_portas_de_entrada_pai on azure_app_gateway_portas_de_entrada (id_recurso_pai);
create trigger azure_app_gateway_portas_de_entrada_historico after insert or update or delete on azure_app_gateway_portas_de_entrada
  for each row execute function gravar_historico();
comment on table azure_app_gateway_portas_de_entrada is 'Porta em que o gateway escuta';
comment on column azure_app_gateway_portas_de_entrada.nome is 'Nome dentro do gateway. Fonte: api-rest properties.frontendPorts[].name';
comment on column azure_app_gateway_portas_de_entrada.porta is 'Número da porta. Fonte: api-rest properties.frontendPorts[].properties.port';

create table azure_app_gateway_ips_de_entrada (
  id_recurso text not null primary key,
  dominio text not null,
  tecnologia text not null,
  dono text not null,
  origem text not null check (origem in ('configurado', 'aprendido')),
  coletado_de text not null,
  visto_por_ultimo timestamptz not null,
  status_drift text not null check (status_drift in ('sem_drift', 'com_drift', 'nao_avaliado')),
  id_recurso_pai text not null references azure_app_gateway on delete cascade,
  nome text not null,
  ip_privado text,
  alocacao text,
  ip_publico text,
  subnet text,
  foreign key (dominio, tecnologia) references catalogo_tecnologias,
  constraint azure_app_gateway_ips_de_entrada_so_dela check (dominio = 'azure' and tecnologia = 'app-gateway'),
  constraint azure_app_gateway_ips_de_entrada_aprendido check (origem = 'configurado' or status_drift = 'nao_avaliado')
);
create index azure_app_gateway_ips_de_entrada_pai on azure_app_gateway_ips_de_entrada (id_recurso_pai);
create trigger azure_app_gateway_ips_de_entrada_historico after insert or update or delete on azure_app_gateway_ips_de_entrada
  for each row execute function gravar_historico();
comment on table azure_app_gateway_ips_de_entrada is 'IP público ou privado em que o gateway atende';
comment on column azure_app_gateway_ips_de_entrada.nome is 'Nome dentro do gateway. Fonte: api-rest properties.frontendIPConfigurations[].name';
comment on column azure_app_gateway_ips_de_entrada.ip_privado is 'IP privado, quando fixo. Fonte: api-rest properties.frontendIPConfigurations[].properties.privateIPAddress';
comment on column azure_app_gateway_ips_de_entrada.alocacao is 'Static ou Dynamic. Fonte: api-rest properties.frontendIPConfigurations[].properties.privateIPAllocationMethod';
comment on column azure_app_gateway_ips_de_entrada.ip_publico is 'Recurso da tecnologia ip-publico. Fonte: api-rest properties.frontendIPConfigurations[].properties.publicIPAddress';
comment on column azure_app_gateway_ips_de_entrada.subnet is 'Subnet da tecnologia vnet, quando o IP é privado. Fonte: api-rest properties.frontendIPConfigurations[].properties.subnet';

create table azure_app_gateway_ips_do_gateway (
  id_recurso text not null primary key,
  dominio text not null,
  tecnologia text not null,
  dono text not null,
  origem text not null check (origem in ('configurado', 'aprendido')),
  coletado_de text not null,
  visto_por_ultimo timestamptz not null,
  status_drift text not null check (status_drift in ('sem_drift', 'com_drift', 'nao_avaliado')),
  id_recurso_pai text not null references azure_app_gateway on delete cascade,
  nome text not null,
  subnet text not null,
  foreign key (dominio, tecnologia) references catalogo_tecnologias,
  constraint azure_app_gateway_ips_do_gateway_so_dela check (dominio = 'azure' and tecnologia = 'app-gateway'),
  constraint azure_app_gateway_ips_do_gateway_aprendido check (origem = 'configurado' or status_drift = 'nao_avaliado')
);
create index azure_app_gateway_ips_do_gateway_pai on azure_app_gateway_ips_do_gateway (id_recurso_pai);
create trigger azure_app_gateway_ips_do_gateway_historico after insert or update or delete on azure_app_gateway_ips_do_gateway
  for each row execute function gravar_historico();
comment on table azure_app_gateway_ips_do_gateway is 'Liga o gateway à subnet em que ele vive';
comment on column azure_app_gateway_ips_do_gateway.nome is 'Nome dentro do gateway. Fonte: api-rest properties.gatewayIPConfigurations[].name';
comment on column azure_app_gateway_ips_do_gateway.subnet is 'Subnet da tecnologia vnet. Fonte: api-rest properties.gatewayIPConfigurations[].properties.subnet';

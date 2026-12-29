-- Gerado de technology.yaml por cortex_banco.py. Não edite: mude a definição e gere de novo.

create table dns_externo_akamai_zonas (
  id_recurso text not null primary key,
  dominio text not null,
  tecnologia text not null,
  dono text not null,
  origem text not null check (origem in ('configurado', 'aprendido')),
  coletado_de text not null,
  visto_por_ultimo timestamptz not null,
  status_drift text not null check (status_drift in ('sem_drift', 'com_drift', 'nao_avaliado')),
  nome text not null,
  tipo text not null,
  servidores_primarios jsonb,
  zona_alvo text,
  dnssec boolean,
  algoritmo_dnssec text,
  chave_tsig text,
  comentario text,
  estado text not null,
  foreign key (dominio, tecnologia) references catalogo_tecnologias,
  constraint dns_externo_akamai_zonas_so_dela check (dominio = 'dns-externo' and tecnologia = 'akamai-dns'),
  constraint dns_externo_akamai_zonas_aprendido check (origem = 'configurado' or status_drift = 'nao_avaliado')
);
create trigger dns_externo_akamai_zonas_historico after insert or update or delete on dns_externo_akamai_zonas
  for each row execute function gravar_historico();
comment on table dns_externo_akamai_zonas is 'Zonas de DNS autoritativo no Akamai Edge DNS.';
comment on column dns_externo_akamai_zonas.nome is 'Nome da zona. Fonte: edge-dns-api GET /zones/{zone} > zone';
comment on column dns_externo_akamai_zonas.tipo is 'PRIMARY, SECONDARY ou ALIAS. Fonte: edge-dns-api GET /zones/{zone} > type';
comment on column dns_externo_akamai_zonas.servidores_primarios is 'De onde a zona SECONDARY copia. Pode ser um servidor da tecnologia bind. Fonte: edge-dns-api GET /zones/{zone} > masters';
comment on column dns_externo_akamai_zonas.zona_alvo is 'Zona copiada, quando ALIAS. Fonte: edge-dns-api GET /zones/{zone} > target';
comment on column dns_externo_akamai_zonas.dnssec is 'Se a Akamai assina a zona. Fonte: edge-dns-api GET /zones/{zone} > signAndServe';
comment on column dns_externo_akamai_zonas.algoritmo_dnssec is 'Algoritmo da assinatura. Fonte: edge-dns-api GET /zones/{zone} > signAndServeAlgorithm';
comment on column dns_externo_akamai_zonas.chave_tsig is 'Nome da chave usada na cópia, nunca o segredo. Fonte: edge-dns-api GET /zones/{zone} > tsigKey.name';
comment on column dns_externo_akamai_zonas.comentario is 'Texto livre. Fonte: edge-dns-api GET /zones/{zone} > comment';
comment on column dns_externo_akamai_zonas.estado is 'Situação da zona. Calculado pela plataforma. Fonte: edge-dns-api GET /zones/{zone} > activationState';

create table dns_externo_akamai_conjuntos_de_registros (
  id_recurso text not null primary key,
  dominio text not null,
  tecnologia text not null,
  dono text not null,
  origem text not null check (origem in ('configurado', 'aprendido')),
  coletado_de text not null,
  visto_por_ultimo timestamptz not null,
  status_drift text not null check (status_drift in ('sem_drift', 'com_drift', 'nao_avaliado')),
  id_recurso_pai text not null references dns_externo_akamai_zonas on delete cascade,
  nome text not null,
  tipo text not null,
  ttl bigint not null,
  valores jsonb not null,
  foreign key (dominio, tecnologia) references catalogo_tecnologias,
  constraint dns_externo_akamai_conjuntos_de_registros_so_dela check (dominio = 'dns-externo' and tecnologia = 'akamai-dns'),
  constraint dns_externo_akamai_conjuntos_de_registros_aprendido check (origem = 'configurado' or status_drift = 'nao_avaliado')
);
create index dns_externo_akamai_conjuntos_de_registros_pai on dns_externo_akamai_conjuntos_de_registros (id_recurso_pai);
create trigger dns_externo_akamai_conjuntos_de_registros_historico after insert or update or delete on dns_externo_akamai_conjuntos_de_registros
  for each row execute function gravar_historico();
comment on table dns_externo_akamai_conjuntos_de_registros is 'Registros de mesmo nome e tipo, gravados juntos';
comment on column dns_externo_akamai_conjuntos_de_registros.nome is 'Nome completo. Fonte: edge-dns-api GET /zones/{zone}/recordsets > recordsets[].name';
comment on column dns_externo_akamai_conjuntos_de_registros.tipo is 'A, AAAA, AKAMAICDN, CNAME, MX, TXT e outros. Fonte: edge-dns-api GET /zones/{zone}/recordsets > recordsets[].type';
comment on column dns_externo_akamai_conjuntos_de_registros.ttl is 'Segundos em cache. Fonte: edge-dns-api GET /zones/{zone}/recordsets > recordsets[].ttl';
comment on column dns_externo_akamai_conjuntos_de_registros.valores is 'Valores, no formato do tipo. Fonte: edge-dns-api GET /zones/{zone}/recordsets > recordsets[].rdata';

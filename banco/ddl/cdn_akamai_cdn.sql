-- Gerado de technology.yaml por cortex_banco.py. Não edite: mude a definição e gere de novo.

create table cdn_akamai_propriedades (
  id_recurso text not null primary key,
  dominio text not null,
  tecnologia text not null,
  dono text not null,
  origem text not null check (origem in ('configurado', 'aprendido')),
  coletado_de text not null,
  visto_por_ultimo timestamptz not null,
  status_drift text not null check (status_drift in ('sem_drift', 'com_drift', 'nao_avaliado')),
  nome text not null,
  produto text,
  versao_mais_recente bigint not null,
  versao_em_teste bigint,
  versao_em_producao bigint,
  tipo_de_hostnames text,
  foreign key (dominio, tecnologia) references catalogo_tecnologias,
  constraint cdn_akamai_propriedades_so_dela check (dominio = 'cdn' and tecnologia = 'akamai-cdn'),
  constraint cdn_akamai_propriedades_aprendido check (origem = 'configurado' or status_drift = 'nao_avaliado')
);
create trigger cdn_akamai_propriedades_historico after insert or update or delete on cdn_akamai_propriedades
  for each row execute function gravar_historico();
comment on table cdn_akamai_propriedades is 'Propriedade do Akamai Property Manager: as regras de entrega de um conjunto de hostnames.';
comment on column cdn_akamai_propriedades.nome is 'Nome da propriedade. Fonte: papi GET /properties/{propertyId} > properties.items[].propertyName';
comment on column cdn_akamai_propriedades.produto is 'Produto contratado que a propriedade usa. Fonte: papi GET /properties/{propertyId} > properties.items[].productId';
comment on column cdn_akamai_propriedades.versao_mais_recente is 'Última versão gravada, ativa ou não. Fonte: papi GET /properties/{propertyId} > properties.items[].latestVersion';
comment on column cdn_akamai_propriedades.versao_em_teste is 'Versão ativa na rede STAGING. Fonte: papi GET /properties/{propertyId} > properties.items[].stagingVersion';
comment on column cdn_akamai_propriedades.versao_em_producao is 'Versão ativa na rede PRODUCTION. Fonte: papi GET /properties/{propertyId} > properties.items[].productionVersion';
comment on column cdn_akamai_propriedades.tipo_de_hostnames is 'TRADITIONAL guarda os hostnames na versão; HOSTNAME_BUCKET, fora dela. Fonte: papi GET /properties/{propertyId} > properties.items[].propertyType';

create table cdn_akamai_versoes (
  id_recurso text not null primary key,
  dominio text not null,
  tecnologia text not null,
  dono text not null,
  origem text not null check (origem in ('configurado', 'aprendido')),
  coletado_de text not null,
  visto_por_ultimo timestamptz not null,
  status_drift text not null check (status_drift in ('sem_drift', 'com_drift', 'nao_avaliado')),
  id_recurso_pai text not null references cdn_akamai_propriedades on delete cascade,
  numero bigint not null,
  nota text,
  formato_das_regras text,
  estado_em_teste text not null,
  estado_em_producao text not null,
  regras jsonb not null,
  foreign key (dominio, tecnologia) references catalogo_tecnologias,
  constraint cdn_akamai_versoes_so_dela check (dominio = 'cdn' and tecnologia = 'akamai-cdn'),
  constraint cdn_akamai_versoes_aprendido check (origem = 'configurado' or status_drift = 'nao_avaliado')
);
create index cdn_akamai_versoes_pai on cdn_akamai_versoes (id_recurso_pai);
create trigger cdn_akamai_versoes_historico after insert or update or delete on cdn_akamai_versoes
  for each row execute function gravar_historico();
comment on table cdn_akamai_versoes is 'Fotografia das regras. Depois de ativada não muda mais';
comment on column cdn_akamai_versoes.numero is 'Número da versão. Fonte: papi GET /properties/{propertyId}/versions > versions.items[].propertyVersion';
comment on column cdn_akamai_versoes.nota is 'Texto que explica a mudança. Fonte: papi GET /properties/{propertyId}/versions > versions.items[].note';
comment on column cdn_akamai_versoes.formato_das_regras is 'Versão do catálogo de comportamentos. Fonte: papi GET /properties/{propertyId}/versions > versions.items[].ruleFormat';
comment on column cdn_akamai_versoes.estado_em_teste is 'Situação na rede STAGING. Fonte: papi GET /properties/{propertyId}/versions > versions.items[].stagingStatus';
comment on column cdn_akamai_versoes.estado_em_producao is 'Situação na rede PRODUCTION. Fonte: papi GET /properties/{propertyId}/versions > versions.items[].productionStatus';
comment on column cdn_akamai_versoes.regras is 'Árvore de critérios e comportamentos: origem, cache, redirecionamento e outros. Fonte: papi GET /properties/{propertyId}/versions/{propertyVersion}/rules > rules';

create table cdn_akamai_hostnames (
  id_recurso text not null primary key,
  dominio text not null,
  tecnologia text not null,
  dono text not null,
  origem text not null check (origem in ('configurado', 'aprendido')),
  coletado_de text not null,
  visto_por_ultimo timestamptz not null,
  status_drift text not null check (status_drift in ('sem_drift', 'com_drift', 'nao_avaliado')),
  id_recurso_pai text not null references cdn_akamai_propriedades on delete cascade,
  nome text not null,
  edge_hostname text not null,
  origem_do_certificado text,
  foreign key (dominio, tecnologia) references catalogo_tecnologias,
  constraint cdn_akamai_hostnames_so_dela check (dominio = 'cdn' and tecnologia = 'akamai-cdn'),
  constraint cdn_akamai_hostnames_aprendido check (origem = 'configurado' or status_drift = 'nao_avaliado')
);
create index cdn_akamai_hostnames_pai on cdn_akamai_hostnames (id_recurso_pai);
create trigger cdn_akamai_hostnames_historico after insert or update or delete on cdn_akamai_hostnames
  for each row execute function gravar_historico();
comment on table cdn_akamai_hostnames is 'Nome atendido pela propriedade em uma versão';
comment on column cdn_akamai_hostnames.nome is 'Nome que o usuário acessa. Fonte: papi GET /properties/{propertyId}/versions/{propertyVersion}/hostnames > hostnames.items[].cnameFrom';
comment on column cdn_akamai_hostnames.edge_hostname is 'Nome da Akamai para onde o DNS aponta, da tecnologia akamai-edge-hostname. Fonte: papi GET /properties/{propertyId}/versions/{propertyVersion}/hostnames > hostnames.items[].cnameTo';
comment on column cdn_akamai_hostnames.origem_do_certificado is 'CPS_MANAGED ou DEFAULT. O certificado é de outro time (akamai-certificados). Fonte: papi GET /properties/{propertyId}/versions/{propertyVersion}/hostnames > hostnames.items[].certProvisioningType';

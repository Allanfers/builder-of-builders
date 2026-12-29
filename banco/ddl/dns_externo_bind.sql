-- Gerado de technology.yaml por cortex_banco.py. Não edite: mude a definição e gere de novo.

create table dns_externo_bind_zonas (
  id_recurso text not null primary key,
  dominio text not null,
  tecnologia text not null,
  dono text not null,
  origem text not null check (origem in ('configurado', 'aprendido')),
  coletado_de text not null,
  visto_por_ultimo timestamptz not null,
  status_drift text not null check (status_drift in ('sem_drift', 'com_drift', 'nao_avaliado')),
  nome text not null,
  servidor_primario text not null,
  tipo text not null,
  quem_pode_copiar jsonb,
  quem_avisar jsonb,
  politica_de_atualizacao jsonb,
  politica_dnssec text,
  foreign key (dominio, tecnologia) references catalogo_tecnologias,
  constraint dns_externo_bind_zonas_so_dela check (dominio = 'dns-externo' and tecnologia = 'bind'),
  constraint dns_externo_bind_zonas_aprendido check (origem = 'configurado' or status_drift = 'nao_avaliado')
);
create trigger dns_externo_bind_zonas_historico after insert or update or delete on dns_externo_bind_zonas
  for each row execute function gravar_historico();
comment on table dns_externo_bind_zonas is 'Zonas públicas nos servidores BIND 9 próprios. A mudança entra no servidor primário e os secundários copiam.';
comment on column dns_externo_bind_zonas.nome is 'Nome da zona. Fonte: bind-arm zone';
comment on column dns_externo_bind_zonas.servidor_primario is 'Servidor que recebe a mudança. Fonte: community-general server';
comment on column dns_externo_bind_zonas.tipo is 'primary ou secondary. Só a primary recebe mudança. Fonte: bind-arm type';
comment on column dns_externo_bind_zonas.quem_pode_copiar is 'Endereços ou chaves autorizados a copiar a zona. Fonte: bind-arm allow-transfer';
comment on column dns_externo_bind_zonas.quem_avisar is 'Secundários avisados a cada mudança. Fonte: bind-arm also-notify';
comment on column dns_externo_bind_zonas.politica_de_atualizacao is 'Que chave pode mudar que nomes. Fonte: bind-arm update-policy';
comment on column dns_externo_bind_zonas.politica_dnssec is 'Política de assinatura. Vazio não assina. Fonte: bind-arm dnssec-policy';

create table dns_externo_bind_conjuntos_de_registros (
  id_recurso text not null primary key,
  dominio text not null,
  tecnologia text not null,
  dono text not null,
  origem text not null check (origem in ('configurado', 'aprendido')),
  coletado_de text not null,
  visto_por_ultimo timestamptz not null,
  status_drift text not null check (status_drift in ('sem_drift', 'com_drift', 'nao_avaliado')),
  id_recurso_pai text not null references dns_externo_bind_zonas on delete cascade,
  nome text not null,
  tipo text not null,
  ttl bigint not null,
  valores jsonb not null,
  foreign key (dominio, tecnologia) references catalogo_tecnologias,
  constraint dns_externo_bind_conjuntos_de_registros_so_dela check (dominio = 'dns-externo' and tecnologia = 'bind'),
  constraint dns_externo_bind_conjuntos_de_registros_aprendido check (origem = 'configurado' or status_drift = 'nao_avaliado')
);
create index dns_externo_bind_conjuntos_de_registros_pai on dns_externo_bind_conjuntos_de_registros (id_recurso_pai);
create trigger dns_externo_bind_conjuntos_de_registros_historico after insert or update or delete on dns_externo_bind_conjuntos_de_registros
  for each row execute function gravar_historico();
comment on table dns_externo_bind_conjuntos_de_registros is 'Registros de mesmo nome e tipo, gravados juntos';
comment on column dns_externo_bind_conjuntos_de_registros.nome is 'Nome completo. Fonte: community-general record';
comment on column dns_externo_bind_conjuntos_de_registros.tipo is 'A, AAAA, CNAME, MX, TXT e outros. Fonte: community-general type';
comment on column dns_externo_bind_conjuntos_de_registros.ttl is 'Segundos em cache. Fonte: community-general ttl';
comment on column dns_externo_bind_conjuntos_de_registros.valores is 'Valores, no formato do tipo. Fonte: community-general value';

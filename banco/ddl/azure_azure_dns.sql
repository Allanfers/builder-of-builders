-- Gerado de technology.yaml por cortex_banco.py. Não edite: mude a definição e gere de novo.

create table azure_dns_zonas (
  id_recurso text not null primary key,
  dominio text not null,
  tecnologia text not null,
  dono text not null,
  origem text not null check (origem in ('configurado', 'aprendido')),
  coletado_de text not null,
  visto_por_ultimo timestamptz not null,
  status_drift text not null check (status_drift in ('sem_drift', 'com_drift', 'nao_avaliado')),
  nome text not null,
  tags jsonb not null,
  tipo_de_zona text not null,
  servidores_de_nome jsonb,
  quantidade_de_conjuntos bigint,
  foreign key (dominio, tecnologia) references catalogo_tecnologias,
  constraint azure_dns_zonas_so_dela check (dominio = 'azure' and tecnologia = 'azure-dns'),
  constraint azure_dns_zonas_aprendido check (origem = 'configurado' or status_drift = 'nao_avaliado')
);
create trigger azure_dns_zonas_historico after insert or update or delete on azure_dns_zonas
  for each row execute function gravar_historico();
comment on table azure_dns_zonas is 'Zonas de DNS público hospedadas na Azure. Zona privada é outra tecnologia (dns-zona-privada).';
comment on column azure_dns_zonas.nome is 'Nome da zona, como exemplo.com.br. Fonte: api-rest name';
comment on column azure_dns_zonas.tags is 'Tags do recurso. Fonte: api-rest tags';
comment on column azure_dns_zonas.tipo_de_zona is 'Public. Private é o formato antigo e não é usado aqui. Fonte: api-rest properties.zoneType';
comment on column azure_dns_zonas.servidores_de_nome is 'Servidores que respondem pela zona. Calculado pela plataforma. Fonte: api-rest properties.nameServers';
comment on column azure_dns_zonas.quantidade_de_conjuntos is 'Conjuntos de registros na zona. Calculado pela plataforma. Fonte: api-rest properties.numberOfRecordSets';

create table azure_dns_conjuntos_de_registros (
  id_recurso text not null primary key,
  dominio text not null,
  tecnologia text not null,
  dono text not null,
  origem text not null check (origem in ('configurado', 'aprendido')),
  coletado_de text not null,
  visto_por_ultimo timestamptz not null,
  status_drift text not null check (status_drift in ('sem_drift', 'com_drift', 'nao_avaliado')),
  id_recurso_pai text not null references azure_dns_zonas on delete cascade,
  nome text not null,
  tipo text not null,
  ttl bigint not null,
  enderecos_ipv4 jsonb,
  enderecos_ipv6 jsonb,
  nome_canonico jsonb,
  servidores_de_email jsonb,
  delegacoes jsonb,
  textos jsonb,
  servicos jsonb,
  autoridades_certificadoras jsonb,
  recurso_alvo text,
  metadados jsonb,
  foreign key (dominio, tecnologia) references catalogo_tecnologias,
  constraint azure_dns_conjuntos_de_registros_so_dela check (dominio = 'azure' and tecnologia = 'azure-dns'),
  constraint azure_dns_conjuntos_de_registros_aprendido check (origem = 'configurado' or status_drift = 'nao_avaliado')
);
create index azure_dns_conjuntos_de_registros_pai on azure_dns_conjuntos_de_registros (id_recurso_pai);
create trigger azure_dns_conjuntos_de_registros_historico after insert or update or delete on azure_dns_conjuntos_de_registros
  for each row execute function gravar_historico();
comment on table azure_dns_conjuntos_de_registros is 'Registros de mesmo nome e tipo, gravados juntos';
comment on column azure_dns_conjuntos_de_registros.nome is 'Nome relativo à zona. @ é a própria zona. Fonte: api-rest RecordSet.name';
comment on column azure_dns_conjuntos_de_registros.tipo is 'A, AAAA, CAA, CNAME, MX, NS, PTR, SOA, SRV ou TXT. Fonte: api-rest RecordSet.type';
comment on column azure_dns_conjuntos_de_registros.ttl is 'Segundos que a resposta fica em cache. Fonte: api-rest RecordSet.properties.TTL';
comment on column azure_dns_conjuntos_de_registros.enderecos_ipv4 is 'Valores do tipo A. Fonte: api-rest RecordSet.properties.ARecords';
comment on column azure_dns_conjuntos_de_registros.enderecos_ipv6 is 'Valores do tipo AAAA. Fonte: api-rest RecordSet.properties.AAAARecords';
comment on column azure_dns_conjuntos_de_registros.nome_canonico is 'Valor do tipo CNAME. Fonte: api-rest RecordSet.properties.CNAMERecord';
comment on column azure_dns_conjuntos_de_registros.servidores_de_email is 'Valores do tipo MX. Fonte: api-rest RecordSet.properties.MXRecords';
comment on column azure_dns_conjuntos_de_registros.delegacoes is 'Valores do tipo NS. Fonte: api-rest RecordSet.properties.NSRecords';
comment on column azure_dns_conjuntos_de_registros.textos is 'Valores do tipo TXT. Fonte: api-rest RecordSet.properties.TXTRecords';
comment on column azure_dns_conjuntos_de_registros.servicos is 'Valores do tipo SRV. Fonte: api-rest RecordSet.properties.SRVRecords';
comment on column azure_dns_conjuntos_de_registros.autoridades_certificadoras is 'Valores do tipo CAA. Fonte: api-rest RecordSet.properties.caaRecords';
comment on column azure_dns_conjuntos_de_registros.recurso_alvo is 'Recurso da Azure que o registro acompanha, como um ip-publico. Fonte: api-rest RecordSet.properties.targetResource';
comment on column azure_dns_conjuntos_de_registros.metadados is 'Pares de chave e valor do conjunto. Fonte: api-rest RecordSet.properties.metadata';

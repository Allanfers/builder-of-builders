-- Gerado das definições por cortex_banco.py. Não edite.

create view vw_azure__execucoes as
select 'azure' as dominio, 'app-gateway' as tecnologia, `id`, `capacidade`, `ambiente`, `escopo`, `id_raiz`, `solicitante`, `informado_por`, `trabalho_awx`, `inicio`, `fim`, `resultado`, `motivo`, `entradas`, `mudancas`, `copia_de_antes`, `copia_de_depois`, `estado_gravado_em` from tb_azure__app_gateway__base_execucoes
union all select 'azure' as dominio, 'azure-dns' as tecnologia, `id`, `capacidade`, `ambiente`, `escopo`, `id_raiz`, `solicitante`, `informado_por`, `trabalho_awx`, `inicio`, `fim`, `resultado`, `motivo`, `entradas`, `mudancas`, `copia_de_antes`, `copia_de_depois`, `estado_gravado_em` from tb_azure__azure_dns__base_execucoes
union all select 'azure' as dominio, 'vnet' as tecnologia, `id`, `capacidade`, `ambiente`, `escopo`, `id_raiz`, `solicitante`, `informado_por`, `trabalho_awx`, `inicio`, `fim`, `resultado`, `motivo`, `entradas`, `mudancas`, `copia_de_antes`, `copia_de_depois`, `estado_gravado_em` from tb_azure__vnet__base_execucoes;

create view vw_cdn__execucoes as
select 'cdn' as dominio, 'akamai-cdn' as tecnologia, `id`, `capacidade`, `ambiente`, `escopo`, `id_raiz`, `solicitante`, `informado_por`, `trabalho_awx`, `inicio`, `fim`, `resultado`, `motivo`, `entradas`, `mudancas`, `copia_de_antes`, `copia_de_depois`, `estado_gravado_em` from tb_cdn__akamai_cdn__base_execucoes;

create view vw_dns_externo__execucoes as
select 'dns-externo' as dominio, 'akamai-dns' as tecnologia, `id`, `capacidade`, `ambiente`, `escopo`, `id_raiz`, `solicitante`, `informado_por`, `trabalho_awx`, `inicio`, `fim`, `resultado`, `motivo`, `entradas`, `mudancas`, `copia_de_antes`, `copia_de_depois`, `estado_gravado_em` from tb_dns_externo__akamai_dns__base_execucoes
union all select 'dns-externo' as dominio, 'bind' as tecnologia, `id`, `capacidade`, `ambiente`, `escopo`, `id_raiz`, `solicitante`, `informado_por`, `trabalho_awx`, `inicio`, `fim`, `resultado`, `motivo`, `entradas`, `mudancas`, `copia_de_antes`, `copia_de_depois`, `estado_gravado_em` from tb_dns_externo__bind__base_execucoes;

create view vw_gcp__execucoes as
select 'gcp' as dominio, 'vpc' as tecnologia, `id`, `capacidade`, `ambiente`, `escopo`, `id_raiz`, `solicitante`, `informado_por`, `trabalho_awx`, `inicio`, `fim`, `resultado`, `motivo`, `entradas`, `mudancas`, `copia_de_antes`, `copia_de_depois`, `estado_gravado_em` from tb_gcp__vpc__base_execucoes;

create view vw_base__execucoes as
select * from vw_azure__execucoes
union all select * from vw_cdn__execucoes
union all select * from vw_dns_externo__execucoes
union all select * from vw_gcp__execucoes;

create view vw_azure__drift_desvios as
select 'azure' as dominio, 'app-gateway' as tecnologia, `tabela`, `id_recurso`, `escopo`, `id_raiz`, `tipo`, `campo`, `esperado`, `encontrado`, `visto_em`, `resolvido_em` from tb_azure__app_gateway__base_drift_desvios
union all select 'azure' as dominio, 'azure-dns' as tecnologia, `tabela`, `id_recurso`, `escopo`, `id_raiz`, `tipo`, `campo`, `esperado`, `encontrado`, `visto_em`, `resolvido_em` from tb_azure__azure_dns__base_drift_desvios
union all select 'azure' as dominio, 'vnet' as tecnologia, `tabela`, `id_recurso`, `escopo`, `id_raiz`, `tipo`, `campo`, `esperado`, `encontrado`, `visto_em`, `resolvido_em` from tb_azure__vnet__base_drift_desvios;

create view vw_cdn__drift_desvios as
select 'cdn' as dominio, 'akamai-cdn' as tecnologia, `tabela`, `id_recurso`, `escopo`, `id_raiz`, `tipo`, `campo`, `esperado`, `encontrado`, `visto_em`, `resolvido_em` from tb_cdn__akamai_cdn__base_drift_desvios;

create view vw_dns_externo__drift_desvios as
select 'dns-externo' as dominio, 'akamai-dns' as tecnologia, `tabela`, `id_recurso`, `escopo`, `id_raiz`, `tipo`, `campo`, `esperado`, `encontrado`, `visto_em`, `resolvido_em` from tb_dns_externo__akamai_dns__base_drift_desvios
union all select 'dns-externo' as dominio, 'bind' as tecnologia, `tabela`, `id_recurso`, `escopo`, `id_raiz`, `tipo`, `campo`, `esperado`, `encontrado`, `visto_em`, `resolvido_em` from tb_dns_externo__bind__base_drift_desvios;

create view vw_gcp__drift_desvios as
select 'gcp' as dominio, 'vpc' as tecnologia, `tabela`, `id_recurso`, `escopo`, `id_raiz`, `tipo`, `campo`, `esperado`, `encontrado`, `visto_em`, `resolvido_em` from tb_gcp__vpc__base_drift_desvios;

create view vw_base__drift_desvios as
select * from vw_azure__drift_desvios
union all select * from vw_cdn__drift_desvios
union all select * from vw_dns_externo__drift_desvios
union all select * from vw_gcp__drift_desvios;

create view vw_azure__historico as
select 'azure' as dominio, 'app-gateway' as tecnologia, `tabela`, `id_recurso`, `id_raiz`, `acao`, `antes`, `depois`, `quando` from tb_azure__app_gateway__base_historico
union all select 'azure' as dominio, 'azure-dns' as tecnologia, `tabela`, `id_recurso`, `id_raiz`, `acao`, `antes`, `depois`, `quando` from tb_azure__azure_dns__base_historico
union all select 'azure' as dominio, 'vnet' as tecnologia, `tabela`, `id_recurso`, `id_raiz`, `acao`, `antes`, `depois`, `quando` from tb_azure__vnet__base_historico;

create view vw_cdn__historico as
select 'cdn' as dominio, 'akamai-cdn' as tecnologia, `tabela`, `id_recurso`, `id_raiz`, `acao`, `antes`, `depois`, `quando` from tb_cdn__akamai_cdn__base_historico;

create view vw_dns_externo__historico as
select 'dns-externo' as dominio, 'akamai-dns' as tecnologia, `tabela`, `id_recurso`, `id_raiz`, `acao`, `antes`, `depois`, `quando` from tb_dns_externo__akamai_dns__base_historico
union all select 'dns-externo' as dominio, 'bind' as tecnologia, `tabela`, `id_recurso`, `id_raiz`, `acao`, `antes`, `depois`, `quando` from tb_dns_externo__bind__base_historico;

create view vw_gcp__historico as
select 'gcp' as dominio, 'vpc' as tecnologia, `tabela`, `id_recurso`, `id_raiz`, `acao`, `antes`, `depois`, `quando` from tb_gcp__vpc__base_historico;

create view vw_base__historico as
select * from vw_azure__historico
union all select * from vw_cdn__historico
union all select * from vw_dns_externo__historico
union all select * from vw_gcp__historico;

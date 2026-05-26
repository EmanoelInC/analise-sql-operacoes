# 🗄️ Análise SQL — Operações & Varejo Farmacêutico

> Conjunto de consultas SQL analíticas cobrindo logística, varejo farmacêutico e gestão de SLAs — estrutura baseada em cenários reais de operação.

---

## 📋 Consultas incluídas

| # | Consulta | O que responde |
|---|---|---|
| 2.1 | Taxa de cumprimento de SLA por cliente | Quais clientes têm mais atrasos? |
| 2.2 | Curva ABC de produtos por faturamento | Quais SKUs geram 70% da receita? |
| 2.3 | Devoluções por motivo e período (MoM) | Qual o principal motivo de devolução? |
| 2.4 | CMV e margem bruta por categoria | Qual categoria é mais rentável? |
| 2.5 | Ranking de transportadoras por devolução | Qual transportadora tem mais problema? |
| 2.6 | Variação MoM de faturamento | O faturamento está crescendo? |

---

## 💡 Conceitos demonstrados

- **Window Functions** — `LAG()`, `SUM() OVER()`, `PARTITION BY`
- **CTEs** — `WITH` para organização de consultas complexas
- **Agregações condicionais** — `CASE WHEN` dentro de `SUM()`
- **Joins** — `LEFT JOIN`, `INNER JOIN` entre múltiplas tabelas
- **Análise de SLA** — cálculo de conformidade contratual via SQL

---

## 🔧 Como executar

```bash
# SQLite (sem instalação)
sqlite3 operacoes.db < analise_sql_operacoes.sql

# PostgreSQL
psql -d operacoes -f analise_sql_operacoes.sql
```

---

## 🔗 Contexto real

A lógica das consultas reflete análises que eu realizava manualmente em planilhas na operação CDDNPA (ID Logistics) e na Santos & Abreu. SQL torna esse processo replicável, auditável e escalável.

---

*Autor: Emanoel Cavalcante · [emanoelinc.github.io](https://emanoelinc.github.io)*
